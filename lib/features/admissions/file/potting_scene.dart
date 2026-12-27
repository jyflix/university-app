import 'package:flutter/gestures.dart' show TapGestureRecognizer;
import 'package:flutter/semantics.dart';

import '../../../core/core.dart';
import '../../shared/applicants/plant_brush.dart';
import '../../shared/applicants/plant_look.dart';
import '../../shared/applicants/words.dart';
import '../garden/greenhouse_light.dart';
import '../plant/pot_brush.dart';
import '../plant/pot_motion.dart';
import '../plant/pull.dart';

/// One plant on the potting table, measured against a garden stake with every
/// stage marked on it. It is pulled up here just as in the greenhouse.
class PottingScene extends StatefulWidget {
  const PottingScene({
    super.key,
    required this.a,
    required this.clear,
    required this.light,
    required this.fresh,
    required this.hint,
    required this.onMoveOn,
    required this.onRefused,
  });
  final Applicant a;
  final double clear;
  final GreenhouseLight light;

  /// The seed has only just been planted, and falls into the pot.
  final bool fresh;
  final bool hint;

  /// Called when the plant was pulled up far enough. It grows once the stage of
  /// the applicant has changed.
  final VoidCallback onMoveOn;

  /// Called when somebody pulls the plant up but its file cannot move on.
  final VoidCallback onRefused;

  @override
  State<PottingScene> createState() => PottingSceneState();
}

/// Public, so that the page can [water] the plant.
class PottingSceneState extends State<PottingScene> with SingleTickerProviderStateMixin, InView {
  late final _motion = PotMotion(this, onGrown: _grown);
  Map<Stage, TextPainter> _marks = const {};
  Pull? _finger;
  Size? _size;
  double? _clear;

