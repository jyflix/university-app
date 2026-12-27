import 'dart:math' as math;
import 'dart:ui' as ui;

import '../../../../core/core.dart';
import 'gate_layout.dart';

/// The traffic on Lake Road, in front of the gate: now and then an autorickshaw,
/// with its lamp on after dark.
class TrafficPainter extends CustomPainter {
  TrafficPainter(this.gate, this.tone, this.time) : super(repaint: time);
  final GateLayout gate;
  final SkyTone tone;
  final ValueNotifier<double> time;

  static const _every = 19.0, _first = 6.0;

  @override
  void paint(Canvas canvas, Size size) {
    final since = time.value - Ambient.restingTime - _first;
    if (since < 0) return;
    final t = since % _every, right = (since ~/ _every).isEven;
    final h = gate.person * .72;
    final x = -h * 2.4 + t * 96;
    if (x > size.width + h * 2.4) return;
    canvas
      ..save()
      ..translate(right ? x : size.width - x, size.height - 28);
    if (!right) canvas.scale(-1, 1);
    _auto(canvas, h, t);
    canvas.restore();
  }

  /// The autorickshaw, facing right and [h] tall. Its wheels stand on y = 0.
  void _auto(Canvas c, double h, double t) {
    final p = Paint();
    final green = tone.on(const Color(0xFF1F7F55)),
        yellow = tone.on(const Color(0xFFF5BE2C)),
        dark = tone.on(const Color(0xFF2A2438));
    c
      ..drawOval(
        Rect.fromCenter(center: const Offset(0, 1), width: h * 1.35, height: h * .1),
        p..color = const Color(0xFF120C20).withValues(alpha: .28),
      )
      ..translate(0, math.sin(t * 17) * .7);
    final hood = Path()
      ..moveTo(-h * .62, -h * .52)
      ..lineTo(-h * .58, -h * .84)
      ..quadraticBezierTo(-h * .54, -h * 1.0, -h * .34, -h * 1.0)
      ..lineTo(h * .16, -h * .98)
      ..quadraticBezierTo(h * .3, -h * .96, h * .36, -h * .84)
      ..lineTo(h * .5, -h * .5)
      ..close();
    c
      ..drawPath(hood, p..color = yellow)
      ..drawPath(
        Path()
          ..moveTo(-h * .3, -h * .5)
          ..lineTo(-h * .3, -h * .84)
          ..lineTo(h * .02, -h * .84)
          ..lineTo(h * .02, -h * .5)
          ..close(),
        p..color = dark,
      )
      ..drawPath(
        Path()..addPolygon([
          Offset(h * .1, -h * .5),
          Offset(h * .1, -h * .84),
          Offset(h * .27, -h * .84),
          Offset(h * .42, -h * .5),
        ], true),
        p..color = tone.on(const Color(0xFFBFE3F2)),
      )
      // The driver.
      ..drawCircle(Offset(h * .12, -h * .66), h * .085, p..color = tone.on(const Color(0xFF8D5A3B)))
      ..drawRRect(
        RRect.fromLTRBR(-h * .02, -h * .58, h * .24, -h * .36, Radius.circular(h * .07)),
        p..color = tone.on(const Color(0xFFC9A577)),
      )
      ..drawPath(
        Path()
          ..moveTo(-h * .64, -h * .54)
          ..lineTo(h * .5, -h * .54)
          ..quadraticBezierTo(h * .72, -h * .42, h * .72, -h * .18)
          ..lineTo(-h * .6, -h * .14)
          ..close(),
        p..color = green,
      )
      ..drawRect(Rect.fromLTRB(-h * .63, -h * .54, h * .5, -h * .47), p..color = yellow);
    if (tone.night > .25) {
      final lamp = Offset(h * .68, -h * .34);
      c
        ..drawPath(
          Path()
            ..moveTo(lamp.dx, lamp.dy - 3)
            ..lineTo(lamp.dx + h * 2, lamp.dy - h * .12)
            ..lineTo(lamp.dx + h * 2, lamp.dy + h * .42)
            ..lineTo(lamp.dx, lamp.dy + 3)
            ..close(),
          Paint()
            ..shader = ui.Gradient.linear(lamp, lamp + Offset(h * 2, 0), [
              const Color(0xA0FFF0B8),
              const Color(0x00FFF0B8),
            ]),
        )
        ..drawCircle(lamp, h * .06, p..color = const Color(0xFFFFF6D6));
    }
    for (final x in [-h * .38, h * .56]) {
      final o = Offset(x, -h * .12);
      c
        ..drawCircle(o, h * .13, p..color = dark)
        ..drawCircle(o, h * .06, p..color = tone.on(const Color(0xFFD9D3E2)));
      for (var i = 0; i < 3; i++) {
        c.drawCircle(o + Offset.fromDirection(t * 9 + i * 2.1, h * .04), h * .014, p..color = dark);
      }
    }
  }

  @override
  bool shouldRepaint(TrafficPainter old) => old.gate != gate || old.tone != tone;
}
