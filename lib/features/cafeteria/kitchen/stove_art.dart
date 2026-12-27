import 'dart:math' as math;

import '../../../core/core.dart';
import 'kitchen_light.dart';

/// What a dish is cooked in: a flat griddle (tawa), a deep round pan (kadhai), a
/// pot, or a jug for cold drinks.
enum Vessel { tawa, kadhai, pot, jug }

/// What the kitchen cooks a dish in. Anything it does not know, such as a new
/// special, goes into the kadhai.
Vessel vesselOf(String dishId) => switch (dishId) {
  'dosa' || 'paratha' || 'roll' => Vessel.tawa,
  'chai' || 'coffee' || 'noodles' || 'idli' || 'rajma' || 'thali' || 'biryani' => Vessel.pot,
  'lassi' || 'soda' => Vessel.jug,
  _ => Vessel.kadhai,
};

/// The colour of a dish and of the bits in it.
(Color, Color) foodOf(String dishId) => switch (dishId) {
  'dosa' => (const Color(0xFFE9A743), const Color(0xFFB66A22)),
  'paratha' => (const Color(0xFFE3B66E), const Color(0xFFA96A30)),
  'roll' => (const Color(0xFFEBC98C), const Color(0xFF5DAE4B)),
  'chai' => (const Color(0xFFC4824A), const Color(0xFFE2B283)),
  'coffee' => (const Color(0xFF7A4A2C), const Color(0xFFD9B48C)),
  'noodles' => (const Color(0xFFF2C14E), const Color(0xFF5DAE4B)),
  'rajma' => (const Color(0xFF9C3622), const Color(0xFFD96A45)),
  'biryani' => (const Color(0xFFEFA83A), const Color(0xFFFFF4E2)),
  'lassi' => (const Color(0xFFFFC04A), const Color(0xFFFFF4E2)),
  'soda' => (const Color(0xFFDDF1C9), const Color(0xFFA8CF6B)),
  'idli' || 'thali' => (const Color(0xFFF2E6CF), const Color(0xFFE3A33C)),
  'bhurji' => (const Color(0xFFF4CC55), const Color(0xFFD8301F)),
  'samosa' || 'vadapav' || 'jamun' => (const Color(0xFFD48A36), const Color(0xFF9A5520)),
  _ => (const Color(0xFFE59B3B), const Color(0xFFD8301F)),
};

/// The ring a pan stands on.
void paintBurner(Canvas canvas, Offset at, double w, KitchenLight light) => canvas
  ..drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromCenter(center: at + const Offset(0, -6.5), width: w * .62, height: 4),
      const Radius.circular(2),
    ),
    Paint()..color = light.on(const Color(0xFF2B2438)),
  )
  ..drawRect(
    Rect.fromCenter(center: at + Offset(-w * .22, -3), width: 4, height: 6),
    Paint()..color = light.on(const Color(0xFF2B2438)),
  )
  ..drawRect(
    Rect.fromCenter(center: at + Offset(w * .22, -3), width: 4, height: 6),
    Paint()..color = light.on(const Color(0xFF2B2438)),
  );

/// Gas flames under a pan. [heat] turns them up.
void paintFlames(Canvas canvas, Offset at, double w, double tall, double heat, double t) {
  if (heat < .03) return;
  const n = 7;
  final outer = Path(), inner = Path();
  for (var i = 0; i < n; i++) {
    final k = (i / (n - 1) - .5) * 2;
    final x = at.dx + k * w * .34;
    final h = tall * heat * (1.08 - .3 * k.abs() + .2 * math.sin(t * 11 + i * 2.3));
    final lick = math.sin(t * 9 + i * 1.3) * 2.2 + k * 5;
    void tongue(Path p, double s) => p
      ..moveTo(x - 5.4 * s, at.dy)
      ..quadraticBezierTo(x - 6.4 * s, at.dy - h * .5 * s, x + lick * s, at.dy - h * s)
      ..quadraticBezierTo(x + 6.4 * s, at.dy - h * .5 * s, x + 5.4 * s, at.dy)
      ..close();
    tongue(outer, 1);
    tongue(inner, .56);
  }
  canvas
    ..drawPath(outer, Paint()..color = const Color(0xFFF27A1E))
    ..drawPath(inner, Paint()..color = const Color(0xFFFFD65C));
}

