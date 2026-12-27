import 'dart:math' as math;

import '../../../core/core.dart';
import 'pot_sim.dart';

/// Turns a daytime colour into how it looks in the room now.
typedef Light = Color Function(Color);

final _words = <(int, double), TextPainter>{};

TextPainter _worth(int worth, double size) => _words[(worth, size)] ??= TextPainter(
  text: TextSpan(
    text: isNote(worth) ? '₹$worth' : '$worth',
    style: T.figure.weight(780).size(size).tint(const Color(0xFF2B2233)),
  ),
  textDirection: TextDirection.ltr,
)..layout();

/// A two-metal coin of radius [r] around the origin.
void paintCoin(Canvas canvas, int worth, double r, Light light) {
  const brass = Color(0xFFF0B83E),
      brassDark = Color(0xFFC08415),
      steel = Color(0xFFDDE2E8),
      steelDark = Color(0xFFA2ABB8);
  final (ring, rim, core) = worth == 10 ? (brass, brassDark, steel) : (steel, steelDark, brass);
  final p = Paint();
  Path twelve(double r) {
    final path = Path();
    for (var i = 0; i < 12; i++) {
      final a = (i + .5) * math.pi / 6;
      i == 0
          ? path.moveTo(math.cos(a) * r, math.sin(a) * r)
          : path.lineTo(math.cos(a) * r, math.sin(a) * r);
    }
    return path..close();
  }

  if (worth == 10) {
    canvas
      ..drawCircle(Offset.zero, r, p..color = light(rim))
      ..drawCircle(Offset(-r * .04, -r * .06), r * .92, p..color = light(ring));
  } else {
    canvas
      ..drawPath(twelve(r), p..color = light(rim))
      ..drawPath(twelve(r * .92).shift(Offset(-r * .03, -r * .05)), p..color = light(ring));
  }
  canvas
    ..drawCircle(Offset.zero, r * .64, p..color = light(core))
    ..drawArc(
      Rect.fromCircle(center: Offset.zero, radius: r * .79),
      -2.7,
      .9,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = r * .09
        ..color = light(Colors.white).withValues(alpha: .75),
    );
  final text = _worth(worth, (r * .8).roundToDouble());
  text.paint(canvas, Offset(-text.width / 2, -text.height / 2));
}

/// A note around the origin, [wide] across, curled by [bend] pixels.
void paintNote(Canvas canvas, int worth, double wide, Light light, {double bend = 0}) {
  final (paper, print) = switch (worth) {
    100 => (const Color(0xFFCDBDEB), const Color(0xFF7D5FC0)),
    200 => (const Color(0xFFFFCB73), const Color(0xFFD9701E)),
    _ => (const Color(0xFFC3D8BF), const Color(0xFF4F8462)),
  };
  final w = wide / 2, h = wide * .225;
  // The two long edges follow the same curve, so the paper keeps its height.
  Path sheet(double x, double y) => Path()
    ..moveTo(-x, -y)
    ..quadraticBezierTo(0, -y + bend * 2, x, -y)
    ..lineTo(x, y)
    ..quadraticBezierTo(0, y + bend * 2, -x, y)
    ..close();
  final p = Paint();
  final line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.2
    ..color = light(print).withValues(alpha: .8);
  canvas
    ..drawPath(sheet(w, h), p..color = light(paper))
    ..drawPath(sheet(w - 4, h - 4), line)
    ..save()
    ..clipPath(sheet(w - 4, h - 4))
    ..drawCircle(
      Offset(w * .5, bend * .7),
      h * 1.05,
      p..color = light(print).withValues(alpha: .26),
    )
    ..translate(w * .5, bend * .7);
  paintBlossom(canvas, h * .62, Flowers.gulmohar);
  canvas.restore();
  final text = _worth(worth, (wide * .165).roundToDouble());
  text.paint(canvas, Offset(-w + 10, bend * .45 - text.height / 2));
}

/// Paints the coin or note of this [worth] around the origin.
void paintPiece(Canvas canvas, int worth, PotPlan plan, Light light, {double bend = 0}) =>
    isNote(worth)
    ? paintNote(canvas, worth, plan.noteWide, light, bend: bend)
    : paintCoin(canvas, worth, plan.coin, light);
