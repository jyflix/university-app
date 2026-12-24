import 'dart:math' as math;
import 'dart:ui' as ui;

import '../../../../core/core.dart';

/// Where the planet and the path around it go in a scene of a given size.
class PlanetPlan {
  PlanetPlan(Size size, double top)
      : centre = Offset(size.width * .5, top + (size.height - 46 - top) / 2 + 6),
        orbit = math.min(size.width * .43, (size.height - 46 - top) / 2 - 20);
  final Offset centre;

  /// Radius of the path of the sun.
  final double orbit;
  double get ground => orbit * .53;

  /// Noon is up, and the day runs clockwise.
  static double angleAt(double hour) => (hour - 12) / 24 * 2 * math.pi;
  Offset at(double hour, [double? r]) {
    final a = angleAt(hour);
    return centre + Offset(math.sin(a), -math.cos(a)) * (r ?? orbit);
  }
}

/// The whole university on one small round planet. The sun and the moon go
/// around it, and wherever the sun stands, that is the time.
class PlanetScene extends StatelessWidget {
  const PlanetScene({super.key, required this.hour, required this.phoneHour, required this.held, required this.hint, required this.top});

  /// Hour shown.
  final double hour;

  /// Hour on the phone, marked on the path when it differs.
  final double phoneHour;
  final bool held;

  /// Shows that the sun can be moved.
  final bool hint;

  /// Free space above the path, for the headline.
  final double top;

  @override
  Widget build(BuildContext context) {
    final dim = context.hues.dark ? .22 : 0.0;
    final time = Ambient.of(context);
    return Stack(fit: StackFit.expand, children: [
      Sky(hour: hour, dim: dim, sun: false, clouds: 4, horizon: .95, seed: 9),
      RepaintBoundary(child: CustomPaint(painter: _PathPainter(hour, phoneHour, dim, top, time, held: held, hint: hint && !context.calm))),
      RepaintBoundary(child: CustomPaint(painter: _PlanetPainter(hour, dim, top, time))),
      LayoutBuilder(builder: (context, box) {
        final plan = PlanetPlan(box.biggest, top);
        final at = DateTime(2000).add(Duration(minutes: ((hour % 24) * 60).round()));
        return Stack(children: [
          Positioned.fromRect(
            rect: Rect.fromCircle(center: plan.centre, radius: plan.ground * .62),
            child: FittedBox(
              child: Column(children: [
                Text(Fmt.timeShort(at), style: T.figureLarge.tint(const Color(0xFFFFF4E2))),
                Text(at.hour < 12 ? 'am' : 'pm', style: T.label.size(19).tint(const Color(0xFFFFF4E2))),
              ]),
            ),
          ),
        ]);
      }),
    ]);
  }
}

class _PlanetPainter extends CustomPainter {
  _PlanetPainter(this.hour, this.dim, this.top, this.time) : super(repaint: time);
  final double hour;
  final double dim;
  final double top;
  final ValueNotifier<double> time;

  @override
  void paint(Canvas canvas, Size size) {
    final plan = PlanetPlan(size, top);
    final tone = SkyTone.at(hour, dim: dim);
    final t = time.value;
    final r = plan.ground;
    // Things are drawn for a planet of 74 and scaled with it.
    final k = r / 74;
    canvas
      ..save()
      ..translate(plan.centre.dx, plan.centre.dy)
      ..scale(k);

    void stand(double degrees, void Function() paint) {
      canvas
        ..save()
        ..rotate(degrees * math.pi / 180)
        ..translate(0, -70);
      paint();
      canvas.restore();
    }

    void block(double degrees, double w, double h, Block b) => stand(degrees, () => paintBlock(canvas, Rect.fromLTWH(-w / 2, -h, w, h + 3), tone, b, time: t));

    stand(26, () => paintTree(canvas, Offset.zero, 36, tone, seed: 3));
    stand(-23, () => paintTree(canvas, Offset.zero, 30, tone, seed: 5));
    stand(121, () => paintTree(canvas, Offset.zero, 38, tone, seed: 7));
    stand(-150, () => paintTree(canvas, Offset.zero, 36, tone, seed: 2));
    stand(-163, () => paintTree(canvas, Offset.zero, 26, tone, seed: 6));
    stand(0, () => paintClockTower(canvas, Offset.zero, 50, tone, hour: hour));
    block(55, 50, 33, const Block(wall: Color(0xFFE79A86), floors: 2, bays: 5, arches: true, seed: 8));
    block(-54, 52, 31, const Block(wall: Color(0xFFF1B98C), floors: 2, bays: 6, arches: true, seed: 3));
    block(158, 44, 42, const Block(wall: Color(0xFFB9A7E0), floors: 3, bays: 4, seed: 5, lit: .8));
    block(-122, 44, 25, const Block(wall: Color(0xFF8CC3B4), floors: 1, bays: 5, arches: true, seed: 6));
    stand(92, () => paintGulmohar(canvas, Offset.zero, 54, tone, time: t, seed: 7));
    stand(-90, () => paintGulmohar(canvas, Offset.zero, 50, tone, time: t, seed: 3));

    final a = PlanetPlan.angleAt(hour);
    canvas
      ..drawCircle(Offset.zero, 74, Paint()..color = tone.on(const Color(0xFF5E9C57)))
      ..save()
      ..clipPath(Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: 74)))
      ..drawCircle(Offset(math.sin(a), -math.cos(a)) * 26, 82, Paint()..color = tone.on(const Color(0xFF6FAE62)))
      ..restore()
      ..drawCircle(Offset.zero, 55, Paint()..color = tone.on(const Color(0xFF3F7748)));
    // Petals on the grass, thickest under the trees.
    final petal = Paint()..color = tone.on(const Color(0xFFE5391C));
    final d = Dice(12);
    for (var i = 0; i < 26; i++) {
      final side = i.isEven ? 0.0 : math.pi;
      final p = side + (d.unit() - .5) * 1.1;
      canvas.drawCircle(Offset(math.cos(p), math.sin(p)) * (58 + d.unit() * 14), .8 + d.unit() * .7, petal);
    }
    // The bus never stops going round, in front of everything.
    canvas
      ..rotate(t * 5 % 360 * math.pi / 180)
      ..translate(0, -60);
    paintBus(canvas, const Rect.fromLTWH(-14, -15, 30, 16), tone, color: const Color(0xFFF2B21E), turn: t);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PlanetPainter old) => old.hour != hour || old.dim != dim || old.top != top;
}

