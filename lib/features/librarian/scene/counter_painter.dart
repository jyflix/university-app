import 'dart:ui' as ui;

import '../../../core/core.dart';
import 'desk_plan.dart';
import 'hall_painter.dart';

/// The librarian's side of the counter: the mat, the box for returns, the ink
/// pad, the bell, the lamp, and the books kept for people.
class CounterPainter extends CustomPainter {
  CounterPainter(this.plan, this.light, this.kept);
  final DeskPlan plan;
  final LibraryLight light;

  /// Books with somebody's name on them, waiting to be fetched.
  final List<Book> kept;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..clipRect(Offset.zero & size)
      ..translate(0, plan.top)
      ..scale(plan.u);
    _top(canvas);
    _mat(canvas);
    _box(canvas);
    _kept(canvas);
    _bell(canvas);
    _pad(canvas);
    _lamp(canvas);
  }

  void _top(Canvas canvas) {
    final p = Paint();
    final w = plan.w;
    final top = Color.lerp(light.wood, light.woodLight, .62)!;
    canvas
      ..drawRect(Rect.fromLTRB(0, DeskPlan.counter, w, DeskPlan.tall), p..color = top)
      ..drawRect(
        Rect.fromLTRB(0, DeskPlan.counter, w, DeskPlan.counter + 3),
        p..color = Color.lerp(light.woodLight, light.cream, .3)!,
      );
    final grain = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round
      ..color = light.wood.withValues(alpha: .55);
    final d = Dice(41);
    for (var i = 0; i < 17; i++) {
      final x = d.unit() * w, y = DeskPlan.counter + 9 + i * 6.8, long = 26 + d.unit() * 90;
      canvas.drawPath(
        Path()
          ..moveTo(x, y)
          ..quadraticBezierTo(x + long / 2, y + (d.unit() - .5) * 5, x + long, y),
        grain,
      );
    }
    // The patch of daylight that falls through the window onto the wood.
    final day = 1 - light.lamps;
    if (day > .1) {
      canvas.drawPath(
        Path()..addPolygon([
          Offset(plan.window.left + 20, DeskPlan.counter + 3),
          Offset(plan.window.right + 10, DeskPlan.counter + 3),
          Offset(plan.window.right + 100, DeskPlan.tall),
          Offset(plan.window.left + 80, DeskPlan.tall),
        ], true),
        p..color = const Color(0xFFFFE9B0).withValues(alpha: .3 * day),
      );
    }
  }

  void _mat(Canvas canvas) {
    final p = Paint();
    final m = plan.mat;
    final leather = light.on(const Color(0xFF7B2C3E)), deep = light.on(const Color(0xFF5E1F31));
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(m.translate(0, 3), const Radius.circular(7)),
        p..color = const Color(0xFF1A0E14).withValues(alpha: .28),
      )
      ..drawRRect(RRect.fromRectAndRadius(m, const Radius.circular(7)), p..color = leather)
      ..drawRRect(
        RRect.fromRectAndRadius(m.deflate(5), const Radius.circular(4)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..color = deep,
      );
    for (final (x, y, sx, sy) in [
      (m.left, m.top, 1.0, 1.0),
      (m.right, m.top, -1.0, 1.0),
      (m.left, m.bottom, 1.0, -1.0),
      (m.right, m.bottom, -1.0, -1.0),
    ]) {
      canvas.drawPath(
        Path()
          ..moveTo(x, y + sy * 16)
          ..lineTo(x, y + sy * 6)
          ..quadraticBezierTo(x, y, x + sx * 6, y)
          ..lineTo(x + sx * 16, y)
          ..close(),
        p..color = light.brass,
      );
    }
  }

  /// A painted box with a slit in its side. The cat sleeps on the lid.
  void _box(Canvas canvas) {
    final p = Paint();
    final paint = light.on(const Color(0xFF2F8A68)),
        lid = light.on(const Color(0xFF4FAE88)),
        side = light.on(const Color(0xFF1F6B50));
    const bottom = DeskPlan.tall + 6;
    canvas
      ..drawPath(
        Path()..addPolygon(const [
          Offset(104, bottom),
          Offset(122, bottom - 18),
          Offset(132, bottom - 12),
          Offset(116, bottom),
        ], true),
        p..color = const Color(0xFF1A0E14).withValues(alpha: .25),
      )
      ..drawPath(
        Path()..addPolygon(const [
          Offset(-6, 190),
          Offset(102, 190),
          Offset(121, 172),
          Offset(-6, 172),
        ], true),
        p..color = lid,
      )
      ..drawRect(const Rect.fromLTRB(-6, 190, 102, bottom), p..color = paint)
      ..drawRect(
        const Rect.fromLTRB(-6, 190, 102, 192.4),
        p..color = Color.lerp(lid, light.cream, .35)!,
      )
      ..drawPath(
        Path()..addPolygon(const [
          Offset(102, 190),
          Offset(121, 172),
          Offset(121, bottom - 18),
          Offset(102, bottom),
        ], true),
        p..color = side,
      );
    // The slit with its brass lips.
    canvas
      ..drawPath(
        Path()..addPolygon(const [
          Offset(106.5, 193),
          Offset(117.5, 182),
          Offset(117.5, 233),
          Offset(106.5, 246),
        ], true),
        p..color = light.brass,
      )
      ..drawPath(
        Path()..addPolygon(const [
          Offset(109.5, 194.4),
          Offset(114.8, 189),
          Offset(114.8, 231),
          Offset(109.5, 238),
        ], true),
        p..color = const Color(0xFF12070C),
      );
    final words = TextPainter(
      text: TextSpan(
        text: 'Returns',
        style: T.style(14, 700, width: 98, height: 1.1).tint(const Color(0xFF33241F)),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final plate = Rect.fromCenter(
      center: const Offset(49, 223),
      width: words.width + 18,
      height: 21,
    );
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(plate.inflate(1.8), const Radius.circular(5)),
        p..color = light.brass,
      )
      ..drawRRect(
        RRect.fromRectAndRadius(plate, const Radius.circular(3.5)),
        p..color = light.cream,
      );
    words
      ..paint(canvas, plate.center - Offset(words.width / 2, words.height / 2 - .5))
      ..dispose();
  }

  void _kept(Canvas canvas) {
    var x = plan.bell.dx + 24;
    for (final b in kept.take(3)) {
      final wide = 9 + b.thick * 7, tall = 33 * (.6 + b.height * .4);
      final r = Rect.fromLTWH(x, 143 - tall, wide, tall);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(r.left + 2.5, r.top - 9, wide - 6, 14),
          const Radius.circular(1.4),
        ),
        Paint()..color = light.on(Paper.mint.day),
      );
      paintSpine(canvas, b, r, light);
      x += wide + 1;
    }
  }

  void _bell(Canvas canvas) {
    final p = Paint();
    final at = plan.bell;
    canvas
      ..drawOval(
        Rect.fromCenter(center: at + const Offset(0, 14), width: 40, height: 9),
        p..color = const Color(0xFF1A0E14).withValues(alpha: .25),
      )
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(at.dx - 17, at.dy + 7, 34, 6),
          const Radius.circular(3),
        ),
        p..color = light.on(const Color(0xFF3A3346)),
      )
      ..drawPath(
        Path()
          ..moveTo(at.dx - 14.5, at.dy + 7)
          ..arcToPoint(Offset(at.dx + 14.5, at.dy + 7), radius: const Radius.circular(14.5))
          ..close(),
        p..color = light.brass,
      )
      ..drawArc(
        Rect.fromCircle(center: at + const Offset(0, 7), radius: 10),
        3.5,
        .8,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4
          ..strokeCap = StrokeCap.round
          ..color = light.cream,
      )
      ..drawRect(
        Rect.fromLTWH(at.dx - 1.4, at.dy - 11, 2.8, 5),
        p..color = light.on(const Color(0xFF3A3346)),
      )
      ..drawCircle(at + const Offset(0, -11.5), 3, p..color = light.on(const Color(0xFF3A3346)));
  }

  /// The open tin with the violet ink pad, where the stamp stands.
  void _pad(Canvas canvas) {
    final p = Paint();
    final at = plan.pad + const Offset(0, 1);
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: at + const Offset(1, 5), width: 92, height: 27),
          const Radius.circular(6),
        ),
        p..color = const Color(0xFF1A0E14).withValues(alpha: .3),
      )
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: at + const Offset(0, 1.5), width: 88, height: 27),
          const Radius.circular(5),
        ),
        p..color = light.on(const Color(0xFF261F31)),
      )
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: at, width: 88, height: 25),
          const Radius.circular(5),
        ),
        p..color = light.on(const Color(0xFF4A4159)),
      )
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: at, width: 78, height: 17),
          const Radius.circular(3),
        ),
        p..color = light.on(const Color(0xFF38208C)),
      );
  }

  void _lamp(Canvas canvas) {
    final p = Paint();
    final x = plan.w - 34;
    final on = light.lamps;
    final shade = Rect.fromLTWH(x - 34, 100, 82, 17);
    canvas
      ..drawOval(
        Rect.fromCenter(center: Offset(x + 1, 151), width: 46, height: 11),
        p..color = const Color(0xFF1A0E14).withValues(alpha: .28),
      )
      ..drawOval(
        Rect.fromCenter(center: Offset(x, 148), width: 40, height: 10),
        p..color = light.brass,
      )
      ..drawOval(
        Rect.fromCenter(center: Offset(x, 146.4), width: 30, height: 6),
        p..color = Color.lerp(light.brass, light.cream, .4)!,
      )
      ..drawRect(Rect.fromLTWH(x - 2, 94, 4, 53), p..color = light.brass);
    if (on > .05) {
      final heart = shade.bottomCenter;
      canvas.drawCircle(
        heart,
        150,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = ui.Gradient.radial(heart, 150, [
            const Color(0xFFFFB45A).withValues(alpha: .34 * on),
            const Color(0x00FFB45A),
          ]),
      );
    }
    canvas
      ..drawRRect(
        RRect.fromRectAndCorners(
          shade,
          topLeft: const Radius.circular(17),
          topRight: const Radius.circular(17),
          bottomLeft: const Radius.circular(3),
          bottomRight: const Radius.circular(3),
        ),
        p..color = Color.lerp(const Color(0xFF239065), const Color(0xFF63D79B), on * .7)!,
      )
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(shade.left + 13, shade.top + 3.4, 34, 3.4),
          const Radius.circular(2),
        ),
        p..color = const Color(0xFFFFF4E2).withValues(alpha: .55),
      )
      ..drawRect(
        Rect.fromLTWH(shade.left + 3, shade.bottom - 2.6, shade.width - 6, 3.4),
        p..color = Color.lerp(light.brass, const Color(0xFFFFF3C4), on)!,
      )
      ..drawCircle(Offset(x, 98), 4, p..color = light.brass);
  }

  @override
  bool shouldRepaint(CounterPainter old) =>
      old.plan != plan ||
      old.light != light ||
      old.kept.length != kept.length ||
      !old.kept.every(kept.contains);
}
