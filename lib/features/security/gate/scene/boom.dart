import 'dart:math' as math;
import 'dart:ui' as ui;

import '../../../../core/core.dart';
import 'gate_layout.dart';

/// The red and white bar on its post, and the red lamp on the pillar. [lift] is
/// 0 when the bar lies in its fork and 1 when it stands.
class BoomPainter extends CustomPainter {
  BoomPainter(this.gate, this.tone, this.lift, this.alarm, this.time)
    : super(repaint: Listenable.merge([lift, alarm, time]));
  final GateLayout gate;
  final SkyTone tone;
  final Animation<double> lift;

  /// How far the red lamp is on, 0 to 1.
  final Animation<double> alarm;
  final ValueNotifier<double> time;

  /// The angle of the open bar in radians, a little short of a quarter turn.
  static const _up = 1.42;

  @override
  void paint(Canvas canvas, Size size) {
    final o = gate.pivot, floor = gate.floor;
    final long = gate.boom, thick = gate.person * .042;
    final p = Paint();
    final steel = tone.on(const Color(0xFF4A4358)), pale = tone.on(const Color(0xFF6E6580));
    // The fork the bar rests in.
    final fork = o.dx - long + 5;
    canvas
      ..drawRect(Rect.fromLTRB(fork - 2.5, o.dy + thick, fork + 2.5, floor + 9), p..color = steel)
      ..drawRect(
        Rect.fromLTRB(fork - 7, o.dy + thick - 1, fork + 7, o.dy + thick + 3),
        p..color = steel,
      )
      ..drawRRect(
        RRect.fromLTRBR(o.dx - 9, o.dy - 4, o.dx + 11, floor + 10, const Radius.circular(3)),
        p..color = steel,
      )
      ..drawRRect(
        RRect.fromLTRBR(o.dx - 6, o.dy + 9, o.dx - 2, floor + 4, const Radius.circular(2)),
        p..color = pale,
      );

    // The spring of a falling bar swings below 0. Without the minus sign that
    // looks like the bar knocking once or twice in its fork.
    canvas
      ..save()
      ..translate(o.dx, o.dy)
      ..rotate(lift.value.abs() * _up);
    const n = 8;
    final red = tone.on(const Color(0xFFDB3515)), white = tone.on(const Color(0xFFFFF9EF));
    final body = RRect.fromLTRBR(-long, -thick, 4, thick, const Radius.circular(2.5));
    canvas
      ..save()
      ..clipRRect(body)
      ..drawRRect(body, p..color = white);
    for (var i = 0; i < n; i += 2) {
      final x = -long * i / n, step = long / n;
      canvas.drawPath(
        Path()..addPolygon([
          Offset(x + 3, -thick),
          Offset(x - step + 3, -thick),
          Offset(x - step - 3, thick),
          Offset(x - 3, thick),
        ], true),
        p..color = red,
      );
    }
    canvas
      ..drawRect(
        Rect.fromLTRB(-long, thick * .45, 4, thick),
        p..color = const Color(0xFF1C1030).withValues(alpha: .16),
      )
      ..restore()
      ..drawCircle(
        Offset(-long + 5, 0),
        thick * .6,
        p..color = alarm.value > 0 ? Color.lerp(red, const Color(0xFFFF8A70), alarm.value)! : red,
      )
      // The counterweight on the short end.
      ..drawRRect(
        RRect.fromLTRBR(6, -thick * 1.9, 27, thick * 1.9, const Radius.circular(3)),
        p..color = steel,
      )
      ..drawCircle(Offset.zero, thick * 1.35, p..color = steel)
      ..drawCircle(Offset.zero, thick * .55, p..color = pale)
      ..restore();
    _beacon(canvas);
  }

  void _beacon(Canvas canvas) {
    final at = gate.beacon, a = alarm.value;
    final p = Paint();
    canvas
      ..drawRRect(
        RRect.fromLTRBR(at.dx - 9, at.dy + 2.5, at.dx + 9, at.dy + 7, const Radius.circular(2)),
        p..color = tone.on(const Color(0xFF3A3050)),
      )
      ..drawPath(
        Path()
          ..moveTo(at.dx - 7, at.dy + 3)
          ..lineTo(at.dx - 7, at.dy - 3)
          ..arcToPoint(Offset(at.dx + 7, at.dy - 3), radius: const Radius.circular(7))
          ..lineTo(at.dx + 7, at.dy + 3)
          ..close(),
        p..color = Color.lerp(tone.on(const Color(0xFF8E2A1C)), const Color(0xFFFF4A30), a)!,
      );
    if (a <= 0) return;
    // A mirror goes round inside: the beam is wide from the side and narrow
    // from the front.
    final turn = time.value * 4.2;
    const far = 92.0;
    canvas.drawCircle(
      at,
      34,
      Paint()
        ..shader = ui.Gradient.radial(at, 34, [
          const Color(0xFFFF5A3C).withValues(alpha: .6 * a),
          const Color(0x00FF5A3C),
        ]),
    );
    for (final side in const [0.0, math.pi]) {
      final reach = math.cos(turn + side) * far, open = 9 + (math.sin(turn + side).abs()) * 14;
      canvas.drawPath(
        Path()
          ..moveTo(at.dx, at.dy - 2)
          ..lineTo(at.dx + reach, at.dy - open)
          ..lineTo(at.dx + reach, at.dy + open)
          ..close(),
        Paint()
          ..shader = ui.Gradient.linear(at, at + Offset(reach.abs() < 1 ? 1 : reach, 0), [
            const Color(0xFFFF5A3C).withValues(alpha: .55 * a),
            const Color(0x00FF5A3C),
          ]),
      );
    }
  }

  @override
  bool shouldRepaint(BoomPainter old) => old.gate != gate || old.tone != tone;
}
