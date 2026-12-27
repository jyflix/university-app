import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart' show TapGestureRecognizer;
import 'package:flutter/semantics.dart';

import '../../../core/core.dart';
import '../../shared/applicants/plant_brush.dart';
import '../../shared/applicants/plant_look.dart';
import '../../shared/applicants/words.dart';
import '../plant/pot_motion.dart';
import '../plant/pull.dart';
import 'bench_plan.dart';
import 'greenhouse_light.dart';
import 'house_painter.dart';
import 'pots_painter.dart';

/// The greenhouse of the admission desk. Every pot is one applicant, grown as
/// far as their file has come. Walk along the bench from the seeds to the
/// flowers, and pull a plant up to move its file on.
class Greenhouse extends StatefulWidget {
  const Greenhouse({
    super.key,
    required this.clear,
    required this.light,
    required this.stages,
    required this.picked,
    required this.hint,
    required this.onPick,
    required this.onMoveOn,
    required this.onOpen,
    required this.onLearned,
    this.onWalk,
  });

  /// Where the headline ends.
  final double clear;
  final GreenhouseLight light;
  final Map<Stage, List<Applicant>> stages;
  final String? picked;

  /// Shows that plants can be pulled.
  final bool hint;
  final ValueChanged<String> onPick;

  /// Tries to move a file on. False when something is missing.
  final bool Function(String id) onMoveOn;
  final ValueChanged<String> onOpen;

  /// Called when somebody moves a file on. They do not need the [hint] again.
  final VoidCallback onLearned;

  /// The stage in the middle of the screen has changed.
  final ValueChanged<Stage>? onWalk;

  @override
  State<Greenhouse> createState() => GreenhouseState();
}

/// Public, so that the page can walk along the bench, and water a plant or move
/// it on.
class GreenhouseState extends State<Greenhouse> with SingleTickerProviderStateMixin, InView {
  late final _motion = PotMotion(this, onGrown: _grown)..addListener(_along);
  final _names = <String, TextPainter>{};
  Map<Stage, TextPainter> _signs = const {};
  ScrollController? _walk;
  BenchPlan? _plan;
  Stage? _here;

  /// The tag over a plant: the id of its applicant, and what the tag says.
  (String, String)? _tag;
  Timer? _hideTag;
  Pull? _finger;

  /// A pot on its way to another stage. While it goes from `from` to `to`, the
  /// view scrolls along from `view` to `end`.
  ({String id, double from, double to, double view, double end})? _ride;

