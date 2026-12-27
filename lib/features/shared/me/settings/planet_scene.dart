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

  /// The angle of [hour] on the path, in radians clockwise from noon at the top.
  static double angleAt(double hour) => (hour - 12) / 24 * 2 * math.pi;

  /// 1 while the sun is up, 0 at night, and on the way between them for a
  /// good hour at both ends of the day.
  static double dayAt(double hour) {
    double ramp(double from) => Curves.easeInOut.transform(((hour - from) / 1.2).clamp(0.0, 1.0));
    return ramp(sunrise - 1.1) * (1 - ramp(sunset - .1));
  }

  Offset at(double hour, [double? r]) {
    final a = angleAt(hour);
    return centre + Offset(math.sin(a), -math.cos(a)) * (r ?? orbit);
  }
}

/// The whole university on one small round planet. The sun and the moon go
/// around it, and wherever the sun stands, that is the time.
class PlanetScene extends StatelessWidget {
  const PlanetScene({
    super.key,
    required this.hour,
    required this.phoneHour,
    required this.held,
    required this.hint,
    required this.top,
  });

  /// The hour shown, from 0 to 24.
  final double hour;

  /// Hour on the phone, marked on the path when it differs.
  final double phoneHour;

  /// What a finger carries: 0 for the sun, 12 for the moon, which is always
  /// that many hours away from it. Null while nobody holds either.
  final double? held;

  /// Whether to show that the sun can be moved.
  final bool hint;

  /// Free space above the path, for the headline.
  final double top;

