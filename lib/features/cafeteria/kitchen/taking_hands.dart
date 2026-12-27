import '../../../core/core.dart';
import 'kitchen_light.dart';

/// Two hands around a plate at [c] with the radius [r]. They come [up] from
/// below, 0 to 1. Call it twice: before the plate is painted for the part of the
/// hands under it, and after it with [over] for the thumbs on its rim.
void paintTakingHands(
  Canvas canvas,
  Offset c,
  double r,
  Face of,
  KitchenLight light, {
  required double up,
  required bool over,
}) {
  if (up <= 0) return;
  final low = Offset(0, (1 - up) * r * 3.4),
      skin = light.on(skinOf(of)),
      sleeve = light.on(wearOf(of));
  final p = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;
  for (final side in const [-1.0, 1.0]) {
    Offset at(double x, double y) => c + low + Offset(side * r * x, r * y);
    if (over) {
      canvas.drawLine(
        at(1.02, .36),
        at(.7, .02),
        p
          ..strokeWidth = r * .27
          ..color = Color.lerp(skin, Colors.white, .1)!,
      );
      continue;
    }
    final wrist = at(1.14, .62), elbow = at(2.05, 3.6);
    canvas
      ..drawLine(
        elbow,
        wrist,
        p
          ..strokeWidth = r * .5
          ..color = skin,
      )
      ..drawLine(
        elbow,
        Offset.lerp(elbow, wrist, .7)!,
        p
          ..strokeWidth = r * .84
          ..color = sleeve,
      )
      ..drawLine(
        wrist,
        at(.92, .2),
        p
          ..strokeWidth = r * .62
          ..color = skin,
      );
  }
}
