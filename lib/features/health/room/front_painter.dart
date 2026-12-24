import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import '../../../core/core.dart';
import 'room_motion.dart';
import 'room_plan.dart';

/// The patient's chair and whoever is on the way to it.
class ChairPainter extends CustomPainter {
  ChairPainter(this.plan, this.light, this.motion, this.time) : super(repaint: Listenable.merge([motion, time]));
  final RoomPlan plan;
  final IndoorLight light;
  final RoomMotion motion;
  final ValueNotifier<double> time;

  @override
  void paint(Canvas canvas, Size size) {
    final way = motion.way;
    final near = way > .86;
    if (motion.face != null && !near) _person(canvas, size);
    _chair(canvas);
    if (motion.face != null && near) _person(canvas, size);
  }

  void _chair(Canvas canvas) {
    final s = plan.seat, h = plan.near, p = Paint();
    final back = Rect.fromLTRB(s.dx - h * .19, s.dy - h * .36, s.dx + h * .19, s.dy - h * .12);
    for (final x in [back.left + 9, back.right - 9]) {
      canvas.drawRect(Rect.fromLTRB(x - 3.5, back.top + 8, x + 3.5, s.dy + 20), p..color = light.on(const Color(0xFF8A5430)));
    }
    canvas
      ..drawRRect(RRect.fromRectAndRadius(back, const Radius.circular(12)), p..color = light.on(const Color(0xFFB26F3E)))
      ..drawRRect(RRect.fromRectAndRadius(back.deflate(5), const Radius.circular(8)), p..color = light.on(const Color(0xFFF08A6B)))
      ..drawRRect(RRect.fromLTRBR(back.left + 9, back.top + 8, back.right - 9, back.top + 12, const Radius.circular(2)), p..color = light.on(const Color(0xFFF9AE93)));
  }

