import 'dart:math' as math;

import '../../../core/core.dart';

/// The library's cat. It sleeps on the returns box, and lifts its head when a
/// book drops in underneath it.
class CatPainter extends CustomPainter {
  CatPainter(this.at, this.unit, this.light, this.time, {required this.awakeUntil})
    : super(repaint: time);

  /// The middle of what it lies on, in pixels, and the pixels in one unit.
  final Offset at;
  final double unit;
  final LibraryLight light;
  final ValueNotifier<double> time;

  /// Until when it keeps its eyes open, in seconds on the clock [time].
  final double awakeUntil;

  @override
  void paint(Canvas canvas, Size size) {
    final t = time.value;
    final awake = t < awakeUntil;
    final breath = math.sin(t * 1.3) * .9;
    final coat = Paint()..color = light.on(const Color(0xFFE79343));
    final cream = Paint()..color = light.on(const Color(0xFFFFF0DA));
    final stripe = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..color = light.on(const Color(0xFFB9642A));
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..scale(unit);
    final back = Path()
      ..moveTo(-39, 0)
      ..cubicTo(-46, -29 - breath, -12, -39 - breath, 10, -31 - breath * .7)
      ..cubicTo(34, -27, 40, -9, 34, 0)
      ..close();
    canvas
      ..drawPath(back, coat)
      ..save()
      ..clipPath(back);
    for (final x in const [-27.0, -16.0, -5.0]) {
      canvas.drawLine(Offset(x, -40 - breath), Offset(x - 2.5, -22 - breath * .5), stripe);
    }
    canvas.restore();
    // The tail hangs over the edge of the box. It sways a little, and now and
    // then it flicks.
    final flick = math.sin(t * 3.1) * (math.sin(t * .37) > .55 ? 7.0 : 1.4);
    canvas
      ..drawPath(
        Path()
          ..moveTo(-32, -5)
          ..cubicTo(-46, -2, -40, 14, -34 + flick * .4, 24)
          ..quadraticBezierTo(-31 + flick * .7, 30, -25 + flick, 29),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 8
          ..strokeCap = StrokeCap.round
          ..color = light.on(const Color(0xFFD37F33)),
      )
      ..drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(4, -7, 25, 8), const Radius.circular(4)),
        cream,
      )
      ..translate(23, -14 - (awake ? 7 : 0))
      ..rotate(awake ? .02 : .13);
    for (final s in const [-1.0, 1.0]) {
      canvas.drawPath(
        Path()..addPolygon([Offset(s * 3, -10), Offset(s * 12, -5), Offset(s * 12.5, -18)], true),
        coat,
      );
    }
    canvas
      ..drawOval(const Rect.fromLTWH(-15, -13, 30, 25), coat)
      ..drawOval(const Rect.fromLTWH(-7.5, 0, 15, 10), cream);
    stripe.strokeWidth = 2.4;
    canvas
      ..drawLine(const Offset(0, -12), const Offset(0, -7), stripe)
      ..drawLine(const Offset(-5, -11), const Offset(-4, -7.5), stripe)
      ..drawLine(const Offset(5, -11), const Offset(4, -7.5), stripe)
      ..drawCircle(const Offset(0, 2), 1.7, Paint()..color = const Color(0xFFC24D5A));
    for (final s in const [-1.0, 1.0]) {
      final eye = Offset(s * 6.4, -1.4);
      if (awake) {
        canvas
          ..drawOval(
            Rect.fromCenter(center: eye, width: 6, height: 6.6),
            Paint()..color = const Color(0xFFD9E86B),
          )
          ..drawOval(
            Rect.fromCenter(center: eye, width: 2, height: 5.6),
            Paint()..color = const Color(0xFF2A1A1C),
          );
      } else {
        canvas.drawArc(
          Rect.fromCenter(center: eye, width: 6.4, height: 4.6),
          .35,
          2.4,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5
            ..strokeCap = StrokeCap.round
            ..color = const Color(0xFF3A2420),
        );
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(CatPainter old) =>
      old.at != at || old.unit != unit || old.light != light || old.awakeUntil != awakeUntil;
}
