import 'dart:math' as math;

import '../../../../core/core.dart';

/// The big campus bell, swinging, with its sound running out of it.
class AlarmBell extends StatelessWidget {
  const AlarmBell({super.key, required this.size, required this.ink, required this.shade, this.ringing = true});
  final double size;
  final Color ink;

  /// The side of the bell away from the light, and the clapper.
  final Color shade;
  final bool ringing;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: RepaintBoundary(child: CustomPaint(size: Size.square(size), painter: _BellPainter(ink, shade, ringing && !context.calm ? Ambient.of(context) : null))),
      );
}

class _BellPainter extends CustomPainter {
  _BellPainter(this.ink, this.shade, this.time) : super(repaint: time);
  final Color ink;
  final Color shade;
  final ValueNotifier<double>? time;

  @override
  void paint(Canvas canvas, Size size) {
    final t = time?.value ?? 0;
    final u = size.width / 100;
    final swing = time == null ? 0.0 : math.sin(t * 6.4);
    canvas
      ..save()
      ..scale(u);
    if (time != null) {
      for (var i = 0; i < 3; i++) {
        final f = (t * .9 + i / 3) % 1;
        final wave = Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 4.5 * (1 - f) + 1
          ..color = ink.withValues(alpha: .75 * (1 - f));
        final r = Rect.fromCircle(center: const Offset(50, 52), radius: 40 + 34 * f);
        canvas
          ..drawArc(r, -.5, 1, false, wave)
          ..drawArc(r, math.pi - .5, 1, false, wave);
      }
    }
    // The clapper lags behind the bell.
    final lag = time == null ? 0.0 : math.sin(t * 6.4 - 1.1);
    canvas
      ..translate(50, 12)
      ..rotate(swing * .3);
    final bell = Path()
      ..moveTo(-8, 4)
      ..cubicTo(-22, 8, -24, 26, -25, 42)
      ..cubicTo(-25.5, 52, -30, 57, -34, 62)
      ..quadraticBezierTo(-35, 67, -30, 67)
      ..lineTo(30, 67)
      ..quadraticBezierTo(35, 67, 34, 62)
      ..cubicTo(30, 57, 25.5, 52, 25, 42)
      ..cubicTo(24, 26, 22, 8, 8, 4)
      ..close();
    canvas
      ..drawCircle(
          Offset.zero,
          6,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 4.5
            ..color = ink)
      ..drawCircle(Offset(-lag * 13, 70), 8.5, Paint()..color = shade)
      ..drawPath(bell, Paint()..color = ink)
      ..save()
      ..clipPath(bell)
      ..drawRect(const Rect.fromLTWH(9, 0, 40, 80), Paint()..color = shade.withValues(alpha: .22))
      ..drawRect(const Rect.fromLTWH(-40, 50, 80, 4), Paint()..color = shade.withValues(alpha: .55))
      ..restore()
      ..restore();
  }

  @override
  bool shouldRepaint(_BellPainter old) => old.ink != ink || old.shade != shade || old.time != time;
}