/// One dish in its pan, standing on [at]. All from 0 to 1: [there] is how far the
/// pan has come in, [heat] how hard it cooks, and [knock] the jolt from a ticket
/// that was just dropped into it.
void paintVessel(
  Canvas canvas,
  String dishId,
  Offset at,
  double w,
  double h,
  KitchenLight light, {
  required double t,
  required double there,
  required double heat,
  required double knock,
  required bool done,
}) {
  final kind = vesselOf(dishId);
  final (food, bits) = foodOf(dishId);
  final cold = kind == Vessel.jug;
  if (!cold) paintFlames(canvas, at - const Offset(0, 5), w, h * .56, heat * there, t);
  // A busy pan is never still.
  final rattle = heat * (math.sin(t * 17) * .5 + math.sin(t * 29) * .4) * (done ? 1.5 : .9);
  canvas
    ..save()
    ..translate(at.dx + rattle * .7, at.dy - 10 - (1 - there) * 14 - math.sin(knock * math.pi) * 7)
    ..rotate(rattle * .012 + math.sin(knock * 13) * knock * .05)
    ..scale(there);
  final iron = Paint()..color = light.on(KitchenLight.pan),
      shine = Paint()..color = light.on(KitchenLight.panLight);
  final foodInk = Paint()..color = light.on(food), bitInk = Paint()..color = light.on(bits);
  switch (kind) {
    case Vessel.kadhai:
      if (heat > .4) _toss(canvas, w, h, t, [food, bits, const Color(0xFF5DAE4B)], light);
      final ear = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.4
        ..color = light.on(const Color(0xFF2B2438));
      canvas
        ..drawArc(
          Rect.fromCircle(center: Offset(-w * .48, -h * .8), radius: 6),
          1.2,
          4.2,
          false,
          ear,
        )
        ..drawArc(
          Rect.fromCircle(center: Offset(w * .48, -h * .8), radius: 6),
          -2.3,
          4.2,
          false,
          ear,
        )
        ..drawOval(
          Rect.fromCenter(center: Offset(0, -h * .92), width: w * .78, height: h * .34),
          foodInk,
        )
        ..drawPath(
          Path()
            ..moveTo(-w * .46, -h * .9)
            ..cubicTo(-w * .42, -h * .05, -w * .2, 0, 0, 0)
            ..cubicTo(w * .2, 0, w * .42, -h * .05, w * .46, -h * .9)
            ..close(),
          iron,
        )
        ..drawPath(
          Path()
            ..moveTo(-w * .37, -h * .72)
            ..quadraticBezierTo(-w * .32, -h * .2, -w * .14, -h * .13),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..strokeCap = StrokeCap.round
            ..color = shine.color,
        )
        ..drawRRect(
          RRect.fromLTRBR(-w * .48, -h * .98, w * .48, -h * .84, const Radius.circular(3)),
          shine,
        );
    case Vessel.tawa:
      final flip = heat > .4 ? math.max(0.0, math.sin(t * 1.6)) : 0.0;
      final lift = flip * h * .75;
      canvas
        ..drawRRect(
          RRect.fromLTRBR(w * .3, -h * .34, w * .72, -h * .2, const Radius.circular(3)),
          Paint()..color = light.on(const Color(0xFF2B2438)),
        )
        ..drawRRect(
          RRect.fromLTRBAndCorners(
            -w * .44,
            -h * .3,
            w * .44,
            0,
            bottomLeft: const Radius.circular(12),
            bottomRight: const Radius.circular(12),
            topLeft: const Radius.circular(3),
            topRight: const Radius.circular(3),
          ),
          iron,
        )
        ..drawRRect(
          RRect.fromLTRBR(-w * .46, -h * .36, w * .46, -h * .24, const Radius.circular(3)),
          shine,
        )
        ..save()
        ..translate(0, -h * .38 - lift)
        ..rotate(math.sin(flip * math.pi) * .3);
      final half = w * .34, thick = h * .24;
      canvas
        ..drawRRect(RRect.fromLTRBR(-half, -thick, half, 0, Radius.circular(thick * .6)), foodInk)
        ..drawRRect(
          RRect.fromLTRBR(-half * .92, -thick * .42, half * .92, 0, Radius.circular(thick * .4)),
          Paint()..color = bitInk.color.withValues(alpha: .55),
        );
      for (final x in const [-.6, -.18, .3, .68]) {
        canvas.drawCircle(Offset(half * x, -thick * .62), 1.9, bitInk);
      }
      canvas.restore();
    case Vessel.pot:
      final boil = heat * (1.2 + math.sin(t * 6) * .8);
      canvas
        ..drawRRect(
          RRect.fromLTRBR(w * .3, -h * .74, w * .66, -h * .6, const Radius.circular(3)),
          Paint()..color = light.on(const Color(0xFF2B2438)),
        )
        ..drawOval(
          Rect.fromCenter(center: Offset(0, -h * .92 - boil), width: w * .62, height: h * .34),
          foodInk,
        );
      for (var i = 0; i < 5; i++) {
        final life = (t * 1.3 + i * .21) % 1;
        canvas.drawCircle(
          Offset((i - 2) * w * .11, -h * 1.02 - boil - life * 3 * heat),
          (1 - life) * 3 * heat + 1,
          bitInk,
        );
      }
      final side = Rect.fromLTRB(-w * .34, -h * .92, w * .34, 0);
      canvas
        ..drawRRect(
          RRect.fromRectAndCorners(
            side,
            bottomLeft: const Radius.circular(8),
            bottomRight: const Radius.circular(8),
          ),
          Paint()..color = light.on(KitchenLight.steelMid),
        )
        ..drawRect(
          Rect.fromLTRB(-w * .27, -h * .78, -w * .2, -h * .14),
          Paint()..color = light.on(KitchenLight.steelShine),
        )
        ..drawRRect(
          RRect.fromRectAndCorners(
            Rect.fromLTRB(w * .12, -h * .92, w * .34, 0),
            bottomRight: const Radius.circular(8),
          ),
          Paint()..color = light.on(KitchenLight.steelDeep).withValues(alpha: .5),
        )
        ..drawRRect(
          RRect.fromLTRBR(-w * .37, -h, w * .37, -h * .87, const Radius.circular(3)),
          Paint()..color = light.on(KitchenLight.steel),
        );
    case Vessel.jug:
      final stir = math.sin(t * 5) * heat;
      canvas
        ..drawLine(
          Offset(stir * w * .1 + w * .1, -h * 1.5),
          Offset(-stir * w * .1, -h * .2),
          Paint()
            ..strokeWidth = 3.4
            ..strokeCap = StrokeCap.round
            ..color = light.on(KitchenLight.steelDeep),
        )
        ..drawPath(
          _glass(w, h, 1.18),
          Paint()..color = light.on(const Color(0xFFE6F1F0)).withValues(alpha: .55),
        )
        ..drawPath(_glass(w * .94, h, .86), foodInk);
      for (var i = 0; i < 4; i++) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset((i - 1.5) * w * .1 + stir * 2, -h * (.62 - i % 2 * .2)),
              width: 6,
              height: 6,
            ),
            const Radius.circular(1.5),
          ),
          Paint()..color = bitInk.color.withValues(alpha: .8),
        );
      }
  }
  canvas.restore();
}