  @override
  void inView(bool on) => _motion.waits = !on;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _forget();
    _marks = {
      for (final s in Stage.values)
        s: TextPainter(
          text: TextSpan(text: s.growth, style: T.printed.size(12.5).tint(Hues.slipInk)),
          textDirection: TextDirection.ltr,
        )..layout(),
    };
  }

  void _forget() {
    for (final m in _marks.values) {
      m.dispose();
    }
  }

  @override
  void dispose() {
    _forget();
    _motion.dispose();
    super.dispose();
  }

  void water() => context.calm ? null : _motion.water(widget.a.id);

  void shakeHead() {
    Buzz.thud(context);
    _motion.shakeHead(widget.a.id);
  }

  void _grown(String id) {
    if (!mounted) return;
    if (widget.a.stage != Stage.enrolled) return Buzz.tap(context);
    Buzz.thud(context);
    final p = _motion.pots[id]!;
    PetalBurst.fire(
      context,
      p.look.species.flower,
      at: (context.findRenderObject()! as RenderBox).localToGlobal(
        p.at - Offset(0, stemAt(4) * p.unit),
      ),
    );
  }

  MovingPot get _pot => _motion.pots[widget.a.id]!;

  void _grab() {
    _finger = Pull(
      widget.a,
      _pot.unit * _pot.look.tall,
      held: widget.a.holds(context.campus.clock.now) != null,
    );
    _motion.grab(widget.a.id);
    Buzz.tick(context);
  }

  void _pull(double up) {
    final f = _finger!;
    final turned = f.by(up);
    _motion.pull(widget.a.id, f.growth);
    if (turned && f.ripe) f.free ? Buzz.tap(context) : _refuse();
  }

  void _refuse() {
    shakeHead();
    widget.onRefused();
  }

  void _letGo(double speed) {
    _motion.letGo(widget.a.id, speed: speed / 60);
    if (_finger!.doesIt(speed)) widget.onMoveOn();
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.a;
    final now = context.watchNow();
    final look = PlantLook.of(a);
    final free = !a.withdrawn && a.stage.next != null;
    return LayoutBuilder(
      builder: (context, box) {
        final size = box.biggest;
        final table = size.height - 52;
        final unit = ((table - widget.clear - 8) / (potTall + stemAt(4) * look.tall + 22)).clamp(
          .7,
          1.5,
        );
        final soil = Offset(size.width * .64, table - potTall * unit - 1);
        _motion.aim(
          {a.id: (at: soil, unit: unit, back: false)},
          {
            a.id: (
              look: look,
              growth: a.stage.level,
              droop: !a.withdrawn && a.remindedToday(now) ? .1 : droopOf(a, a.need, now),
            ),
          },
          still: context.calm || (_size != null && (_size != size || _clear != widget.clear)),
          fall: widget.fresh,
        );
        _size = size;
        _clear = widget.clear;
        final tall = (stemAt(4) + 26) * unit;
        return Stack(
          fit: StackFit.expand,
          children: [
            Sky(
              hour: widget.light.hour,
              dim: widget.light.dark ? .22 : 0,
              sun: false,
              clouds: 2,
              horizon: .9,
            ),
            RepaintBoundary(
              child: CustomPaint(painter: _TablePainter(widget.light, widget.clear, table)),
            ),
            RepaintBoundary(
              child: CustomPaint(
                painter: _PlantPainter(
                  widget.light,
                  _motion,
                  Ambient.of(context),
                  _marks,
                  a,
                  hint: widget.hint && free && a.holds(now) == null && !context.calm,
                ),
              ),
            ),
            Positioned(
              left: soil.dx - 70 * unit,
              width: 140 * unit,
              top: soil.dy - tall,
              height: tall + potTall * unit,
              child: Semantics(
                image: true,
                label:
                    '${a.first}’s plant: ${a.stage.growth.toLowerCase()}, stage ${a.stage.index + 1} of 5',
                customSemanticsActions: {
                  if (free) CustomSemanticsAction(label: a.moveOn): widget.onMoveOn,
                },
                child: RawGestureDetector(
                  behavior: HitTestBehavior.opaque,
                  excludeFromSemantics: true,
                  gestures: {
                    TapGestureRecognizer:
                        GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
                          TapGestureRecognizer.new,
                          (r) => r.onTap = () => context.calm ? null : _motion.nod(a.id),
                        ),
                    PullUp: GestureRecognizerFactoryWithHandlers<PullUp>(
                      PullUp.new,
                      (r) => r
                        ..onStart = ((_) => _grab())
                        ..onUpdate = ((d) => _pull(-d.delta.dy))
                        ..onEnd = ((d) => _letGo(-d.velocity.pixelsPerSecond.dy)),
                    ),
                  },
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// The window behind the table, and the table.
class _TablePainter extends CustomPainter {
  _TablePainter(this.light, this.clear, this.table);
  final GreenhouseLight light;
  final double clear;
  final double table;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, tone = light.sky;
    final fill = Paint();
    paintHills(canvas, size, tone, y: table - 44, seed: 11);
    for (final (x, h, seed) in const [(.07, 92.0, 3), (.9, 120.0, 8), (.32, 60.0, 5)]) {
      paintTree(canvas, Offset(w * x, table + 8), h, tone, far: .3, seed: seed);
    }
    canvas.drawRect(
      Offset.zero & size,
      fill..color = const Color(0xFFEFFAF3).withValues(alpha: .16 * (1 - tone.night)),
    );
    final iron = light.on(const Color(0xFFFFF8EA)), deep = light.on(const Color(0xFFD8D3C2));
    final bar = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..color = iron.withValues(alpha: .85);
    final pane = w / 3;
    for (var i = 0; i < 3; i++) {
      canvas.drawPath(
        Path()
          ..moveTo(i * pane, table)
          ..lineTo(i * pane, clear + 40)
          ..cubicTo(i * pane, clear + 8, (i + 1) * pane, clear + 8, (i + 1) * pane, clear + 40)
          ..lineTo((i + 1) * pane, table),
        bar,
      );
    }
    canvas
      ..drawRect(Rect.fromLTRB(0, clear + 4, w, clear + 10), fill..color = iron)
      ..drawRect(Rect.fromLTRB(0, clear + 8.5, w, clear + 11), fill..color = deep)
      ..drawRect(
        Rect.fromLTRB(0, table - 6, w, table + 4),
        fill..color = light.on(const Color(0xFFE3AC72)),
      )
      ..drawRect(
        Rect.fromLTRB(0, table + 4, w, table + 16),
        fill..color = light.on(const Color(0xFFC98A52)),
      )
      ..drawRect(
        Rect.fromLTRB(0, table + 16, w, size.height),
        fill..color = light.low(const Color(0xFF8E5732)),
      );
    // Crumbs of soil on the table.
    final crumbs = Dice(5);
    for (var i = 0; i < 16; i++) {
      canvas.drawCircle(
        Offset(w * (.76 + crumbs.unit() * .2), table - 1 - crumbs.unit() * 3),
        1 + crumbs.unit() * 1.8,
        fill..color = light.on(const Color(0xFF5B3A2B)),
      );
    }
  }

  @override
  bool shouldRepaint(_TablePainter old) =>
      old.light != light || old.clear != clear || old.table != table;
}

class _PlantPainter extends CustomPainter {
  _PlantPainter(this.light, this.motion, this.time, this.marks, this.a, {required this.hint})
    : super(repaint: Listenable.merge([motion, time]));
  final GreenhouseLight light;
  final PotMotion motion;
  final ValueNotifier<double> time;
  final Map<Stage, TextPainter> marks;
  final Applicant a;
  final bool hint;

  @override
  void paint(Canvas canvas, Size size) {
    final pot = motion.pots[a.id];
    if (pot == null) return;
    _stake(canvas, pot);
    // The can stands ready, unless it is up in the air.
    if (pot.water <= 0) {
      canvas
        ..save()
        ..translate(size.width * .12, pot.at.dy + potTall * pot.unit)
        ..scale(-1, 1);
      paintCan(canvas, light.on);
      canvas.restore();
    }
    final brush = PotBrush(canvas, light.on, time.value)..pot(pot);
    if (hint) brush.nudge(pot);
  }

  /// A wooden stake beside the pot. The mark the plant has reached lights up.
  void _stake(Canvas canvas, MovingPot pot) {
    final u = pot.unit, k = pot.look.tall * u;
    final x = pot.at.dx - 58 * u;
    final fill = Paint();
    final top = pot.at.dy - stemAt(4) * k - 14 * u;
    final stake = Rect.fromLTRB(x, top, x + 9 * u, pot.at.dy + potTall * u);
    canvas
      ..drawPath(
        Path()..addPolygon([
          Offset(stake.left, stake.top + 5 * u),
          Offset(stake.center.dx, stake.top - 2 * u),
          Offset(stake.right, stake.top + 5 * u),
          stake.bottomRight,
          stake.bottomLeft,
        ], true),
        fill..color = light.on(const Color(0xFFF0D9AE)),
      )
      ..drawRect(
        Rect.fromLTRB(stake.center.dx + 1.5 * u, stake.top + 4 * u, stake.right, stake.bottom),
        fill..color = light.on(const Color(0xFFD9BC88)),
      );
    for (final s in Stage.values) {
      final y = pot.at.dy - stemAt(s.level) * k;
      final here = (pot.growth - s.level).abs() < .5;
      final words = marks[s]!;
      canvas.drawRect(
        Rect.fromLTRB(stake.left, y - 1, stake.right, y + 1),
        fill..color = light.on(const Color(0xFF7E4A2A)),
      );
      final flag = RRect.fromRectAndRadius(
        Rect.fromLTWH(
          stake.left - words.width - 17,
          y - words.height / 2 - 2.5,
          words.width + 13,
          words.height + 5,
        ),
        const Radius.circular(3),
      );
      canvas
        ..drawRRect(
          flag,
          fill
            ..color = here ? light.on(const Color(0xFFFFE079)) : light.on(const Color(0xFFFFF4E2)),
        )
        ..drawRect(
          Rect.fromLTRB(flag.right, y - .8, stake.left, y + .8),
          fill..color = light.on(const Color(0xFF7E4A2A)),
        );
      words.paint(canvas, Offset(flag.left + 6.5, flag.top + 2.5));
    }
  }

  @override
  bool shouldRepaint(_PlantPainter old) =>
      old.light != light || old.a != a || old.hint != hint || old.marks != marks;
}