  void _person(Canvas canvas, Size size) {
    const door = .4;
    final way = motion.way, h = plan.person, near = plan.near;
    final start = Offset(motion.from.dx * size.width, plan.porch), gate = Offset(plan.opening.center.dx, plan.opening.bottom + 4);
    final feet = plan.seat + Offset(0, near * .267 - near * .12);
    final Offset at;
    final double tall;
    if (way < door) {
      final k = way / door;
      at = Offset.lerp(start, gate, k)!;
      tall = h * (1 + .1 * k);
    } else {
      // Coming closer, somebody grows faster and faster.
      final k = (way - door) / (1 - door);
      tall = h * 1.1 * math.pow(near / (h * 1.1), k);
      at = Offset.lerp(gate, feet, (tall - h * 1.1) / (near - h * 1.1))!;
    }
    final t = time.value, blink = t % 3.7;
    final down = Curves.easeInOut.transform(motion.sit);
    final sitting = motion.sit > 0;
    canvas.save();
    if (way < door) canvas.clipRect(Rect.fromLTRB(0, 0, size.width, plan.opening.bottom));
    paintFigure(
      canvas,
      sitting ? at + Offset(math.sin(t * .8) * .8, -near * .267 + lerpDouble(0, near * .12, down)!) : at,
      tall,
      motion.face!,
      step: way < 1 ? way * 11 : 0,
      sitting: sitting,
      lids: blink < .16 ? math.sin(blink / .16 * math.pi) : 0,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(ChairPainter old) => old.plan != plan || old.light != light || old.motion != motion || old.time != time;
}

/// The desk under the doctor's hands: stethoscope, note pad, a thermometer in
/// its tumbler and the jar of lozenges.
class DeskPainter extends CustomPainter {
  DeskPainter(this.plan, this.light, {required this.jar});
  final RoomPlan plan;
  final IndoorLight light;

  /// How full the jar is, 0 to 1.
  final double jar;

  static const _wood = Color(0xFFE8BE84);

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint(), y = plan.desk;
    canvas
      ..drawRect(Rect.fromLTRB(0, y, size.width, size.height), p..color = light.on(_wood))
      ..drawRect(Rect.fromLTRB(0, y, size.width, y + 3), p..color = light.on(const Color(0xFFF7DDB2)))
      ..drawRect(Rect.fromLTRB(0, size.height - 9, size.width, size.height), p..color = light.on(const Color(0xFFB98547)));
    final d = Dice(9);
    for (var i = 0; i < 5; i++) {
      final x = d.unit() * size.width, v = y + 12 + d.unit() * (size.height - y - 26);
      canvas.drawRRect(RRect.fromLTRBR(x, v, x + 40 + d.unit() * 50, v + 1.6, const Radius.circular(1)), p..color = light.on(const Color(0xFFD9A964)));
    }
    _pad(canvas, p);
    _stethoscope(canvas, p);
    _tumbler(canvas, p);
    _jar(canvas, p);
  }

  void _pad(Canvas canvas, Paint p) {
    final r = plan.pad;
    Path sheet(double grow, double drop) => Path()
      ..addPolygon([Offset(r.left + 9, r.top + drop), Offset(r.right - 9, r.top + drop), Offset(r.right + grow, r.bottom + drop), Offset(r.left - grow, r.bottom + drop)], true);
    canvas
      ..drawPath(sheet(1, 4), p..color = light.on(const Color(0xFFB98547)))
      ..drawPath(sheet(0, 2), p..color = light.on(const Color(0xFF8FCFAC)))
      ..drawPath(sheet(0, 0), p..color = light.on(Paper.mint.day));
    final line = p..color = light.on(const Color(0xFF7DB897));
    for (var i = 1; i < 4; i++) {
      final v = r.top + 5 + i * 6.6, grow = i * 1.9;
      canvas.drawRect(Rect.fromLTRB(r.left + 15 - grow, v, r.right - 15 + grow - (i == 3 ? 24 : 0), v + 1.5), line);
    }
    // The pen lies across.
    canvas.drawLine(r.bottomRight + const Offset(-20, -6), r.topRight + const Offset(6, 6), Paint()
      ..strokeWidth = 4.4
      ..strokeCap = StrokeCap.round
      ..color = light.on(dryInk));
  }

  void _stethoscope(Canvas canvas, Paint p) {
    final x = plan.size.width * .53, y = plan.desk + (plan.small ? 13 : 16);
    final tube = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 5
      ..color = light.on(const Color(0xFF3A3550));
    final steel = light.on(const Color(0xFFC6CBD8));
    canvas
      ..drawPath(Path()..moveTo(x + 58, y + 10)..cubicTo(x + 30, y - 8, x - 6, y - 4, x, y + 11)..cubicTo(x + 5, y + 24, x + 40, y + 24, x + 32, y + 9)..cubicTo(x + 28, y + 1, x + 13, y + 3, x + 16, y + 11), tube)
      ..drawPath(Path()..moveTo(x + 58, y + 10)..quadraticBezierTo(x + 66, y + 3, x + 64, y - 5)..moveTo(x + 58, y + 10)..quadraticBezierTo(x + 70, y + 10, x + 73, y + 2), tube
        ..strokeWidth = 3
        ..color = steel)
      ..drawCircle(Offset(x + 64, y - 6), 3, p..color = light.on(const Color(0xFF3A3550)))
      ..drawCircle(Offset(x + 73.4, y + 1), 3, p)
      ..drawOval(Rect.fromCenter(center: Offset(x + 17, y + 14), width: 23, height: 14), p..color = steel)
      ..drawOval(Rect.fromCenter(center: Offset(x + 17, y + 12), width: 18, height: 10), p..color = light.on(const Color(0xFFEDF0F6)));
  }

  void _tumbler(Canvas canvas, Paint p) {
    final r = plan.tumbler;
    final glass = Path()
      ..moveTo(r.left, r.top)
      ..lineTo(r.right, r.top)
      ..lineTo(r.right - 3, r.bottom)
      ..quadraticBezierTo(r.center.dx, r.bottom + 4, r.left + 3, r.bottom)
      ..close();
    canvas
      ..drawOval(Rect.fromCenter(center: r.bottomCenter + const Offset(6, 0), width: 34, height: 7), p..color = light.on(const Color(0xFFC99A5A)))
      ..save()
      ..translate(r.center.dx + 1, r.bottom - 4)
      ..rotate(.24)
      ..drawRRect(RRect.fromLTRBR(-3.6, -58, 3.6, 0, const Radius.circular(4)), p..color = light.on(const Color(0xFFFDFEFF)))
      ..drawRRect(RRect.fromLTRBR(-1.1, -40, 1.1, -4, const Radius.circular(1)), p..color = light.on(const Color(0xFFE2402B)))
      ..drawCircle(const Offset(0, -4), 3, p)
      ..restore()
      ..drawPath(glass, p..color = light.on(const Color(0xFFBFE6F2)).withValues(alpha: .5))
      ..drawPath(Path()..addRect(Rect.fromLTRB(r.left + 4, r.top + 3, r.left + 7, r.bottom - 5)), p..color = const Color(0x99FFFFFF));
  }

  void _jar(Canvas canvas, Paint p) {
    final r = plan.jar;
    final glass = RRect.fromRectAndRadius(Rect.fromLTRB(r.left, r.top + 9, r.right, r.bottom), const Radius.circular(10));
    canvas
      ..drawOval(Rect.fromCenter(center: r.bottomCenter + const Offset(8, -1), width: 50, height: 9), p..color = light.on(const Color(0xFFC99A5A)))
      ..drawRRect(glass, p..color = light.on(const Color(0xFFD5EEF4)).withValues(alpha: .75))
      ..save()
      ..clipRRect(glass.deflate(3));
    const sweets = [Color(0xFFE5391C), Color(0xFFF3A93B), Color(0xFFF08A6B), Color(0xFF8E6BC9)];
    final d = Dice(3), rows = (jar.clamp(0, 1) * 5).ceil();
    for (var row = 0; row < rows; row++) {
      for (var i = 0; i < 5; i++) {
        final at = Offset(r.left + 6 + i * 8.6 + (row.isOdd ? -3 : 1), r.bottom - 8 - row * 7.2);
        canvas
          ..drawCircle(at, 4.7, p..color = light.on(sweets[d.next(sweets.length)]))
          ..drawCircle(at + const Offset(-1.4, -1.6), 1.2, p..color = const Color(0x88FFFFFF));
      }
    }
    canvas
      ..restore()
      ..drawRRect(RRect.fromLTRBR(r.left + 5, r.top + 15, r.left + 9, r.bottom - 12, const Radius.circular(2)), p..color = const Color(0xAAFFFFFF))
      ..drawRRect(RRect.fromLTRBR(r.left + 3, r.top + 2, r.right - 3, r.top + 11, const Radius.circular(4)), p..color = light.on(const Color(0xFF2F7D5B)))
      ..drawCircle(Offset(r.center.dx, r.top), 4.5, p..color = light.on(const Color(0xFF1F5C42)));
  }

  @override
  bool shouldRepaint(DeskPainter old) => old.plan != plan || old.light != light || old.jar != jar;
}
