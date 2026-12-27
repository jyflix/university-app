import 'dart:math' as math;

import '../../../core/core.dart';
import '../pulse/clock/room_light.dart';

/// The registrar's desk from above: dark wood, a blotter, and what lies
/// around on it.
class DeskTopPainter extends CustomPainter {
  DeskTopPainter(this.light, this.clear);
  final RoomLight light;

  /// Where the headline ends. The blotter starts below it.
  final double clear;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final p = Paint();
    canvas.drawRect(Offset.zero & size, p..color = light.wallDeep);
    // Long boards, each its own tone.
    final d = Dice(7);
    for (var y = 0.0, i = 0; y < h; y += 58, i++) {
      if (i.isOdd) {
        canvas.drawRect(Rect.fromLTWH(0, y, w, 58), p..color = light.wall.withValues(alpha: .5));
      }
      for (var k = 0; k < 3; k++) {
        final x = d.unit() * w, long = 40 + d.unit() * 90;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x, y + 10 + k * 16, long, 2),
            const Radius.circular(1),
          ),
          p..color = light.wallLight.withValues(alpha: .5),
        );
      }
    }
    // The blotter.
    final mat = RRect.fromRectAndRadius(
      Rect.fromLTRB(-20, clear + 4, w + 20, h + 40),
      const Radius.circular(18),
    );
    canvas
      ..drawRRect(mat.shift(const Offset(0, 4)), p..color = const Color(0x55150A1E))
      ..drawRRect(mat, p..color = light.on(const Color(0xFF24584F)));
    final stitch = Paint()
      ..color = light.on(const Color(0xFF6FA294))
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    for (var x = 4.0; x < w; x += 9) {
      canvas.drawLine(Offset(x, clear + 13), Offset(x + 4.5, clear + 13), stitch);
    }
    _foil(canvas, Offset(w - 26, h - 30));
    _pen(canvas, Offset(14, h - 46));
  }

  /// A sheet of gold foil with the seals of this morning punched out.
  void _foil(Canvas canvas, Offset at) {
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..rotate(-.28);
    final p = Paint();
    final sheet = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(const Rect.fromLTWH(-52, -30, 130, 90));
    for (final hole in const [Offset(-26, -2), Offset(26, 4), Offset(-22, 44)]) {
      sheet.addOval(Rect.fromCircle(center: hole, radius: 20));
    }
    canvas
      ..drawPath(sheet.shift(const Offset(2, 3)), p..color = const Color(0x44150A1E))
      ..drawPath(sheet, p..color = light.on(const Color(0xFFE9B43B)))
      ..drawLine(
        const Offset(-50, -28),
        const Offset(74, -28),
        Paint()
          ..color = light.on(const Color(0xFFFFE9A8))
          ..strokeWidth = 2,
      )
      ..restore();
  }

  void _pen(Canvas canvas, Offset at) {
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..rotate(-math.pi * .36);
    final p = Paint();
    RRect rod(double from, double to, double thick) =>
        RRect.fromRectAndRadius(Rect.fromLTRB(from, -thick, to, thick), Radius.circular(thick));
    canvas
      ..drawRRect(rod(-60, 58, 5).shift(const Offset(3, 4)), p..color = const Color(0x44150A1E))
      ..drawRRect(rod(-60, 30, 5), p..color = light.on(const Color(0xFF243A86)))
      ..drawRRect(rod(-60, -10, 5.6), p..color = light.on(const Color(0xFF3553B4)))
      ..drawRect(
        const Rect.fromLTRB(-13, -5.8, -8, 5.8),
        p..color = light.on(const Color(0xFFE3AC43)),
      )
      ..drawPath(
        Path()..addPolygon(const [Offset(30, -4), Offset(50, 0), Offset(30, 4)], true),
        p..color = light.on(const Color(0xFFE3AC43)),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(DeskTopPainter old) => old.light != light || old.clear != clear;
}
