import 'dart:math' as math;
import 'dart:ui' as ui;

import '../../../core/core.dart';

/// Paints the rubber stamp of the house: a turned wooden handle on a round
/// brass base. The middle of the rubber is at the origin.
///
/// [lift] is its height above the paper in pixels, [turn] the angle of the
/// print in radians, and [squash] how hard it is pressed down, from 0 to 1.
void paintStamp(
  Canvas canvas, {
  double lift = 0,
  double turn = 0,
  double squash = 0,
  bool inked = true,
}) {
  final p = Paint();
  // Its shadow stays on the paper and softens as the stamp goes up.
  final far = (lift / 46).clamp(0.0, 1.4);
  final shade = Offset(10 + lift * .42, 6 + lift * .3), wide = 54 + far * 7;
  canvas
    ..save()
    ..translate(shade.dx, shade.dy)
    ..scale(wide, wide * .62)
    ..drawCircle(
      Offset.zero,
      1,
      Paint()
        ..shader = ui.Gradient.radial(
          Offset.zero,
          1,
          [
            Color.fromRGBO(20, 12, 34, .46 - .14 * far),
            Color.fromRGBO(20, 12, 34, .4 - .16 * far),
            const Color(0x0014091F),
          ],
          [0, .62 - .2 * math.min(1, far), 1],
        ),
    )
    ..restore()
    ..save()
    ..translate(0, -lift)
    ..rotate(turn * .5)
    ..scale(1 + squash * .03, 1 - squash * .05);
  const violet = Color(0xFF4A2DB0);
  Path drum(double w, double h, double y) => Path()
    ..addOval(Rect.fromCenter(center: Offset(0, y), width: w, height: w * .5))
    ..addRect(Rect.fromLTRB(-w / 2, y - h, w / 2, y))
    ..addOval(Rect.fromCenter(center: Offset(0, y - h), width: w, height: w * .5));
  void side(double w, double h, double y, Color light, Color dark) {
    canvas
      ..save()
      ..clipPath(drum(w, h, y))
      ..drawRect(Rect.fromLTRB(-w, y - h - w, w, y + w), p..color = light)
      ..drawRect(Rect.fromLTRB(w * .16, y - h - w, w, y + w), p..color = dark)
      ..drawRect(
        Rect.fromLTRB(-w * .36, y - h - w, -w * .25, y + w),
        p..color = const Color(0xFFFFF4E2).withValues(alpha: .42),
      )
      ..restore();
  }

  // Rubber, brass, and the wooden foot.
  side(
    96,
    7,
    0,
    inked ? violet : const Color(0xFF6B4A55),
    inked ? const Color(0xFF351E86) : const Color(0xFF4E343F),
  );
  side(102, 11, -7, const Color(0xFFE9B949), const Color(0xFFC08A2A));
  canvas
    ..drawOval(
      Rect.fromCenter(center: const Offset(0, -18), width: 102, height: 51),
      p..color = const Color(0xFFF7D983),
    )
    ..drawOval(
      Rect.fromCenter(center: const Offset(0, -19), width: 78, height: 37),
      p..color = const Color(0xFFD9A441),
    );
  const wood = Color(0xFFB3532F), woodDark = Color(0xFF85371F), woodLight = Color(0xFFD9825A);
  final handle = Path()
    ..moveTo(-25, -21)
    ..cubicTo(-25, -34, -10, -36, -9, -50)
    ..cubicTo(-8, -62, -19, -66, -21, -82)
    ..cubicTo(-23, -101, -12, -112, 0, -112)
    ..cubicTo(12, -112, 23, -101, 21, -82)
    ..cubicTo(19, -66, 8, -62, 9, -50)
    ..cubicTo(10, -36, 25, -34, 25, -21)
    ..arcToPoint(const Offset(-25, -21), radius: const Radius.elliptical(25, 11));
  canvas
    ..save()
    ..clipPath(handle)
    ..drawRect(const Rect.fromLTRB(-40, -120, 40, 0), p..color = wood)
    ..drawPath(
      Path()
        ..moveTo(5, -120)
        ..cubicTo(14, -90, -1, -66, 2, -48)
        ..cubicTo(4, -34, 8, -26, 6, 0)
        ..lineTo(40, 0)
        ..lineTo(40, -120)
        ..close(),
      p..color = woodDark,
    )
    ..drawOval(
      Rect.fromCenter(center: const Offset(-9, -91), width: 9, height: 24),
      p..color = woodLight,
    )
    ..drawRect(const Rect.fromLTRB(-40, -53, 40, -48), p..color = const Color(0xFFF2B21E))
    ..drawRect(const Rect.fromLTRB(2, -53, 40, -48), p..color = const Color(0xFFC08A2A))
    ..restore()
    ..restore();
}

/// Paints the ink pad in its open tin. The stamp stands on the felt.
void paintInkPad(Canvas canvas, Rect r) {
  final p = Paint();
  RRect box(Rect r, double c) => RRect.fromRectAndRadius(r, Radius.circular(c));
  canvas
    ..drawRRect(box(r.shift(const Offset(4, 7)), 13), p..color = const Color(0x4014091F))
    ..drawRRect(box(r.translate(0, 5), 13), p..color = const Color(0xFF7D8896))
    ..drawRRect(box(r, 13), p..color = const Color(0xFFDDE3EA))
    ..drawRRect(box(r.deflate(4), 10), p..color = const Color(0xFFA9B4C0))
    ..drawRRect(box(r.deflate(7), 8), p..color = const Color(0xFF3C2494))
    ..drawRRect(
      box(Rect.fromLTRB(r.left + 7, r.top + 7, r.right - 7, r.top + r.height * .42), 8),
      p..color = const Color(0xFF4A2DB0),
    );
  final d = Dice(4);
  p.color = const Color(0xFF6B4FD0).withValues(alpha: .5);
  for (var i = 0; i < 26; i++) {
    canvas.drawCircle(
      Offset(r.left + 14 + d.unit() * (r.width - 28), r.top + 13 + d.unit() * (r.height - 26)),
      .9 + d.unit(),
      p,
    );
  }
}
