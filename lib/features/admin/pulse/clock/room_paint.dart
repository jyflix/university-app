import 'dart:math' as math;
import 'dart:ui' as ui;

import '../../../../core/core.dart';
import 'room_light.dart';
import 'train.dart';

/// What the milk glass lets through: the sky of the hour, a branch of the
/// gulmohar outside, and the roofs of the campus below, all a little pale.
class GlassPainter extends CustomPainter {
  GlassPainter(this.plan, this.light, this.time) : super(repaint: time);
  final TrainPlan plan;
  final RoomLight light;
  final ValueNotifier<double> time;

  @override
  void paint(Canvas canvas, Size size) {
    final r = plan.dialRadius, tone = light.sky;
    final box = Size.square(r * 2);
    canvas
      ..save()
      ..translate(plan.dial.dx - r, plan.dial.dy - r)
      ..clipPath(Path()..addOval(Offset.zero & box));
    SkyPainter(
      hour: light.hour,
      time: time,
      dim: light.dark ? .12 : 0,
      clouds: 3,
      horizon: .62,
      peak: .16,
    ).paint(canvas, box);
    paintHills(canvas, box, tone, y: r * 1.02, seed: 4);
    final u = r / 130;
    Rect block(double x, double top, double w) =>
        Rect.fromLTRB(r * 2 * x, r * top, r * 2 * x + w * u, r * 2);
    paintBlock(
      canvas,
      block(.12, .86, 84),
      tone,
      const Block(wall: Color(0xFFF1B98C), floors: 4, bays: 5, seed: 3),
      far: .28,
    );
    paintBlock(
      canvas,
      block(.62, .92, 92),
      tone,
      const Block(wall: Color(0xFFE59A86), floors: 4, bays: 6, seed: 6),
      far: .28,
    );
    paintTree(canvas, Offset(r * 1.02, r * 1.3), 60 * u, tone, far: .2, seed: 4);
    paintGulmohar(canvas, Offset(r * 1.98, r * 1.5), r * 1.18, tone, time: time.value, seed: 7);
    // The milk in the glass. After dark the lamp shines on it from inside.
    canvas
      ..drawPaint(
        Paint()..color = Color.lerp(const Color(0x59FFF8EC), const Color(0x1FFFD9A0), light.lamp)!,
      )
      ..drawPaint(
        Paint()
          ..shader = ui.Gradient.radial(
            Offset(r, r),
            r,
            [
              const Color(0x00FFF4E2),
              const Color(0x00FFF4E2),
              Color.lerp(const Color(0x66FFF4E2), const Color(0x22FFC97A), light.lamp)!,
            ],
            const [0, .55, 1],
          ),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(GlassPainter old) => old.plan != plan || old.light != light;
}

/// The iron of the dial as it looks from behind: the numbers run backwards and
/// the hands are shadows on the glass.
class DialPainter extends CustomPainter {
  DialPainter(this.plan, this.light);
  final TrainPlan plan;
  final RoomLight light;

  static const _numerals = [
    'XII',
    'I',
    'II',
    'III',
    'IIII',
    'V',
    'VI',
    'VII',
    'VIII',
    'IX',
    'X',
    'XI',
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final r = plan.dialRadius;
    final shade = light.iron.withValues(alpha: ui.lerpDouble(.72, .82, light.lamp));
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..color = shade;
    canvas
      ..save()
      ..translate(plan.dial.dx, plan.dial.dy)
      // From inside, everything on the dial is the wrong way round.
      ..scale(-1, 1);
    canvas
      ..drawCircle(Offset.zero, r * .93, line..strokeWidth = r * .012)
      ..drawCircle(Offset.zero, r * .66, line..strokeWidth = r * .014);
    for (var i = 0; i < 60; i++) {
      final a = i * math.pi / 30, five = i % 5 == 0;
      final d = Offset(math.sin(a), -math.cos(a));
      canvas.drawLine(
        d * r * (five ? .885 : .905),
        d * r * .93,
        line..strokeWidth = r * (five ? .024 : .011),
      );
    }
    for (var i = 0; i < 12; i++) {
      final a = i * math.pi / 6;
      final word = TextPainter(
        text: TextSpan(
          text: _numerals[i],
          style: T.style(r * .175, 760, width: 78, height: 1).tint(shade),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      canvas
        ..save()
        ..rotate(a)
        ..translate(-word.width / 2, -r * .775 - word.height / 2);
      word.paint(canvas, Offset.zero);
      canvas.restore();
      word.dispose();
      // Bars that hold the panes, between the numbers.
      final d = Offset(math.sin(a + math.pi / 12), -math.cos(a + math.pi / 12));
      canvas.drawLine(
        d * r * .66,
        d * r * .88,
        line
          ..strokeWidth = r * .01
          ..color = shade.withValues(alpha: shade.a * .5),
      );
      line.color = shade;
    }
    _hand(canvas, light.hour / 12, r * .47, r * .075);
    _hand(canvas, light.hour % 1, r * .72, r * .05);
    canvas
      ..drawCircle(Offset.zero, r * .06, Paint()..color = light.iron)
      ..restore();
    // The frame in the wall.
    canvas
      ..drawCircle(
        plan.dial,
        r * 1.03,
        line
          ..strokeWidth = r * .085
          ..color = light.iron,
      )
      ..drawArc(
        Rect.fromCircle(center: plan.dial, radius: r * 1.055),
        -2.9,
        1.5,
        false,
        line
          ..strokeWidth = r * .018
          ..strokeCap = StrokeCap.round
          ..color = light.ironLight,
      );
  }

  void _hand(Canvas canvas, double turn, double long, double wide) {
    canvas
      ..save()
      ..rotate(turn * 2 * math.pi);
    final hand = Path()
      ..moveTo(-wide * .34, long * .16)
      ..lineTo(-wide * .5, -long * .56)
      ..lineTo(0, -long)
      ..lineTo(wide * .5, -long * .56)
      ..lineTo(wide * .34, long * .16)
      ..close();
    canvas
      ..drawPath(hand, Paint()..color = light.iron.withValues(alpha: .86))
      ..restore();
  }

  @override
  bool shouldRepaint(DialPainter old) => old.plan != plan || old.light != light;
}

/// The room around the dial: brick, a beam to sit on, and the lamp.
class RoomPainter extends CustomPainter {
  RoomPainter(this.plan, this.light, {this.bare = false});
  final TrainPlan plan;
  final RoomLight light;

  /// Whether this is another wall of the same room, without the dial.
  final bool bare;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height, c = plan.dial, r = plan.dialRadius;
    final p = Paint();
    canvas
      ..drawRect(Offset.zero & size, p..color = light.wall)
      ..drawRect(Rect.fromLTRB(0, plan.top + plan.field * .55, w, h), p..color = light.wallDeep);
    // A few bricks came out of the kiln lighter or darker. There are fewer of
    // them behind the headline.
    final d = Dice(41);
    const tall = 15.0, wide = 38.0;
    for (var row = 0; row * tall < h; row++) {
      for (var i = -1; i * wide < w; i++) {
        final roll = d.unit();
        final calm = row * tall < plan.top;
        if (roll > (calm ? .07 : .3)) continue;
        final box = Rect.fromLTWH(
          i * wide + (row.isOdd ? wide / 2 : 0),
          row * tall,
          wide - 2.5,
          tall - 2.5,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(box, const Radius.circular(2)),
          p..color = calm || roll < .16 ? light.wallLight : light.wallDeep,
        );
      }
    }
    if (bare) {
      _light(canvas, size);
      return;
    }
    // An arch of bricks on edge around the dial.
    final arch = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * .15
      ..color = light.wallLight;
    canvas.drawCircle(c, r * 1.14, arch);
    final joint = Paint()
      ..strokeWidth = 2
      ..color = light.wallDeep;
    for (var i = 0; i < 52; i++) {
      final o = Offset.fromDirection(i * math.pi / 26);
      canvas.drawLine(c + o * r * 1.06, c + o * r * 1.22, joint);
    }
    _light(canvas, size);
    _beam(canvas);
    _lamp(canvas, size);
  }

  /// Daylight falls into the room from the dial. The lamp takes over at dusk.
  void _light(Canvas canvas, Size size) {
    final c = plan.dial, r = plan.dialRadius, day = 1 - light.lamp;
    final low = light.sky.glow;
    if (day > 0) {
      final color = Color.lerp(const Color(0xFFFFF4E2), const Color(0xFFFFB37A), low)!;
      canvas.drawCircle(
        c,
        r * 1.9,
        Paint()
          ..shader = ui.Gradient.radial(
            c,
            r * 1.9,
            [color.withValues(alpha: .34 * day), color.withValues(alpha: 0)],
            const [.5, 1],
          ),
      );
    }
    if (light.lamp > 0) {
      final at = lampAt(plan) + const Offset(0, 22);
      final reach = size.width * .62;
      canvas.drawCircle(
        at,
        reach,
        Paint()
          ..shader = ui.Gradient.radial(at, reach, [
            const Color(0xFFFFB55A).withValues(alpha: .42 * light.lamp),
            const Color(0x00FFB55A),
          ]),
      );
    }
  }

  /// The end of an old beam on the left. The pigeon sits here.
  void _beam(Canvas canvas) {
    final at = perch(plan);
    canvas
      ..drawRect(Rect.fromLTRB(0, at.dy, at.dx + 24, at.dy + 11), Paint()..color = light.wood)
      ..drawRect(
        Rect.fromLTRB(0, at.dy + 8, at.dx + 24, at.dy + 11),
        Paint()..color = light.woodDark,
      )
      ..drawRect(
        Rect.fromLTRB(at.dx + 19, at.dy, at.dx + 24, at.dy + 11),
        Paint()..color = light.woodDark,
      );
  }

  void _lamp(Canvas canvas, Size size) {
    final at = lampAt(plan);
    final iron = Paint()
      ..color = light.iron
      ..strokeWidth = 2.6
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(
      Path()
        ..moveTo(size.width, at.dy + 6)
        ..quadraticBezierTo(at.dx + 4, at.dy - 8, at.dx, at.dy + 8),
      iron,
    );
    final shade = Path()
      ..moveTo(at.dx - 6, at.dy + 8)
      ..lineTo(at.dx + 6, at.dy + 8)
      ..quadraticBezierTo(at.dx + 14, at.dy + 12, at.dx + 17, at.dy + 21)
      ..lineTo(at.dx - 17, at.dy + 21)
      ..quadraticBezierTo(at.dx - 14, at.dy + 12, at.dx - 6, at.dy + 8)
      ..close();
    final on = light.lamp > .3;
    canvas
      ..drawArc(
        Rect.fromCircle(center: at + const Offset(0, 20), radius: 7),
        0,
        math.pi,
        true,
        Paint()..color = on ? const Color(0xFFFFEDB8) : light.on(const Color(0xFFD9C3AE)),
      )
      ..drawPath(shade, Paint()..color = light.on(const Color(0xFF1F7A6B)))
      ..drawLine(
        at + const Offset(-10, 13),
        at + const Offset(-13, 18),
        Paint()
          ..color = light.cream.withValues(alpha: .6)
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round,
      );
  }

  @override
  bool shouldRepaint(RoomPainter old) => old.plan != plan || old.light != light || old.bare != bare;
}

/// Where the pigeon's feet are while it sits on the beam.
Offset perch(TrainPlan plan) =>
    Offset(math.max(24, plan.dial.dx - plan.dialRadius * 1.22 - 8), plan.top + 34);

/// Where the hook is that the lamp hangs from.
Offset lampAt(TrainPlan plan) => Offset(
  math.min(plan.size.width - 22, plan.dial.dx + plan.dialRadius * 1.2 + 14),
  plan.top - 18,
);

/// Paints what moves in the air: dust in the light, and the pigeon. [stir] from
/// 0 to 1 is how much the works frighten the pigeon. It flutters up from its
/// beam when they run fast.
void paintAir(Canvas canvas, TrainPlan plan, RoomLight light, double time, double stir) {
  final p = Paint();
  final c = plan.dial, r = plan.dialRadius;
  for (var i = 0; i < 22; i++) {
    final x = (i * .618) % 1, speed = 3 + i % 5 * 1.3;
    final y = (i * .377 + time * speed / 260) % 1;
    final at = Offset(
      c.dx + (x - .5) * r * 3 + math.sin(time * .5 + i) * 7,
      plan.top + plan.field * (1 - y),
    );
    final seen = math.sin(y * math.pi) * (.35 + .65 * (.5 + .5 * math.sin(time * 1.3 + i * 2)));
    canvas.drawCircle(at, 1 + i % 3 * .45, p..color = light.cream.withValues(alpha: .7 * seen));
  }
  final hop = Curves.easeOut.transform(stir);
  _pigeon(canvas, perch(plan) + Offset(8 * hop, -26 * hop), light, time, hop);
}

void _pigeon(Canvas canvas, Offset feet, RoomLight light, double time, double fly) {
  final body = light.on(const Color(0xFF8C97AE)),
      wing = light.on(const Color(0xFF6C7893)),
      neck = light.on(const Color(0xFF2F8F86));
  final p = Paint();
  // It nods in small jerks, and looks round now and then.
  final beat = time % 5;
  final nod = fly > .05
      ? 0.0
      : (beat < 1.2
            ? (beat * 5).floor().isEven
                  ? 1.4
                  : 0.0
            : 0.0);
  final look = beat > 3.2 && beat < 4.4 && fly < .05 ? -1.0 : 1.0;
  canvas
    ..save()
    ..translate(feet.dx, feet.dy);
  final leg = Paint()
    ..color = light.on(const Color(0xFFE0685A))
    ..strokeWidth = 1.6
    ..strokeCap = StrokeCap.round;
  if (fly < .2) {
    canvas
      ..drawLine(const Offset(-2, 0), const Offset(-1, -6), leg)
      ..drawLine(const Offset(3, 0), const Offset(3, -6), leg);
  }
  canvas
    ..drawPath(
      Path()..addPolygon(const [
        Offset(-7, -11),
        Offset(-20, -5),
        Offset(-18, -2.6),
        Offset(-5, -6),
      ], true),
      p..color = wing,
    )
    ..drawOval(const Rect.fromLTRB(-11, -17, 9, -4), p..color = body);
  if (fly > .05) {
    final up = math.sin(time * 34);
    canvas.drawPath(
      Path()..addPolygon([
        const Offset(-7, -13),
        const Offset(5, -13),
        Offset(-9, -13 - 20 * up),
      ], true),
      p..color = wing,
    );
  } else {
    canvas.drawPath(
      Path()
        ..moveTo(-12, -8)
        ..quadraticBezierTo(-6, -17, 4, -14)
        ..quadraticBezierTo(2, -6, -12, -8)
        ..close(),
      p..color = wing,
    );
  }
  canvas
    ..translate(5 + nod, -17)
    ..drawOval(const Rect.fromLTRB(-4.5, -4, 4, 8), p..color = neck)
    ..scale(look, 1)
    ..drawPath(
      Path()..addPolygon(const [Offset(3, -5.4), Offset(9.4, -3), Offset(3, -1.6)], true),
      p..color = light.on(const Color(0xFFE9B949)),
    )
    ..drawCircle(const Offset(.4, -4), 4.6, p..color = body)
    ..drawCircle(const Offset(1.6, -4.8), 1.1, p..color = light.on(const Color(0xFFE4602A)))
    ..restore();
}