Path _glass(double w, double h, double tall) => Path()
  ..moveTo(-w * .25, -h * tall)
  ..lineTo(w * .25, -h * tall)
  ..lineTo(w * .2, 0)
  ..lineTo(-w * .2, 0)
  ..close();

/// Pieces of food that are tossed out of the pan and caught again.
void _toss(Canvas canvas, double w, double h, double t, List<Color> colors, KitchenLight light) {
  for (var i = 0; i < 8; i++) {
    final life = (t * .95 + i * .137) % 1;
    final x = (i - 3.5) * w * .075 + (i.isEven ? 6 : -6) * life;
    final y = -h * .8 - math.sin(life * math.pi) * h * (.55 + i % 4 * .2);
    canvas
      ..save()
      ..translate(x, y)
      ..rotate(life * 7 + i)
      ..drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTRB(-3.6, -2.7, 3.6, 2.7),
          const Radius.circular(2),
        ),
        Paint()..color = light.on(colors[i % colors.length]),
      )
      ..restore();
  }
}

/// Two or three curls of steam that rise and thin out. [much] from 0 to 1.
void paintCurls(
  Canvas canvas,
  Offset from,
  double t,
  double tall,
  double much, {
  double alpha = .5,
}) {
  if (much < .04) return;
  final p = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;
  for (var i = 0; i < 3; i++) {
    final life = (t * .33 + i / 3) % 1;
    final y = from.dy - life * tall * .75;
    final x = from.dx + (i - 1) * 9;
    final sway = math.sin(t * 1.5 + i * 2) * 4;
    final rise = tall * .34;
    canvas.drawPath(
      Path()
        ..moveTo(x, y)
        ..cubicTo(
          x + 6 + sway,
          y - rise * .3,
          x - 6 + sway,
          y - rise * .7,
          x + sway * 1.3,
          y - rise,
        ),
      p
        ..strokeWidth = 4 - life * 2
        ..color = Colors.white.withValues(alpha: alpha * math.sin(life * math.pi) * much),
    );
  }
}

