import 'dart:math' as math;

import '../../../core/core.dart';
import 'jar_plan.dart';

/// The accounts office around the jar: the window on the campus, the counter,
/// the receipt spike, the calculator and the till.
class CounterPainter extends CustomPainter {
  CounterPainter(
    this.plan,
    this.light,
    this.time, {
    required this.receipts,
    required this.torn,
    required this.landing,
  }) : super(repaint: Listenable.merge([time, landing]));
  final JarPlan plan;
  final OfficeLight light;
  final ValueNotifier<double> time;

  /// How many payments came in today. Each is a paper on the spike, up to nine.
  final int receipts;

  /// How many of them are on the signed roll of the day, which hangs on the
  /// spike as well. Null while the day is still open.
  final int? torn;

  /// The fall of the roll onto the spike, 0 to 1.
  final Animation<double> landing;

  @override
  void paint(Canvas canvas, Size size) {
    _wall(canvas, size);
    _window(canvas);
    _lamp(canvas, size);
    _counter(canvas, size);
    _spike(canvas);
    _calculator(canvas);
    _till(canvas);
  }

  void _wall(Canvas canvas, Size size) {
    final deep = Paint()..color = light.wallDeep;
    canvas.drawRect(Offset.zero & size, Paint()..color = light.wall);
    // Panelling below a rail.
    final rail = plan.counter - 20;
    canvas
      ..drawRect(Rect.fromLTRB(0, rail, size.width, plan.counter), deep)
      ..drawRect(
        Rect.fromLTRB(0, rail - 4, size.width, rail),
        Paint()..color = Color.lerp(light.wall, light.cream, .16)!,
      );
  }

