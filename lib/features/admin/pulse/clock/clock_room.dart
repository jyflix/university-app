import 'dart:math' as math;

import 'package:flutter/scheduler.dart';

import '../../../../core/core.dart';
import '../parts.dart';
import 'caught_slip.dart';
import 'room_light.dart';
import 'room_paint.dart';
import 'train.dart';
import 'train_paint.dart';
import 'wheel_paint.dart';
import 'works.dart';

/// The registrar's room behind the great clock. Six wheels, one for each part
/// of the university, turn in front of the dial. Whatever waits for a decision
/// is caught in their teeth.
class ClockRoom extends StatefulWidget {
  const ClockRoom({
    super.key,
    required this.top,
    required this.clear,
    required this.hour,
    required this.readings,
    required this.waiting,
    required this.front,
    required this.onFront,
    required this.onOpen,
    required this.onPull,
    required this.onTurned,
    this.help,
    this.onHelp,
  });

  /// Where the headline ends when nothing special is going on, and where it
  /// ends now.
  final double top;
  final double clear;
  final double hour;
  final Map<Part, Reading> readings;
  final List<Decision> waiting;

  /// The part whose wheel has come closer, or null when all are in their places.
  final Part? front;
  final ValueChanged<Part?> onFront;
  final ValueChanged<Part> onOpen;
  final Future<void> Function(BuildContext sheet, Decision decision) onPull;

  /// Called when somebody has turned the works by hand.
  final VoidCallback onTurned;

  /// What is written on the red wheel. Null while nobody needs help.
  final String? help;
  final VoidCallback? onHelp;

  /// How many slips there is room for between the wheels.
  static const most = 5;

  @override
  State<ClockRoom> createState() => _ClockRoomState();
}

class _ClockRoomState extends State<ClockRoom> with SingleTickerProviderStateMixin {
  final _works = Works();
  final _ink = PlateInk();
  final _moved = ValueNotifier(0);
  late final Ticker _ticker = createTicker(_step);
  late ValueNotifier<double> _time;
  Duration _last = Duration.zero;
  TrainPlan? _plan;

  /// The wheel under the finger, its last angle, and how far it went.
  Wheel? _held;
  double _angle = 0;
  double _far = 0;
  int _tooth = 0;
  Duration _buzzed = Duration.zero;

  /// The last slip is out, but nobody has seen the works run yet.
  bool _freed = false;

