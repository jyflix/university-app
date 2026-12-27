import 'dart:math' as math;

import '../../../../core/core.dart';

/// The spider that lives on the shelf while nothing is waiting there. It comes
/// down its thread, has a look, and goes up again.
class Spider extends StatelessWidget {
  const Spider({super.key, this.height = 110});
  final double height;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size(double.infinity, height),
    painter: _SpiderPainter(Ambient.of(context)),
  );
}

class _SpiderPainter extends CustomPainter {
  _SpiderPainter(this.time) : super(repaint: time);
  final ValueNotifier<double> time;

  static const _coat = Color(0xFF3A2A40);

  /// The edge of the cupboard above and to the left.
  static const _corner = Offset(-13, -15);

  @override
  void paint(Canvas canvas, Size size) {
    final t = time.value;
    final silk = Paint()
      ..color = const Color(0xB3F3E7DA)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    _web(canvas, silk);

    final home = Offset(size.width * .64, _corner.dy);
    final at = home + Offset(math.sin(t * .9) * 4, size.height * (.56 + .2 * math.sin(t * .55)));
    canvas.drawLine(home, at, silk);
    final leg = Paint()
      ..color = _coat
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;
    for (final s in const [-1.0, 1.0]) {
      for (var i = 0; i < 4; i++) {
        final kick = math.sin(t * 2.6 + i * 1.7 + s) * 1.6;
        canvas.drawPath(
          Path()
            ..moveTo(at.dx + s * 6, at.dy + 1 + i * 3)
            ..quadraticBezierTo(
              at.dx + s * (19 + i % 2 * 3),
              at.dy - 15 + i * 10 + kick,
              at.dx + s * (24 - (i - 1.5).abs() * 2),
              at.dy + 1 + i * 11 + kick,
            ),
          leg,
        );
      }
    }
    final p = Paint();
    canvas
      ..drawCircle(at, 13, p..color = _coat)
      ..drawOval(
        Rect.fromCenter(center: at + const Offset(-4, -5), width: 7, height: 5),
        p..color = const Color(0xFF6B5470),
      )
      ..drawCircle(at + const Offset(0, 14), 9, p..color = _coat);
    // It looks round, and now and then it blinks.
    final look = Offset(math.sin(t * .8) * 1.5, 1);
    final shut = t % 4.1 < .14;
    for (final s in const [-1.0, 1.0]) {
      final eye = at + Offset(s * 4, 15);
      if (shut) {
        canvas.drawLine(
          eye - const Offset(2.4, 0),
          eye + const Offset(2.4, 0),
          Paint()
            ..color = const Color(0xFFFFF4E2)
            ..strokeWidth = 1.6,
        );
      } else {
        canvas
          ..drawCircle(eye, 3.5, p..color = const Color(0xFFFFF4E2))
          ..drawCircle(eye + look, 1.7, p..color = const Color(0xFF17131F));
      }
    }
  }

  void _web(Canvas canvas, Paint silk) {
    Offset on(int ray, double far) =>
        _corner +
        Offset(math.cos(ray * math.pi / 8), math.sin(ray * math.pi / 8)) *
            (far * (ray.isEven ? 78 : 70));
    for (var i = 0; i < 5; i++) {
      canvas.drawLine(_corner, on(i, 1), silk);
    }
    for (final far in const [.3, .52, .74, .94]) {
      final ring = Path()..moveTo(on(0, far).dx, on(0, far).dy);
      for (var i = 1; i < 5; i++) {
        final sag = Offset.lerp(Offset.lerp(on(i - 1, far), on(i, far), .5), _corner, .16)!;
        ring.quadraticBezierTo(sag.dx, sag.dy, on(i, far).dx, on(i, far).dy);
      }
      canvas.drawPath(ring, silk);
    }
  }

  @override
  bool shouldRepaint(_SpiderPainter old) => old.time != time;
}
