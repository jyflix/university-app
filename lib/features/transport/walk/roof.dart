import 'dart:ui' as ui;

import '../../../core/core.dart';
import 'box_bus.dart';
import 'checks.dart';

/// What stands out from the box of the bus: the luggage in its rack on the
/// roof, and the ladder at the back. Unlike the flat sides of the bus these are
/// drawn from points in space, so they look right from every side.
class RoofPainter {
  const RoofPainter(this.view, this.tone);
  final BusView view;
  final SkyTone tone;

  static const _roof = -60.0;

  /// The luggage: where each piece lies on the roof, seen from above, its height
  /// and its colour. In the units of the bus, from its middle.
  static const _load = [
    (Rect.fromLTRB(-68, -20, -34, 16), 15.0, Color(0xFF2B7A63)),
    (Rect.fromLTRB(-28, -10, -6, 24), 11.0, Color(0xFFC2542D)),
    (Rect.fromLTRB(2, -24, 24, 6), 13.0, Color(0xFF7A5FB8)),
  ];
  static const _rack = Rect.fromLTRB(-78, -31, 34, 31);

  Paint get _rail => Paint()
    ..strokeWidth = 1.7 * view.scale
    ..strokeCap = StrokeCap.round
    ..color = tone.on(const Color(0xFF241C30));

  /// Paints the rack and its load. It comes before the sides of the bus, which
  /// cover its lower edge.
  void paintLoad(Canvas canvas) {
    final sides = [
      (Side.driver, _rack.topLeft, _rack.topRight),
      (Side.door, _rack.bottomLeft, _rack.bottomRight),
      (Side.back, _rack.topLeft, _rack.bottomLeft),
      (Side.front, _rack.topRight, _rack.bottomRight),
    ];
    void rails({required bool near}) {
      for (final (side, a, b) in sides) {
        if (view.facing(side) > 0 == near) _fence(canvas, a, b);
      }
    }

    rails(near: false);
    for (final (box, tall, color) in [
      ..._load,
    ]..sort((a, b) => view.depth(b.$1.center).compareTo(view.depth(a.$1.center)))) {
      _box(canvas, box, tall, color);
    }
    rails(near: true);
  }

  void _fence(Canvas canvas, Offset a, Offset b) {
    final rail = _rail;
    final posts = ((b - a).distance / 28).round();
    canvas.drawLine(view.point(a, _roof - 7), view.point(b, _roof - 7), rail);
    for (var i = 0; i <= posts; i++) {
      final at = Offset.lerp(a, b, i / posts)!;
      canvas.drawLine(view.point(at, _roof), view.point(at, _roof - 7), rail);
    }
  }

  /// One piece of luggage with a strap round it. Its top is above eye level, so
  /// it is not drawn.
  void _box(Canvas canvas, Rect box, double tall, Color color) {
    final fill = Paint();
    for (final (side, a, b) in [
      (Side.driver, box.topRight, box.topLeft),
      (Side.door, box.bottomLeft, box.bottomRight),
      (Side.back, box.topLeft, box.bottomLeft),
      (Side.front, box.bottomRight, box.topRight),
    ]) {
      final top = [view.point(a, _roof - tall), view.point(b, _roof - tall)],
          foot = [view.point(b, _roof), view.point(a, _roof)];
      if (top.last.dx <= top.first.dx) continue;
      final light = tone.on(
        Color.lerp(color, const Color(0xFF16143A), .38 * (1 - view.facing(side)).clamp(0, 1))!,
      );
      canvas.drawPath(Path()..addPolygon([...top, ...foot], true), fill..color = light);
      for (final along in const [.28, .72]) {
        final at = Offset.lerp(a, b, along)!;
        canvas.drawLine(
          view.point(at, _roof - tall),
          view.point(at, _roof),
          _rail..color = Color.lerp(light, Colors.white, .34)!,
        );
      }
    }
  }

  /// Paints the ladder, which stands a little away from the back of the bus.
  void paintLadder(Canvas canvas) {
    final rail = _rail;
    const x = -132.0, left = -36.0, right = -27.0;
    for (final z in const [left, right]) {
      canvas
        ..drawPoints(ui.PointMode.polygon, [
          view.point(Offset(x, z), 17),
          view.point(Offset(x, z), _roof - 3),
          view.point(Offset(x + 4, z), _roof - 5.4),
          view.point(Offset(x + 14, z), _roof - 3),
        ], rail)
        ..drawLine(view.point(Offset(x, z), 11), view.point(Offset(x + 6, z), 11), rail)
        ..drawLine(view.point(Offset(x, z), -48), view.point(Offset(x + 6, z), -48), rail);
    }
    for (var y = _roof + 2; y < 16; y += 11) {
      canvas.drawLine(
        view.point(const Offset(x, left), y),
        view.point(const Offset(x, right), y),
        rail,
      );
    }
  }
}