  void _window(Canvas canvas) {
    final w = plan.window, tone = light.sky, t = time.value;
    final frame = Paint()..color = light.cream;
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(w.inflate(6).shift(const Offset(3, 4)), const Radius.circular(5)),
        Paint()..color = light.wallDeep,
      )
      ..drawRRect(RRect.fromRectAndRadius(w.inflate(6), const Radius.circular(5)), frame)
      ..save()
      ..clipRect(w)
      ..translate(w.left, w.top);
    final view = w.size, ground = view.height;
    SkyPainter(
      hour: light.hour,
      time: time,
      dim: light.dark ? .22 : 0,
      clouds: 2,
      horizon: .95,
      peak: .25,
      seed: 9,
    ).paint(canvas, view);
    paintHills(canvas, view, tone, y: ground * .82, seed: 7, layers: 2);
    paintBlock(
      canvas,
      Rect.fromLTWH(view.width * .3, ground * .6, view.width * .82, ground * .36),
      tone,
      const Block(wall: Color(0xFFE79A86), floors: 2, bays: 5, arches: true, seed: 4),
      time: t,
    );
    canvas.drawRect(
      Rect.fromLTRB(0, ground * .93, view.width, ground),
      Paint()..color = tone.on(const Color(0xFF5E9C57)),
    );
    paintGulmohar(
      canvas,
      Offset(view.width * .2, ground * .97),
      ground * .74,
      tone,
      time: t,
      seed: 3,
    );
    canvas
      ..restore()
      ..drawRect(Rect.fromCenter(center: w.center, width: 5, height: w.height), frame)
      ..drawRect(Rect.fromLTWH(w.left, w.top + w.height * .34, w.width, 5), frame)
      ..drawRRect(
        RRect.fromLTRBR(
          w.left - 13,
          w.bottom + 3,
          w.right + 13,
          w.bottom + 11,
          const Radius.circular(3),
        ),
        frame,
      )
      ..drawRect(
        Rect.fromLTRB(w.left - 9, w.bottom + 11, w.right + 9, w.bottom + 14),
        Paint()..color = light.wallDeep,
      );
  }

  /// A brass lamp over the till. It is on when the sun is not.
  void _lamp(Canvas canvas, Size size) {
    final at = Offset(size.width * .925, plan.window.top + (plan.counter - plan.window.top) * .2);
    if (light.lamp > .15) {
      canvas
        ..drawPath(
          Path()
            ..moveTo(at.dx - 12, at.dy + 6)
            ..lineTo(at.dx + 12, at.dy + 6)
            ..lineTo(at.dx + 64, plan.counter)
            ..lineTo(at.dx - 74, plan.counter)
            ..close(),
          Paint()..color = const Color(0xFFFFD98A).withValues(alpha: .15 * light.lamp),
        )
        ..drawCircle(
          at + const Offset(0, 6),
          26,
          Paint()..color = const Color(0xFFFFE2A0).withValues(alpha: .22 * light.lamp),
        );
    }
    canvas
      ..drawPath(
        Path()
          ..moveTo(size.width + 4, at.dy + 26)
          ..quadraticBezierTo(at.dx + 30, at.dy - 34, at.dx, at.dy - 12),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round
          ..color = light.brass,
      )
      ..drawCircle(
        at + const Offset(0, 6),
        6,
        Paint()..color = Color.lerp(light.cream, const Color(0xFFFFF3C4), light.lamp)!,
      )
      ..drawPath(
        Path()
          ..moveTo(at.dx - 8, at.dy - 13)
          ..lineTo(at.dx + 8, at.dy - 13)
          ..quadraticBezierTo(at.dx + 19, at.dy - 6, at.dx + 21, at.dy + 6)
          ..lineTo(at.dx - 21, at.dy + 6)
          ..quadraticBezierTo(at.dx - 19, at.dy - 6, at.dx - 8, at.dy - 13)
          ..close(),
        Paint()..color = light.on(const Color(0xFF1E7A6C)),
      );
  }

  void _counter(Canvas canvas, Size size) {
    final wood = Paint()..color = light.wood;
    canvas
      ..drawRect(Rect.fromLTRB(0, plan.counter, size.width, size.height), wood)
      ..drawRect(
        Rect.fromLTRB(0, plan.counter, size.width, plan.counter + 3),
        Paint()..color = light.woodLight,
      )
      ..drawRect(
        Rect.fromLTRB(0, plan.edge, size.width, plan.edge + 4),
        Paint()..color = light.woodLight,
      )
      ..drawRect(
        Rect.fromLTRB(0, plan.edge + 4, size.width, size.height),
        Paint()..color = light.woodDark,
      );
    final grain = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..color = light.woodDark.withValues(alpha: .34);
    for (final (x, y, l) in const [
      (.03, .34, .2),
      (.3, .74, .24),
      (.52, .3, .1),
      (.7, .62, .22),
      (.02, .84, .16),
      (.86, .42, .12),
    ]) {
      final top = plan.counter + (plan.edge - plan.counter) * y;
      canvas.drawLine(Offset(size.width * x, top), Offset(size.width * (x + l), top), grain);
    }
    // Daylight from the window lies across the wood.
    if (light.lamp < .8) {
      final w = plan.window;
      canvas.drawPath(
        Path()
          ..moveTo(w.left + 20, plan.counter)
          ..lineTo(w.right + 16, plan.counter)
          ..lineTo(w.right + 58, plan.edge)
          ..lineTo(w.left + 50, plan.edge)
          ..close(),
        Paint()..color = const Color(0xFFFFE9B0).withValues(alpha: .26 * (1 - light.lamp)),
      );
    }
  }

  void _spike(Canvas canvas) {
    final foot = plan.spike, tall = plan.tall * .42;
    canvas
      ..drawOval(
        Rect.fromCenter(center: foot + const Offset(2, 3), width: 40, height: 11),
        Paint()..color = light.woodDark.withValues(alpha: .6),
      )
      ..drawOval(
        Rect.fromCenter(center: foot, width: 36, height: 11),
        Paint()..color = light.brassDark,
      )
      ..drawOval(
        Rect.fromCenter(center: foot - const Offset(0, 2.4), width: 36, height: 10),
        Paint()..color = light.brass,
      );
    final n = math.min(receipts, 9);
    for (var i = 0; i < n; i++) {
      final d = Dice(i * 11 + 3), y = foot.dy - 8 - i * 6.4, turn = (d.unit() - .5) * .3;
      canvas
        ..save()
        ..translate(foot.dx + (d.unit() - .5) * 5, y)
        ..rotate(turn)
        ..drawRRect(
          RRect.fromRectAndRadius(const Rect.fromLTWH(-17, -3, 34, 9), const Radius.circular(1.5)),
          Paint()
            ..color = light.on(
              Color.lerp(Paper.sky.day, const Color(0xFF6E8FC0), i.isEven ? .22 : .06)!,
            ),
        )
        ..drawRRect(
          RRect.fromRectAndRadius(const Rect.fromLTWH(-17, -3, 34, 6), const Radius.circular(1.5)),
          Paint()..color = light.on(const Color(0xFFF7FAFF)),
        )
        ..restore();
    }
    final pin = Paint()
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..color = light.on(const Color(0xFFE6E2EE));
    canvas
      ..drawLine(foot - Offset(0, n * 6.4 + 6), foot - Offset(0, tall), pin)
      ..drawCircle(foot - Offset(0, tall), 2.2, Paint()..color = light.cream);
    if (torn != null) _dayRoll(canvas, foot - Offset(0, tall), pin);
  }

  /// The signed roll of the day, stuck through its head on the [tip].
  void _dayRoll(Canvas canvas, Offset tip, Paint pin) {
    final t = landing.value;
    if (t <= .3) return;
    final fall = Curves.bounceOut.transform((t - .3) / .7),
        sway = math.sin(time.value * 1.3) * .03 + (1 - fall) * .3;
    const paper = Rect.fromLTRB(-13, -7, 13, 33);
    // It comes out of the air above the desk.
    final seen = ((t - .3) / .12).clamp(0.0, 1.0);
    canvas
      ..save()
      ..translate(tip.dx, tip.dy + 13 - 150 * (1 - fall))
      ..rotate(-.05 + sway);
    if (seen < 1) {
      canvas.saveLayer(paper.inflate(8), Paint()..color = Colors.white.withValues(alpha: seen));
    }
    canvas.drawRect(
      paper.shift(const Offset(2, 3)),
      Paint()..color = const Color(0xFF2A0F1E).withValues(alpha: .26),
    );
    final edge = Path()
      ..moveTo(paper.left, paper.top)
      ..lineTo(paper.right, paper.top)
      ..lineTo(paper.right, paper.bottom);
    for (var i = 5; i >= 0; i--) {
      edge.lineTo(paper.left + paper.width * i / 6, paper.bottom - (i.isEven ? 0 : 3.4));
    }
    final print = Paint()
      ..strokeWidth = 1.6
      ..color = light.on(const Color(0xFF8D93A6));
    canvas.drawPath(edge..close(), Paint()..color = light.on(const Color(0xFFFFFFFF)));
    for (var i = 0; i < 4; i++) {
      canvas
        ..drawLine(Offset(-9, 5.0 + i * 4.6), Offset(1, 5.0 + i * 4.6), print)
        ..drawLine(Offset(5, 5.0 + i * 4.6), Offset(9, 5.0 + i * 4.6), print);
    }
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(4, 25), width: 13, height: 7),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = light.on(const Color(0xFFC03A3A)),
    );
    if (seen < 1) canvas.restore();
    canvas.restore();
    if (fall > .9) canvas.drawLine(tip, tip + const Offset(0, 12), pin);
  }

  void _calculator(Canvas canvas) {
    final r = plan.calculator, slant = r.height * .3;
    // A slab lying on the counter, seen from the front.
    final top = Path()
      ..moveTo(r.left + slant, r.top)
      ..lineTo(r.right - slant * .5, r.top)
      ..lineTo(r.right, r.bottom - 5)
      ..lineTo(r.left, r.bottom - 5)
      ..close();
    canvas
      ..drawRRect(
        RRect.fromLTRBR(r.left, r.bottom - 7, r.right, r.bottom, const Radius.circular(3)),
        Paint()..color = light.brassDark,
      )
      ..drawPath(top, Paint()..color = light.brass)
      ..drawPath(
        Path()
          ..moveTo(r.left + slant + 5, r.top + 3)
          ..lineTo(r.right - slant * .5 - 4, r.top + 3)
          ..lineTo(r.right - slant * .5 - 2.5, r.top + 10)
          ..lineTo(r.left + slant + 1.5, r.top + 10)
          ..close(),
        Paint()..color = light.on(const Color(0xFF1C3A34)),
      );
    final key = Paint();
    for (var row = 0; row < 2; row++) {
      final y = r.top + 14 + row * 7.0, spread = (row + 1) / 3;
      final from = r.left + slant * (1 - spread) + 4,
          to = r.right - slant * .5 * (1 - spread) - 4,
          step = (to - from) / 5;
      for (var i = 0; i < 5; i++) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(from + i * step, y, step - 2.4, 4.6),
            const Radius.circular(1.4),
          ),
          key..color = i == 4 ? light.on(const Color(0xFFD9472B)) : light.cream,
        );
      }
    }
  }

  /// A brass till that runs off the edge, with the day's roll sticking out.
  void _till(Canvas canvas) {
    final r = plan.till,
        brass = Paint()..color = light.brass,
        dark = Paint()..color = light.brassDark;
    final since = receipts - (torn ?? 0);
    final out = torn != null && since == 0 ? 7.0 : 20.0 + math.min(since, 8) * 3.4,
        curl = math.sin(time.value * 1.2) * 1.5;
    final roll = Rect.fromLTWH(r.left + 11, r.top - 12 - out, 34, out + 16);
    canvas.drawPath(
      Path()
        ..moveTo(roll.left, roll.bottom)
        ..lineTo(roll.left, roll.top + 5)
        ..quadraticBezierTo(roll.left + curl, roll.top - 6, roll.left + 9 + curl, roll.top - 4)
        ..lineTo(roll.right + 3 + curl, roll.top - 2)
        ..quadraticBezierTo(roll.right, roll.top, roll.right, roll.top + 8)
        ..lineTo(roll.right, roll.bottom)
        ..close(),
      Paint()..color = light.on(const Color(0xFFFFFFFF)),
    );
    final print = Paint()
      ..strokeWidth = 1.8
      ..color = light.on(const Color(0xFF8D93A6));
    for (var y = roll.top + 8; y < roll.bottom - 8; y += 5.4) {
      canvas
        ..drawLine(Offset(roll.left + 5, y), Offset(roll.left + 17, y), print)
        ..drawLine(Offset(roll.right - 9, y), Offset(roll.right - 4, y), print);
    }
    canvas
      ..drawRRect(
        RRect.fromLTRBR(r.left + 5, r.top - 12, r.right, r.top + 10, const Radius.circular(7)),
        dark,
      )
      ..drawRRect(
        RRect.fromLTRBR(r.left + 8, r.top - 5, r.right, r.top - 1, const Radius.circular(2)),
        Paint()..color = light.on(const Color(0xFF4A2A12)),
      )
      ..drawRRect(
        RRect.fromLTRBR(r.left, r.top + 4, r.right, r.bottom, const Radius.circular(8)),
        brass,
      )
      ..drawRRect(
        RRect.fromLTRBR(r.left, r.bottom - 17, r.right, r.bottom, const Radius.circular(8)),
        dark,
      )
      ..drawCircle(Offset(r.left + 26, r.bottom - 8.5), 3.4, Paint()..color = light.cream);
    for (var i = 0; i < 6; i++) {
      canvas.drawCircle(
        Offset(r.left + 14 + i % 3 * 14, r.top + 14 + i ~/ 3 * 12),
        4.4,
        Paint()..color = i == 0 ? light.on(const Color(0xFFD9472B)) : light.cream,
      );
    }
  }

  @override
  bool shouldRepaint(CounterPainter old) =>
      old.plan != plan || old.light != light || old.receipts != receipts || old.torn != torn;
}
