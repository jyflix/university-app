import '../core.dart';

/// The base of the classes that draw things that can break. [fault] is the part
/// that is broken, null when all is well. [run] goes from 0 to 1 while somebody
/// tries the thing out, and [t] is the time in seconds.
abstract class ThingBrush {
  ThingBrush(this.c, this.light, this.t, this.fault, this.run);
  final Canvas c;
  final IndoorLight light;
  final double t;
  final Fault? fault;
  final double run;

  Paint fill(Color color) => Paint()..color = light.on(color);
  Paint glow(Color color) => Paint()..color = color;
  Paint line(Color color, double width) => Paint()
    ..color = light.on(color)
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  void box(double l, double t, double r, double b, double radius, Color color) =>
      c.drawRRect(RRect.fromLTRBR(l, t, r, b, Radius.circular(radius)), fill(color));

  /// Rises from 0 to 1 every so many [seconds], then starts again. For things that
  /// come and go, such as drops. [shift] moves the start, in seconds.
  double beat(double seconds, [double shift = 0]) => ((t + shift) % seconds) / seconds;

  /// Calls [draw] with the canvas turned about [pivot] by [angle] radians.
  void about(Offset pivot, double angle, void Function() draw) {
    c
      ..save()
      ..translate(pivot.dx, pivot.dy)
      ..rotate(angle)
      ..translate(-pivot.dx, -pivot.dy);
    draw();
    c.restore();
  }
}
