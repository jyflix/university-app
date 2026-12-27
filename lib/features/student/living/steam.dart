import 'dart:math' as math;

import '../../../core/core.dart';

/// Draws three curls of steam that rise from [at]. [t] is the time in seconds,
/// and [s] scales them.
void paintSteam(Canvas canvas, Offset at, double t, double s, Color color) {
  final line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;
  for (var i = 0; i < 3; i++) {
    final life = (t * .42 + i / 3) % 1;
    final x = at.dx + (i - 1) * 7 * s, y = at.dy - life * 20 * s;
    final bend = math.sin(t * 1.7 + i * 2) * 3.4 * s;
    canvas.drawPath(
      Path()
        ..moveTo(x, y)
        ..cubicTo(x + 4 * s + bend, y - 5 * s, x - 4 * s + bend, y - 10 * s, x + bend, y - 16 * s),
      line
        ..strokeWidth = (3.2 - life * 1.4) * s
        ..color = color.withValues(alpha: .62 * math.sin(life * math.pi)),
    );
  }
}
