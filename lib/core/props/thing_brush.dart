import '../core.dart';

/// What everything that can break is drawn with. [fault] breaks one part, and
/// [run] from 0 to 1 is somebody trying it.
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

  /// A slow beat from 0 to 1 for things that come and go.
  double beat(double seconds, [double shift = 0]) => ((t + shift) % seconds) / seconds;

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
