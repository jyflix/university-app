import 'dart:math' as math;

import '../../../core/core.dart';
import 'room_motion.dart';
import 'room_plan.dart';

/// The wall with the doorway in it, and the two leaves of the sliding door.
class DoorPainter extends CustomPainter {
  DoorPainter(this.plan, this.light, this.tone, this.motion, {required this.taken})
    : super(repaint: motion);
  final RoomPlan plan;
  final IndoorLight light;

  /// The light outside, which falls in through the gap.
  final SkyTone tone;
  final RoomMotion motion;

  /// Whether somebody is with the doctor. The lamp over the door is red then.
  final bool taken;

  static const green = Color(0xFF2F7D5B),
      deep = Color(0xFF1F5C42),
      cream = Color(0xFFFFF4E2),
      brass = Color(0xFFE3B24A);

  @override
  void paint(Canvas canvas, Size size) {
    final o = plan.opening, p = Paint();
    final wall = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRect(o);
    canvas
      ..drawPath(wall, p..color = light.wall(const Color(0xFFCDEBDD)))
      // The lower wall is washable, as in every clinic.
      ..drawRect(
        Rect.fromLTRB(0, o.bottom - o.height * .42, o.left, o.bottom),
        p..color = light.wall(const Color(0xFF9FD3BC)),
      )
      ..drawRect(Rect.fromLTRB(o.right, o.bottom - o.height * .42, size.width, o.bottom), p)
      ..drawRect(
        Rect.fromLTRB(0, o.bottom - o.height * .42 - 3, o.left, o.bottom - o.height * .42),
        p..color = light.wall(cream),
      )
      ..drawRect(
        Rect.fromLTRB(
          o.right,
          o.bottom - o.height * .42 - 3,
          size.width,
          o.bottom - o.height * .42,
        ),
        p,
      );
    _floor(canvas, size, p);
    // The frame.
    final frame = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Rect.fromLTRB(o.left - 8, o.top - 8, o.right + 8, o.bottom))
      ..addRect(o);
    canvas.drawPath(frame, p..color = light.on(cream));
    _leafAt(canvas, o.left - plan.leaf * motion.open, p, left: true);
    _leafAt(canvas, o.center.dx + plan.leaf * motion.open, p, left: false);
    // The rail, over the wheels.
    canvas
      ..drawRRect(
        RRect.fromLTRBR(
          -10,
          plan.rail - 4,
          size.width + 10,
          plan.rail + 2,
          const Radius.circular(3),
        ),
        p..color = light.on(brass),
      )
      ..drawRect(
        Rect.fromLTRB(-10, plan.rail - 3, size.width + 10, plan.rail - 1.6),
        p..color = light.on(const Color(0xFFFFE3A0)),
      );
    _lamp(canvas, p);
  }

  void _floor(Canvas canvas, Size size, Paint p) {
    final top = plan.opening.bottom;
    canvas.drawRect(
      Rect.fromLTRB(0, top, size.width, size.height),
      p..color = light.wall(const Color(0xFFF3E3C8)),
    );
    final line = Paint()
      ..strokeWidth = 1.4
      ..color = light.wall(const Color(0xFFDCC7A2));
    for (var i = -7; i <= 7; i++) {
      canvas.drawLine(
        Offset(size.width / 2 + i * 34, top),
        Offset(size.width / 2 + i * 62, size.height),
        line,
      );
    }
    final gap = plan.leaf * motion.open, mid = size.width / 2;
    if (gap > 1) {
      final glow = Color.lerp(tone.low, const Color(0xFFFFE2A0), .5)!;
      canvas.drawPath(
        Path()..addPolygon([
          Offset(mid - gap, top),
          Offset(mid + gap, top),
          Offset(mid + gap * 1.7 + 30, plan.desk),
          Offset(mid - gap * 1.5 + 14, plan.desk),
        ], true),
        p..color = glow.withValues(alpha: light.night ? .16 : .62),
      );
    }
    canvas
      ..drawLine(Offset(0, top + 13), Offset(size.width, top + 13), line)
      ..drawRect(
        Rect.fromLTRB(0, top, size.width, top + 3),
        p..color = light.wall(const Color(0xFFB99B72)),
      );
  }

  void _leafAt(Canvas canvas, double x, Paint p, {required bool left}) {
    final o = plan.opening, w = plan.leaf;
    final r = Rect.fromLTRB(x, o.top - 1, x + w, o.bottom - 1);
    const bar = 11.0;
    final sill = r.bottom - o.height * .34;
    final body = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(r);
    final panes = <RRect>[];
    final half = (w - bar * 3) / 2;
    for (var i = 0; i < 2; i++) {
      final l = r.left + bar + i * (half + bar);
      final pane = RRect.fromLTRBAndCorners(
        l,
        r.top + bar + 2,
        l + half,
        sill,
        topLeft: const Radius.circular(12),
        topRight: const Radius.circular(12),
      );
      panes.add(pane);
      body.addRRect(pane);
    }
    // Shadow on the wall, then glass, then wood.
    canvas.drawRect(r.shift(Offset(left ? -4 : 4, 3)), p..color = const Color(0x24102A20));
    for (final pane in panes) {
      canvas
        ..drawRRect(
          pane,
          p..color = light.on(const Color(0xFFD9F2E8)).withValues(alpha: light.night ? .34 : .46),
        )
        ..save()
        ..clipRRect(pane)
        ..drawPath(
          Path()..addPolygon([
            for (final (dx, low) in const [
              (4.0, false),
              (20.0, false),
              (-8.0, true),
              (-24.0, true),
            ])
              Offset(pane.left + half * .4 + dx, low ? pane.bottom : pane.top),
          ], true),
          p..color = const Color(0x38FFFFFF),
        )
        ..restore();
    }
    final low = RRect.fromRectAndRadius(
      Rect.fromLTRB(r.left + bar, sill + 9, r.right - bar, r.bottom - 10),
      const Radius.circular(5),
    );
    canvas
      ..drawPath(body, p..color = light.on(green))
      ..drawRect(
        Rect.fromLTRB(left ? r.right - 3 : r.left, r.top, left ? r.right : r.left + 3, r.bottom),
        p..color = light.on(deep),
      )
      ..drawRRect(low, p..color = light.on(deep))
      ..drawRRect(low.deflate(3), p..color = light.on(const Color(0xFF3C9470)));
    // Wheels on the rail, and the handle.
    for (final f in const [.2, .8]) {
      canvas
        ..drawRect(
          Rect.fromCenter(center: Offset(r.left + w * f, plan.rail + 4), width: 5, height: 12),
          p..color = light.on(brass),
        )
        ..drawCircle(
          Offset(r.left + w * f, plan.rail - 3),
          5,
          p..color = light.on(const Color(0xFF9A6F1E)),
        );
    }
    final grip = Rect.fromCenter(
      center: Offset(left ? r.right - bar / 2 : r.left + bar / 2, r.top + o.height * .5),
      width: 5,
      height: o.height * .17,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(grip, const Radius.circular(3)),
      p..color = light.on(const Color(0xFFFFD977)),
    );
  }

  /// The lamp over the door. Green: come in. Red: somebody is with the doctor.
  void _lamp(Canvas canvas, Paint p) {
    final at = Offset(plan.opening.center.dx, plan.rail - 13);
    final on = taken ? const Color(0xFFE5391C) : const Color(0xFF35C77F);
    canvas
      ..drawCircle(at, 16, p..color = on.withValues(alpha: light.night ? .26 : .18))
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: at + const Offset(0, 8), width: 24, height: 5),
          const Radius.circular(2),
        ),
        p..color = light.on(const Color(0xFF9A6F1E)),
      )
      ..drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromCenter(center: at, width: 17, height: 14),
          topLeft: const Radius.circular(8),
          topRight: const Radius.circular(8),
        ),
        p..color = on,
      )
      ..drawCircle(at + const Offset(-3.4, -1.6), 2, p..color = const Color(0x99FFFFFF));
  }

  @override
  bool shouldRepaint(DoorPainter old) =>
      old.plan != plan ||
      old.light != light ||
      old.taken != taken ||
      old.tone != tone ||
      old.motion != motion;
}