  @override
  void inView(bool on) => _motion.waits = !on;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _signs = {
      for (final s in Stage.values)
        s: TextPainter(
          text: TextSpan(text: s.many, style: T.printed.size(12.5).tint(const Color(0xFF1F4A3C))),
          textDirection: TextDirection.ltr,
        )..layout(),
    };
  }

  @override
  void dispose() {
    _hideTag?.cancel();
    _motion.dispose();
    _walk?.dispose();
    for (final p in [..._names.values, ..._signs.values]) {
      p.dispose();
    }
    super.dispose();
  }

  Applicant? _of(String id) =>
      [for (final s in widget.stages.values) ...s].where((a) => a.id == id).firstOrNull;

  TextPainter _name(Applicant a) => _names.putIfAbsent(
    a.id,
    () => TextPainter(
      text: TextSpan(
        text: a.first,
        style: T.style(11, 680, width: 80, height: 1).tint(Hues.slipInk),
      ),
      textDirection: TextDirection.ltr,
    )..layout(),
  );

  // Walking.

  void walkTo(Stage s) {
    final b = _plan?.bay(s);
    if (b != null) _stroll((b.from + b.to) / 2);
  }

  /// Brings a plant into view.
  void show(String id) {
    final spot = _plan?.spots[id];
    if (spot != null) _stroll(spot.at.dx);
  }

  void _stroll(double x) {
    final to = _plan!.walkTo(x);
    if (context.calm) return _walk!.jumpTo(to);
    final far = (to - _walk!.offset).abs();
    if (far < 2) return;
    _walk!.animateTo(
      to,
      duration: Duration(milliseconds: (380 + far * .7).round().clamp(380, 1100)),
      curve: Curves.easeInOutCubic,
    );
  }

  /// The view goes along with the pot, so that it never leaves the picture.
  void _along() {
    final ride = _ride, pot = _motion.pots[ride?.id];
    if (ride == null || pot == null) return;
    final f = ((pot.at.dx - ride.from) / (ride.to - ride.from)).clamp(0.0, 1.0);
    if (f == 1) _ride = null;
    _walk!.jumpTo(ui.lerpDouble(ride.view, ride.end, f)!);
  }

  void _walked() {
    final middle = _walk!.offset + _plan!.size.width / 2;
    final now = _plan!.bays
        .lastWhere((b) => b.from <= middle, orElse: () => _plan!.bays.first)
        .stage;
    if (now == _here) return;
    _here = now;
    afterFrame(this, () => widget.onWalk?.call(now));
  }

  // Growing.

  void _pick(Applicant a) {
    Buzz.tick(context);
    if (a.id == widget.picked) return widget.onOpen(a.id);
    widget.onPick(a.id);
    final x = _plan!.spots[a.id]!.at.dx - _walk!.offset;
    if (x < 90 || x > _plan!.size.width - 90) show(a.id);
  }

  void _grab(Applicant a) {
    _finger = Pull(
      a,
      _plan!.spots[a.id]!.unit * _motion.pots[a.id]!.look.tall,
      held: a.holds(context.campus.clock.now) != null,
    );
    _motion.grab(a.id);
    Buzz.tick(context);
    widget.onPick(a.id);
  }

  void _pull(Applicant a, double up) {
    final finger = _finger!;
    final turned = finger.by(up);
    _motion.pull(a.id, finger.growth);
    if (!turned || !finger.ripe) return;
    finger.free ? Buzz.tap(context) : _refuse(a);
  }

  void _letGo(Applicant a, double speed) {
    _motion.letGo(a.id, speed: speed / 60);
    if (_finger!.doesIt(speed)) moveOn(a.id);
  }

  /// Grows the plant one stage, if nothing is missing.
  void moveOn(String id) {
    final a = _of(id);
    if (a == null) return;
    widget.onLearned();
    if (!widget.onMoveOn(id)) return _refuse(a);
    if (context.calm) {
      // Without motion the plant stands in its new place after this frame.
      afterFrame(this, () => _grown(id));
    } else {
      setState(() => _tag = null);
    }
  }

  void _refuse(Applicant a) {
    Buzz.thud(context);
    _motion.shakeHead(a.id);
    _hideTag?.cancel();
    _hideTag = Timer(const Duration(seconds: 5), () => setState(() => _tag = null));
    setState(
      () => _tag = (
        a.id,
        a.holds(context.campus.clock.now) ??
            context.campus.admissions.blocker(a) ??
            'In flower already',
      ),
    );
  }

  void water(String id) => context.calm ? null : _motion.water(id);

  void _grown(String id) {
    if (!mounted) return;
    final a = _of(id);
    if (a == null) return;
    if (a.stage == Stage.enrolled) {
      Buzz.thud(context);
      final box = context.findRenderObject()! as RenderBox;
      final p = _motion.pots[id]!;
      PetalBurst.fire(
        context,
        p.look.species.flower,
        at: box.localToGlobal(p.at - Offset(_walk!.offset, stemAt(4) * p.unit)),
      );
    } else {
      Buzz.tap(context);
    }
    final from = _motion.pots[id]!.at.dx, to = _plan!.spots[id]!.at.dx;
    if ((to - from).abs() < 40) return show(id);
    _ride = (id: id, from: from, to: to, view: _walk!.offset, end: _plan!.walkTo(to));
  }

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final time = Ambient.of(context);
    final all = [for (final s in Stage.values) ...?widget.stages[s]];
    return LayoutBuilder(
      builder: (context, box) {
        final before = _plan;
        final plan = _plan = BenchPlan(box.biggest, widget.clear, {
          for (final s in Stage.values)
            s: [for (final a in widget.stages[s] ?? const <Applicant>[]) a.id],
        });
        _motion.aim(
          plan.spots,
          {
            for (final a in all)
              a.id: (
                look: PlantLook.of(a),
                growth: a.stage.level,
                droop: a.remindedToday(now) ? .1 : droopOf(a, a.need, now),
              ),
          },
          still:
              context.calm ||
              before == null ||
              before.size != plan.size ||
              before.clear != plan.clear,
        );
        final start = plan.spots[widget.picked]?.at.dx ?? 0;
        final walk = _walk ??= PageScroll(initialScrollOffset: plan.walkTo(start))
          ..addListener(_walked);
        if (_here == null) _begin(plan, plan.walkTo(start));
        final light = widget.light;
        final ready = [
          for (final a in all)
            if (a.stage.index > 0 && a.stage != Stage.enrolled && a.holds(now) == null) a.id,
        ];
        return Stack(
          fit: StackFit.expand,
          children: [
            Sky(hour: light.hour, dim: light.dark ? .22 : 0, sun: false, clouds: 2, horizon: .86),
            RepaintBoundary(child: CustomPaint(painter: OutsidePainter(plan, light, walk))),
            RepaintBoundary(
              child: CustomPaint(
                painter: HousePainter(
                  plan,
                  light,
                  walk,
                  _signs,
                  blooms: widget.stages[Stage.enrolled]?.length ?? 0,
                ),
              ),
            ),
            RepaintBoundary(
              child: CustomPaint(
                painter: PotsPainter(
                  plan,
                  light,
                  _motion,
                  walk,
                  time,
                  {for (final a in all) a.id: _name(a)},
                  picked: widget.picked,
                  ready: ready,
                  hint:
                      widget.hint && !context.calm && _of(widget.picked ?? '')?.holds(now) == null,
                ),
              ),
            ),
            Listener(
              onPointerDown: (_) => _ride = null,
              child: SingleChildScrollView(
                controller: walk,
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: SizedBox(
                  width: plan.width,
                  height: plan.size.height,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      for (final back in const [true, false])
                        for (final a in all)
                          if (plan.spots[a.id]!.back == back) _target(plan, a, now),
                      if (_tag case (final id, final text)?)
                        if (plan.spots[id] case final spot?) _tagOver(plan, id, text, spot),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  /// The stage in view before anybody has walked.
  void _begin(BenchPlan plan, double offset) {
    _here = plan.bays
        .lastWhere((b) => b.from <= offset + plan.size.width / 2, orElse: () => plan.bays.first)
        .stage;
    final here = _here!;
    afterFrame(this, () => widget.onWalk?.call(here));
  }

  Widget _target(BenchPlan plan, Applicant a, DateTime now) {
    final spot = plan.spots[a.id]!;
    final wide = BenchPlan.pitch(a.stage) * plan.unit;
    final tall = math.max(26.0, stemAt(a.stage.level) + (a.stage.index > 2 ? 22 : 8)) * spot.unit;
    return Positioned(
      key: ValueKey(a.id),
      left: spot.at.dx - wide / 2,
      width: wide,
      top: spot.at.dy - tall,
      height: tall + potTall * spot.unit,
      child: Semantics(
        button: true,
        selected: a.id == widget.picked,
        label: '${a.name}, ${a.stage.growth.toLowerCase()}. ${a.line(now)}',
        hint: a.id == widget.picked ? 'Opens the file' : 'Picks the plant',
        onTap: () => _pick(a),
        customSemanticsActions: {
          if (a.stage.next != null) CustomSemanticsAction(label: a.moveOn): () => moveOn(a.id),
        },
        child: RawGestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          gestures: {
            TapGestureRecognizer: GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
              TapGestureRecognizer.new,
              (r) => r.onTap = () => _pick(a),
            ),
            PullUp: GestureRecognizerFactoryWithHandlers<PullUp>(
              PullUp.new,
              (r) => r
                ..onStart = ((_) => _grab(a))
                ..onUpdate = ((d) => _pull(a, -d.delta.dy))
                ..onEnd = ((d) => _letGo(a, -d.velocity.pixelsPerSecond.dy)),
            ),
          },
        ),
      ),
    );
  }

  Widget _tagOver(BenchPlan plan, String id, String text, PotSpot spot) {
    const wide = 230.0;
    final view = _walk!.hasClients ? _walk!.offset : 0.0;
    final left = (spot.at.dx - wide / 2)
        .clamp(view + 8, math.max(view + 8, view + plan.size.width - wide - 8))
        .toDouble();
    final top = spot.at.dy - (stemAt(_of(id)?.stage.level ?? 0) + 34) * spot.unit;
    return Positioned(
      left: left,
      width: wide,
      top: top - 46,
      height: 46,
      child: Align(
        alignment: Alignment(((spot.at.dx - left) / wide * 2 - 1).clamp(-1, 1), 1),
        child: Appear(
          key: ValueKey(text),
          from: const Offset(0, 10),
          scale: .7,
          curve: Moves.bouncy,
          child: Press(
            onTap: () => widget.onOpen(id),
            hint: 'Opens the file there',
            child: Container(
              padding: const EdgeInsets.fromLTRB(11, 8, 7, 8),
              decoration: BoxDecoration(
                color: Paper.buff.of(context),
                borderRadius: BorderRadius.circular(5),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF1C1030).withValues(alpha: .3),
                    blurRadius: 9,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: FittedBox(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(text, style: T.label.tint(Hues.slipInk)),
                    const Icon(Icons.chevron_right_rounded, size: 18, color: Hues.slipInk),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