/// The path with its hours, the sun and the moon.
class _PathPainter extends CustomPainter {
  _PathPainter(this.hour, this.phoneHour, this.dim, this.top, this.time, {required this.held, required this.hint}) : super(repaint: held || hint ? time : null);
  final double hour;
  final double phoneHour;
  final double dim;
  final double top;
  final ValueNotifier<double> time;
  final bool held;
  final bool hint;

  @override
  void paint(Canvas canvas, Size size) {
    final plan = PlanetPlan(size, top);
    final tone = SkyTone.at(hour, dim: dim);
    final ink = tone.ink;
    final dot = Paint()..color = ink.withValues(alpha: .42);
    for (var h = 0; h < 24; h++) {
      canvas.drawCircle(plan.at(h.toDouble()), h % 6 == 0 ? 3.2 : 1.7, dot);
    }

    // How far the campus has been moved from the time on the phone.
    var gap = (hour - phoneHour) % 24;
    if (gap > 12) gap -= 24;
    if (gap.abs() > .05) {
      final from = PlanetPlan.angleAt(phoneHour) - math.pi / 2;
      canvas
        ..drawArc(
            Rect.fromCircle(center: plan.centre, radius: plan.orbit),
            from,
            gap / 24 * 2 * math.pi,
            false,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 4
              ..strokeCap = StrokeCap.round
              ..color = ink.withValues(alpha: .8))
        ..drawCircle(plan.at(phoneHour), 6.5, Paint()..color = ink);
    }

    final up = hour > sunrise - .5 && hour < sunset + .5;
    _moon(canvas, plan.at(hour + 12), up ? .5 : 1);
    if (up) _sun(canvas, plan.at(hour), tone);
    if (held || hint) {
      final wave = held ? 1.0 : .5 + .5 * math.sin(time.value * 2.4);
      final c = plan.at(up ? hour : hour + 12);
      final a = PlanetPlan.angleAt(up ? hour : hour + 12);
      final line = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = ink.withValues(alpha: .4 + .5 * wave);
      canvas
        ..save()
        ..translate(c.dx, c.dy)
        ..rotate(a);
      for (final s in const [-1.0, 1.0]) {
        final x = s * (34 + 4 * wave);
        canvas.drawPath(
            Path()
              ..moveTo(x - s * 4, -5)
              ..lineTo(x + s * 2, 1)
              ..lineTo(x - s * 4, 7),
            line);
      }
      canvas.restore();
    }
  }

  void _sun(Canvas canvas, Offset c, SkyTone tone) {
    final core = Color.lerp(const Color(0xFFFFF3C4), const Color(0xFFFFB05C), tone.glow)!;
    canvas
      ..drawCircle(c, 62, Paint()..shader = ui.Gradient.radial(c, 62, [core.withValues(alpha: .6), core.withValues(alpha: 0)]))
      ..drawCircle(c, 21, Paint()..color = core)
      ..drawCircle(c, 16.5, Paint()..color = Color.lerp(const Color(0xFFFFFFFF), const Color(0xFFFFD27E), tone.glow)!.withValues(alpha: .85));
  }

  void _moon(Canvas canvas, Offset c, double bright) {
    const pale = Color(0xFFF6EFD9);
    final r = 19 * (.6 + .4 * bright);
    if (bright == 1) canvas.drawCircle(c, 54, Paint()..shader = ui.Gradient.radial(c, 54, [pale.withValues(alpha: .32), pale.withValues(alpha: 0)]));
    canvas.drawPath(
        Path.combine(PathOperation.difference, Path()..addOval(Rect.fromCircle(center: c, radius: r)), Path()..addOval(Rect.fromCircle(center: c + Offset(r * .5, -r * .3), radius: r * .84))),
        Paint()..color = pale.withValues(alpha: bright));
  }

  @override
  bool shouldRepaint(_PathPainter old) =>
      old.hour != hour || old.phoneHour != phoneHour || old.dim != dim || old.top != top || old.held != held || old.hint != hint;
}