  @override
  Widget build(BuildContext context) {
    final dim = context.hues.dark ? .22 : 0.0;
    final time = Ambient.of(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        Sky(hour: hour, dim: dim, sun: false, clouds: 4, horizon: .95, seed: 9),
        RepaintBoundary(
          child: CustomPaint(
            painter: _PathPainter(
              hour,
              phoneHour,
              dim,
              top,
              time,
              held: held,
              hint: hint && !context.calm,
            ),
          ),
        ),
        RepaintBoundary(child: CustomPaint(painter: _PlanetPainter(hour, dim, top, time))),
        LayoutBuilder(
          builder: (context, box) {
            final plan = PlanetPlan(box.biggest, top);
            final at = DateTime(2000).add(Duration(minutes: ((hour % 24) * 60).round()));
            return Stack(
              children: [
                Positioned.fromRect(
                  rect: Rect.fromCircle(center: plan.centre, radius: plan.ground * .62),
                  child: FittedBox(
                    child: Column(
                      children: [
                        Text(Fmt.timeShort(at), style: T.figureLarge.tint(const Color(0xFFFFF4E2))),
                        Text(
                          at.hour < 12 ? 'am' : 'pm',
                          style: T.label.size(19).tint(const Color(0xFFFFF4E2)),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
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
    final sky = SkyTone.at(hour, dim: dim);
    // A planet this small has its lamps close to everything, so it never gets
    // as dark as the sky around it.
    final tone = SkyTone(sky.top, sky.middle, sky.low, sky.night * .62, glow: sky.glow);
    final t = time.value;
    final r = plan.ground;
    if (sky.night > 0) {
      const lamp = Color(0xFFFFC46B);
      canvas.drawCircle(
        plan.centre,
        r * 2.1,
        Paint()
          ..shader = ui.Gradient.radial(
            plan.centre,
            r * 2.1,
            [
              for (final a in const [.4, .2, .06, .0]) lamp.withValues(alpha: a * sky.night),
            ],
            const [.42, .6, .8, 1],
          ),
      );
    }
    // Everything is drawn for a planet with a radius of 74 and scaled to the
    // real one.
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

    void block(double degrees, double w, double h, Block b) => stand(
      degrees,
      () => paintBlock(canvas, Rect.fromLTWH(-w / 2, -h, w, h + 3), tone, b, time: t),
    );

    stand(26, () => paintTree(canvas, Offset.zero, 36, tone, seed: 3));
    stand(-23, () => paintTree(canvas, Offset.zero, 30, tone, seed: 5));
    stand(121, () => paintTree(canvas, Offset.zero, 38, tone, seed: 7));
    stand(-150, () => paintTree(canvas, Offset.zero, 36, tone, seed: 2));
    stand(-163, () => paintTree(canvas, Offset.zero, 26, tone, seed: 6));
    stand(0, () => paintClockTower(canvas, Offset.zero, 50, tone, hour: hour));
    block(
      55,
      50,
      33,
      const Block(wall: Color(0xFFE79A86), floors: 2, bays: 5, arches: true, seed: 8),
    );
    block(
      -54,
      52,
      31,
      const Block(wall: Color(0xFFF1B98C), floors: 2, bays: 6, arches: true, seed: 3),
    );
    block(158, 44, 42, const Block(wall: Color(0xFFB9A7E0), floors: 3, bays: 4, seed: 5, lit: .8));
    block(
      -122,
      44,
      25,
      const Block(wall: Color(0xFF8CC3B4), floors: 1, bays: 5, arches: true, seed: 6),
    );
    stand(92, () => paintGulmohar(canvas, Offset.zero, 54, tone, time: t, seed: 7));
    stand(-90, () => paintGulmohar(canvas, Offset.zero, 50, tone, time: t, seed: 3));

    // The light falls from the sun, or from the moon on the other side.
    final a = PlanetPlan.angleAt(hour), day = PlanetPlan.dayAt(hour);
    canvas
      ..drawCircle(Offset.zero, 74, Paint()..color = tone.on(const Color(0xFF5E9C57)))
      ..save()
      ..clipPath(Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: 74)))
      ..drawCircle(
        Offset(math.sin(a), -math.cos(a)) * 26 * (2 * day - 1),
        82 - 6 * (1 - day),
        Paint()..color = tone.on(const Color(0xFF6FAE62)),
      )
      ..restore()
      ..drawCircle(Offset.zero, 55, Paint()..color = tone.on(const Color(0xFF3F7748)));
    // Petals on the grass, thickest under the trees.
    final petal = Paint()..color = tone.on(const Color(0xFFE5391C));
    final d = Dice(12);
    for (var i = 0; i < 26; i++) {
      final side = i.isEven ? 0.0 : math.pi;
      final p = side + (d.unit() - .5) * 1.1;
      canvas.drawCircle(
        Offset(math.cos(p), math.sin(p)) * (58 + d.unit() * 14),
        .8 + d.unit() * .7,
        petal,
      );
    }
    // The bus never stops going round, in front of everything.
    canvas
      ..rotate(t * 5 % 360 * math.pi / 180)
      ..translate(0, -60);
    paintBus(
      canvas,
      const Rect.fromLTWH(-14, -15, 30, 16),
      tone,
      color: const Color(0xFFF2B21E),
      turn: t,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PlanetPainter old) => old.hour != hour || old.dim != dim || old.top != top;
}

/// The path with its hours, the sun and the moon.
class _PathPainter extends CustomPainter {
  _PathPainter(
    this.hour,
    this.phoneHour,
    this.dim,
    this.top,
    this.time, {
    required this.held,
    required this.hint,
  }) : super(repaint: hint ? time : null);
  final double hour;
  final double phoneHour;
  final double dim;
  final double top;
  final ValueNotifier<double> time;
  final double? held;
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

    // An arc from the time on the phone to the hour shown.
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
            ..color = ink.withValues(alpha: .8),
        )
        ..drawCircle(plan.at(phoneHour), 6.5, Paint()..color = ink);
    }

    // The sun and the moon fade as the other takes over, but whichever a finger
    // holds stays visible.
    final day = PlanetPlan.dayAt(hour);
    _moon(canvas, plan.at(hour + 12), held == 12 ? 1 : 1 - .5 * day);
    _sun(canvas, plan.at(hour), tone, held == 0 ? .45 + .55 * day : day);
    if (held != null || hint) {
      final wave = held != null ? 1.0 : .5 + .5 * math.sin(time.value * 2.4);
      final body = hour + (held ?? (day > .5 ? 0 : 12));
      final c = plan.at(body);
      final a = PlanetPlan.angleAt(body);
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
          line,
        );
      }
      canvas.restore();
    }
  }

  void _sun(Canvas canvas, Offset c, SkyTone tone, double bright) {
    if (bright == 0) return;
    final core = Color.lerp(const Color(0xFFFFF3C4), const Color(0xFFFFB05C), tone.glow)!;
    canvas
      ..drawCircle(
        c,
        62,
        Paint()
          ..shader = ui.Gradient.radial(c, 62, [
            core.withValues(alpha: .6 * bright),
            core.withValues(alpha: 0),
          ]),
      )
      ..drawCircle(c, 21, Paint()..color = core.withValues(alpha: bright))
      ..drawCircle(
        c,
        16.5,
        Paint()
          ..color = Color.lerp(
            const Color(0xFFFFFFFF),
            const Color(0xFFFFD27E),
            tone.glow,
          )!.withValues(alpha: .85 * bright),
      );
  }

  void _moon(Canvas canvas, Offset c, double bright) {
    const pale = Color(0xFFF6EFD9);
    final r = 19 * (.6 + .4 * bright);
    canvas.drawCircle(
      c,
      54,
      Paint()
        ..shader = ui.Gradient.radial(c, 54, [
          pale.withValues(alpha: .32 * (2 * bright - 1)),
          pale.withValues(alpha: 0),
        ]),
    );
    canvas.drawPath(
      Path.combine(
        PathOperation.difference,
        Path()..addOval(Rect.fromCircle(center: c, radius: r)),
        Path()..addOval(Rect.fromCircle(center: c + Offset(r * .5, -r * .3), radius: r * .84)),
      ),
      Paint()..color = pale.withValues(alpha: bright),
    );
  }

  @override
  bool shouldRepaint(_PathPainter old) =>
      old.hour != hour ||
      old.phoneHour != phoneHour ||
      old.dim != dim ||
      old.top != top ||
      old.held != held ||
      old.hint != hint;
}