/// The heartbeat that runs along the wall: a glass tube with a red line in it.
class PulsePainter extends CustomPainter {
  PulsePainter(this.plan, this.light, this.pulse) : super(repaint: pulse);
  final RoomPlan plan;
  final IndoorLight light;
  final Pulse pulse;

  /// The height of the line, up to 1, at the point [u] of one heartbeat. [u] runs
  /// from 0 to 1.
  static double _beat(double u) {
    double bump(double at, double wide, double high) =>
        high * math.exp(-math.pow((u - at) / wide, 2));
    return bump(.2, .045, .16) +
        bump(.345, .014, -.2) +
        bump(.385, .017, 1) +
        bump(.43, .016, -.36) +
        bump(.64, .06, .24);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final y = plan.pulse, high = plan.small ? 13.0 : 18.0;
    final from = 46.0, to = size.width - 20;
    const long = 92.0;
    final line = Path();
    for (var x = from; x <= to; x += 1.5) {
      final u = (pulse.beats - (to - x) / long) % 1;
      final at = y - _beat(u) * high;
      x == from ? line.moveTo(x, at) : line.lineTo(x, at);
    }
    const red = Color(0xFFE2402B);
    final color = light.night ? const Color(0xFFFF7A66) : red;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..shader = LinearGradient(
        colors: [color.withValues(alpha: 0), color, color],
        stops: const [0, .3, 1],
      ).createShader(Rect.fromLTRB(from, 0, to, 1));
    if (light.night) {
      canvas.drawPath(
        line,
        stroke
          ..strokeWidth = 8
          ..color = const Color(0x33000000),
      );
    }
    canvas
      ..drawPath(
        line,
        stroke
          ..strokeWidth = 2.4
          ..color = const Color(0xFF000000),
      )
      ..drawCircle(Offset(to, y - _beat(pulse.beats % 1) * high), 4, Paint()..color = color);
    // A small heart at the start of the line, beating along.
    final u = pulse.beats % 1, big = 1 + .22 * math.exp(-math.pow((u - .42) / .09, 2));
    canvas
      ..save()
      ..translate(30, y - 1)
      ..scale(big)
      ..drawPath(
        Path()
          ..moveTo(0, 8)
          ..cubicTo(-13, -1, -9, -10, -4, -9)
          ..cubicTo(-1.5, -8.6, 0, -6, 0, -5)
          ..cubicTo(0, -6, 1.5, -8.6, 4, -9)
          ..cubicTo(9, -10, 13, -1, 0, 8),
        Paint()..color = color,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(PulsePainter old) =>
      old.plan != plan || old.light != light || old.pulse != pulse;
}