  /// The plates that are turning over to a new number, each from 1 to 0, and the
  /// old numbers they still show in the first half of the turn.
  final _flips = <Part, double>{};
  final _shown = <Part, String>{};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _time = Ambient.of(context);
    _works.setJammed(widget.waiting.isNotEmpty, _time.value);
    if (_freed) _celebrate();
  }

  /// Celebrates that nothing is caught any more: the train leaps ahead before it
  /// finds its beat, and petals fly. This waits until the registrar is back from
  /// the page where the last slip was decided.
  void _celebrate() {
    if (!(ModalRoute.of(context)?.isCurrent ?? true) || !TickerMode.valuesOf(context).enabled) {
      return;
    }
    _freed = false;
    if (widget.waiting.isNotEmpty) return;
    _works.push(26);
    Buzz.thud(context);
    afterFrame(this, () => PetalBurst.fire(context, RoleLook.of(Role.admin).flower, count: 34));
    _wake();
  }

  @override
  void didUpdateWidget(ClockRoom old) {
    super.didUpdateWidget(old);
    final calm = context.calm;
    for (final MapEntry(key: part, value: now) in widget.readings.entries) {
      final before = old.readings[part]?.figure;
      if (before == null || before == now.figure || calm) continue;
      _shown[part] = before;
      _flips[part] = 1;
      _wake();
    }
    if (old.waiting.isNotEmpty != widget.waiting.isNotEmpty) {
      _works.setJammed(widget.waiting.isNotEmpty, _time.value);
      if (widget.waiting.isEmpty && !calm) {
        _freed = true;
        _celebrate();
      }
    }
    if (old.front != widget.front) {
      if (calm) {
        _works.jump(widget.front?.index);
        _moved.value++;
      } else {
        _wake();
      }
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _moved.dispose();
    _ink.dispose();
    super.dispose();
  }

  void _wake() {
    if (_ticker.isActive) return;
    _last = Duration.zero;
    _ticker.start();
  }

  void _step(Duration at) {
    final dt = ((at - _last).inMicroseconds / 1e6).clamp(0.0, .034);
    _last = at;
    var busy = _works.step(dt, widget.front?.index);
    for (final part in [..._flips.keys]) {
      final left = _flips[part]! - dt * 2.4;
      if (left <= .5) _shown.remove(part);
      left <= 0 ? _flips.remove(part) : _flips[part] = left;
      busy = true;
    }
    if (_works.speed != 0) _click(at);
    _moved.value++;
    if (!busy) _ticker.stop();
  }

  /// Lets the phone tick for every tooth that passes, but not faster than a
  /// finger can tell the ticks apart.
  void _click(Duration at) {
    final tooth = _works.travel(_time.value).floor();
    if (tooth == _tooth) return;
    _tooth = tooth;
    if (at < _buzzed) _buzzed = Duration.zero;
    if (at - _buzzed < const Duration(milliseconds: 34)) return;
    _buzzed = at;
    Buzz.tick(context);
  }

  (Offset, double) _place(Wheel w) => placeOf(_plan!, w, _works.fronts[w.part.index]);

  /// The wheel at [at]. One that came closer lies over the others.
  Wheel? _wheelAt(Offset at) {
    final plan = _plan;
    if (plan == null) return null;
    final order = [...plan.wheels]
      ..sort((a, b) => _works.fronts[b.part.index].compareTo(_works.fronts[a.part.index]));
    for (final w in order) {
      final (hub, scale) = _place(w);
      if ((at - hub).distance <= w.reach * scale) return w;
      if (_works.fronts[w.part.index] > .5) return null;
    }
    return null;
  }

  void _grab(Offset at) {
    final w = _wheelAt(at)!;
    _held = w;
    _angle = (at - _place(w).$1).direction;
    _far = 0;
    _works.drag(0);
    if (!context.calm) _wake();
  }

  void _turn(DragUpdateDetails d) {
    final w = _held;
    if (w == null) return;
    final from = d.localPosition - _place(w).$1;
    _far += d.delta.distance;
    if (from.distance < w.radius * .12) return;
    var by = from.direction - _angle;
    if (by > math.pi) by -= 2 * math.pi;
    if (by < -math.pi) by += 2 * math.pi;
    _angle = from.direction;
    if (_far < 6) return;
    _works.drag(by * w.way * w.teeth / (2 * math.pi));
    _moved.value++;
    final tooth = _works.travel(_time.value).floor();
    if (tooth != _tooth) {
      _tooth = tooth;
      _works.jammed ? Buzz.tap(context) : Buzz.tick(context);
    }
  }

  void _letGo(Offset speed) {
    final w = _held;
    _held = null;
    if (w == null) return;
    if (_far < 6) {
      _works.letGo(0);
      Buzz.tap(context);
      widget.onFront(widget.front == w.part ? null : w.part);
      return;
    }
    final scale = _place(w).$2;
    final arm = Offset.fromDirection(_angle);
    // Only the part of the movement that goes round the hub turns the wheel.
    final round = arm.dx * speed.dy - arm.dy * speed.dx;
    final teeth = round / (w.radius * scale) * w.way * w.teeth / (2 * math.pi);
    if (context.calm) {
      _works
        ..letGo(0)
        ..jump(widget.front?.index);
      _moved.value++;
    } else {
      _works.letGo(teeth);
      _wake();
    }
    widget.onTurned();
  }

  /// Turns the works without a drag, for screen readers.
  void _nudge(Wheel w, int by) {
    context.calm ? _works.drag(by * 3) : _works.push(by * 9);
    _works.held = false;
    _moved.value++;
    if (!context.calm) _wake();
    Buzz.tick(context);
  }

  @override
  Widget build(BuildContext context) {
    final light = RoomLight(widget.hour, dark: context.hues.dark);
    return LayoutBuilder(
      builder: (context, box) {
        // The page stretches the scene when it is pulled down. The works stay as
        // they are.
        var plan = _plan;
        if (plan == null ||
            plan.top != widget.top ||
            plan.clear != widget.clear ||
            plan.size.width != box.maxWidth ||
            (plan.size.height - box.maxHeight).abs() > .5) {
          plan = _plan = TrainPlan(box.biggest, widget.top, widget.clear);
        }
        final caught = _caught();
        final look = TrainLook(
          plan: plan,
          light: light,
          readings: widget.readings,
          ink: _ink,
          works: _works,
          flips: _flips,
          shown: _shown,
          help: widget.help,
          caught: caught.keys.toList(),
        );
        final moves = Listenable.merge([_time, _moved]);
        Widget train(TrainLayer layer) => IgnorePointer(
          child: RepaintBoundary(
            child: CustomPaint(
              size: Size.infinite,
              painter: TrainPainter(look, layer, _time, moves),
            ),
          ),
        );
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTap: () => widget.onFront(null),
          child: Stack(
            fit: StackFit.expand,
            children: [
              RepaintBoundary(child: CustomPaint(painter: RoomPainter(plan, light))),
              RepaintBoundary(child: CustomPaint(painter: GlassPainter(plan, light, _time))),
              RepaintBoundary(child: CustomPaint(painter: DialPainter(plan, light))),
              EagerDrag(
                catches: (at) => _wheelAt(at) != null,
                onStart: _grab,
                onMove: _turn,
                onEnd: _letGo,
                child: train(TrainLayer.wheels),
              ),
              for (final MapEntry(key: mesh, value: d) in caught.entries) _slip(plan, mesh, d),
              train(TrainLayer.grip),
              train(TrainLayer.front),
              if (widget.help != null) _helpTarget(plan),
              for (final w in plan.wheels) _spoken(plan, w),
              if (widget.front case final part?) _open(plan, part),
            ],
          ),
        );
      },
    );
  }

  /// The order in which the places between the wheels fill up. Place 0 is
  /// between the first wheel and the second.
  static const _order = [4, 3, 0, 2, 1];
  static const _leans = [.36, -.3, .26, .5, -.26];

  /// The place of each slip, counted as in [_order]. A slip stays there when
  /// another one is decided, and a free place goes to the next in line.
  final _places = <AppLink, int>{};

  Map<int, Decision> _caught() {
    _places.removeWhere((link, _) => !widget.waiting.any((d) => d.link == link));
    for (final d in widget.waiting) {
      if (_places.length == ClockRoom.most) break;
      _places.putIfAbsent(d.link, () => _order.firstWhere((m) => !_places.containsValue(m)));
    }
    return {for (final d in widget.waiting) ?_places[d.link]: d};
  }

  /// The teeth on both sides jerk when a slip gets loose.
  void _jerk(bool free) {
    if (context.calm || !_works.jammed) return;
    _works.push(free ? 26 : -12);
    _wake();
  }

  Widget _slip(TrainPlan plan, int mesh, Decision d) {
    const s = CaughtSlip.size;
    // Clear of the plates, so that every face can be seen.
    final at =
        plan.mesh(mesh) +
        switch (mesh) {
          0 => const Offset(10, 7),
          3 => Offset(s.width * .62, s.height * .5),
          _ => Offset.zero,
        };
    return Positioned(
      left: at.dx - s.width / 2,
      top: at.dy - s.height * .84,
      width: s.width,
      height: s.height,
      child: IgnorePointer(
        ignoring: widget.front != null,
        child: CaughtSlip(
          d,
          key: ValueKey(d.link),
          works: _works,
          lean: _leans[mesh],
          onFree: _jerk,
          onPull: (sheet) => widget.onPull(sheet, d),
        ),
      ),
    );
  }

  Widget _helpTarget(TrainPlan plan) => Positioned.fromRect(
    rect: Rect.fromCircle(center: plan.alarm, radius: plan.alarmRadius + 6),
    child: Press(
      onTap: widget.onHelp,
      label: 'Someone needs help. Open the alarm',
      child: const SizedBox.expand(),
    ),
  );

  /// What a screen reader finds where the wheel is. Fingers go through it.
  Widget _spoken(TrainPlan plan, Wheel w) {
    final r = widget.readings[w.part]!;
    return Positioned.fromRect(
      rect: Rect.fromCircle(center: w.hub, radius: math.max(24, w.radius * .7)),
      child: Semantics(
        button: true,
        label: '${w.part.label}. ${r.line}. ${r.below}',
        hint: 'Brings the wheel closer',
        value: r.figure,
        increasedValue: r.figure,
        decreasedValue: r.figure,
        onTap: () => widget.onFront(widget.front == w.part ? null : w.part),
        onIncrease: () => _nudge(w, 1),
        onDecrease: () => _nudge(w, -1),
        child: const SizedBox.expand(),
      ),
    );
  }

  Widget _open(TrainPlan plan, Part part) => AnimatedBuilder(
    animation: _moved,
    builder: (context, button) {
      final t = ((_works.fronts[part.index] - .6) / .4).clamp(0.0, 1.0);
      return Positioned(
        left: 0,
        right: 0,
        top: plan.front.dy + plan.frontRadius * .34,
        child: Center(
          child: Opacity(
            opacity: t,
            child: Transform.scale(scale: .8 + .2 * t, child: button),
          ),
        ),
      );
    },
    child: Press(
      onTap: () => widget.onOpen(part),
      child: SizedBox(
        height: 48,
        child: Center(
          child: DecoratedBox(
            decoration: ShapeDecoration(color: Hues.slipInk, shape: Corners.soft(16)),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    widget.readings[part]!.open,
                    textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.15),
                    style: T.label.tint(const Color(0xFFFFF4E2)),
                  ),
                  const SizedBox(width: 4),
                  const Icon(Icons.chevron_right_rounded, size: 20, color: Color(0xFFFFF4E2)),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