/// The brass bell on the counter. [rang] is seconds since it was struck.
void paintBell(Canvas canvas, Offset foot, double rang, KitchenLight light, {double size = 1}) {
  final hit = (rang / 1.5).clamp(0.0, 1.0);
  if (hit < 1) {
    final wave = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 3; i++) {
      final life = (hit * 2 - i * .28).clamp(0.0, 1.0);
      if (life <= 0 || life >= 1) continue;
      final r = 20 + life * 44;
      wave
        ..strokeWidth = 4 - life * 2
        ..color = const Color(0xFFFFE08A).withValues(alpha: 1 - life);
      for (final a in const [-2.75, -1.95, -1.05]) {
        canvas.drawArc(
          Rect.fromCircle(center: foot - Offset(0, 12 * size), radius: r),
          a,
          .56,
          false,
          wave,
        );
      }
    }
  }
  final shake = hit < 1 ? math.sin(hit * 70) * (1 - hit) * 2.6 : 0.0;
  canvas
    ..drawOval(
      Rect.fromCenter(center: foot + const Offset(1, 1), width: 44 * size, height: 9 * size),
      Paint()..color = const Color(0x33120D24),
    )
    ..save()
    ..translate(foot.dx + shake, foot.dy)
    ..scale(size)
    ..drawRRect(
      RRect.fromLTRBR(-20, -5, 20, 0, const Radius.circular(2.5)),
      Paint()..color = light.on(KitchenLight.iron),
    )
    ..drawPath(
      Path()
        ..moveTo(-17, -5)
        ..cubicTo(-17, -25, 17, -25, 17, -5)
        ..close(),
      Paint()..color = light.on(KitchenLight.brass),
    )
    ..drawPath(
      Path()
        ..moveTo(5, -19)
        ..cubicTo(13, -17, 17, -12, 17, -5)
        ..lineTo(7, -5)
        ..quadraticBezierTo(10, -12, 5, -19)
        ..close(),
      Paint()..color = light.on(KitchenLight.brassDeep),
    )
    ..drawRRect(
      RRect.fromLTRBR(-2.8, -25.5 + (hit < .06 ? 3.5 : 0), 2.8, -18, const Radius.circular(2)),
      Paint()..color = light.on(KitchenLight.brassDeep),
    )
    ..drawCircle(const Offset(-7, -14), 2.6, Paint()..color = light.on(const Color(0xFFFFE9A8)))
    ..restore();
}

/// The spike by the bell with the stubs of today's orders. The pile grows with
/// [served], one stub for every four, up to sixteen.
void paintSpike(Canvas canvas, Offset foot, int served, KitchenLight light, {double size = 1}) {
  final n = math.min(16, (served / 4).ceil());
  canvas
    ..drawOval(
      Rect.fromCenter(center: foot + const Offset(1, 1), width: 30 * size, height: 7 * size),
      Paint()..color = const Color(0x33120D24),
    )
    ..save()
    ..translate(foot.dx, foot.dy)
    ..scale(size)
    ..drawRRect(
      RRect.fromLTRBR(-13, -4, 13, 0, const Radius.circular(2)),
      Paint()..color = light.on(const Color(0xFFBE7A4B)),
    );
  for (var i = 0; i < n; i++) {
    final shade = Color.lerp(Paper.pink.day, const Color(0xFFB8718A), i.isEven ? 0 : .34)!;
    canvas
      ..save()
      ..translate(((i * 7) % 5 - 2) * .8, -5.0 - i * 1.7)
      ..rotate(((i * 5) % 7 - 3) * .035)
      ..drawRect(const Rect.fromLTRB(-10, -1.7, 10, .8), Paint()..color = light.on(shade))
      ..restore();
  }
  canvas
    ..drawLine(
      Offset(0, -5.0 - n * 1.7),
      const Offset(0, -40),
      Paint()
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round
        ..color = light.on(KitchenLight.steelDeep),
    )
    ..restore();
}
