import 'dart:math' as math;

import '../../../core/core.dart';

/// The hall cat. It takes the second bench whenever there is no class.
/// [at] is the desk top under it, [w] its length. [here] fades it in.
void paintHallCat(
  Canvas canvas,
  Offset at,
  double w,
  double time,
  double here, {
  required bool dark,
}) {
  if (here <= 0) return;
  Color c(int argb) =>
      Color.lerp(Color(argb), const Color(0xFF2B1730), dark ? .4 : .12)!.withValues(alpha: here);
  final p = Paint()..color = c(0xFFE8A35C);
  final breath = math.sin(time * 1.3) * .012;
  canvas
    ..save()
    ..translate(at.dx, at.dy)
    ..scale(w);
  // The tail hangs over the edge and twitches in its sleep.
  final flick = math.sin(time * 1.9) * (math.sin(time * .31) > .5 ? .09 : .015);
  final tail = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = .085
    ..strokeCap = StrokeCap.round
    ..color = c(0xFFC97F3E);
  canvas
    ..drawPath(
      Path()
        ..moveTo(.4, -.06)
        ..quadraticBezierTo(.56, -.02, .52, .16)
        ..quadraticBezierTo(.5 + flick, .3, .6 + flick, .36),
      tail,
    )
    // A loaf with the head on its paws.
    ..drawPath(
      Path()
        ..moveTo(-.34, 0)
        ..cubicTo(-.36, -.3 - breath, -.05, -.42 - breath, .16, -.38 - breath)
        ..cubicTo(.4, -.35 - breath, .5, -.16, .46, 0)
        ..close(),
      p,
    );
  final stripe = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = .04
    ..strokeCap = StrokeCap.round
    ..color = c(0xFFC97F3E);
  for (final x in const [.05, .17, .29]) {
    canvas.drawLine(Offset(x, -.37 - breath), Offset(x + .035, -.24), stripe);
  }
  canvas
    ..drawPath(
      Path()
        ..moveTo(-.44, -.24)
        ..lineTo(-.43, -.4)
        ..lineTo(-.3, -.32)
        ..close(),
      p,
    )
    ..drawPath(
      Path()
        ..moveTo(-.24, -.33)
        ..lineTo(-.12, -.4)
        ..lineTo(-.12, -.23)
        ..close(),
      p,
    )
    ..drawOval(Rect.fromCenter(center: const Offset(-.28, -.17), width: .38, height: .32), p)
    ..drawOval(
      Rect.fromCenter(center: const Offset(-.3, -.1), width: .2, height: .14),
      Paint()..color = c(0xFFFFF4E2),
    );
  final eye = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = .022
    ..strokeCap = StrokeCap.round
    ..color = c(0xFF3A1D14);
  canvas
    ..drawArc(
      Rect.fromCenter(center: const Offset(-.37, -.19), width: .075, height: .05),
      .2,
      math.pi - .4,
      false,
      eye,
    )
    ..drawArc(
      Rect.fromCenter(center: const Offset(-.2, -.19), width: .075, height: .05),
      .2,
      math.pi - .4,
      false,
      eye,
    )
    ..drawOval(
      Rect.fromCenter(center: const Offset(-.29, -.135), width: .045, height: .032),
      Paint()..color = c(0xFFB3483F),
    )
    ..drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-.42, -.055, .16, .07),
        const Radius.circular(.035),
      ),
      Paint()..color = c(0xFFFFF4E2),
    )
    ..restore();
}
