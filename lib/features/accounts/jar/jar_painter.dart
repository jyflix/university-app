import 'dart:math' as math;
import 'dart:ui' as ui;

import '../../../core/core.dart';
import 'jar_plan.dart';
import 'liquid.dart';

const _gold = Color(0xFFFFC22E), _goldTop = Color(0xFFFFE07A), _goldDeep = Color(0xFFE08410);

/// The glass jar with the fees of this term in it.
class JarPainter extends CustomPainter {
  JarPainter(this.liquid, this.plan, this.light, this.time, {required this.words})
    : super(repaint: Listenable.merge([liquid, time]));
  final Liquid liquid;
  final JarPlan plan;
  final OfficeLight light;
  final ValueNotifier<double> time;

  /// The marks on the glass.
  final JarWords words;

  @override
  void paint(Canvas canvas, Size size) {
    final t = time.value;
    final foot = plan.foot + Offset(liquid.shift, 0);
    _glow(canvas, foot, t);
    // It tips over the edge it leans on.
    final heel = Offset(liquid.tilt.sign * plan.wide * .4, 0);
    canvas
      ..save()
      ..translate(foot.dx + heel.dx, foot.dy)
      ..rotate(liquid.tilt)
      ..translate(-heel.dx, 0);
    _back(canvas);
    canvas
      ..save()
      ..clipPath(plan.inside);
    _liquid(canvas, t);
    canvas.restore();
    _marks(canvas);
    _front(canvas);
    canvas.restore();
    _drops(canvas);
  }

  /// Sun through the liquid throws gold on the wood.
  void _glow(Canvas canvas, Offset foot, double t) {
    final w = plan.wide,
        sway = math.sin(t * 1.3) * 3 + liquid.shift * .1 + math.sin(t * 9) * liquid.stir * 5;
    canvas.drawOval(
      Rect.fromCenter(center: foot + const Offset(0, 1), width: w * 1.02, height: 13),
      Paint()..color = const Color(0xFF2A0F1E).withValues(alpha: .4),
    );
    final gold = Paint()..color = const Color(0xFFFFD257).withValues(alpha: light.dark ? .24 : .42);
    canvas
      ..drawPath(
        Path()
          ..moveTo(foot.dx + w * .2, foot.dy - 5)
          ..quadraticBezierTo(
            foot.dx + w * .72 + sway,
            foot.dy - 11,
            foot.dx + w * .98 + sway,
            foot.dy + 2,
          )
          ..quadraticBezierTo(
            foot.dx + w * .66 + sway,
            foot.dy + 14,
            foot.dx + w * .16,
            foot.dy + 7,
          )
          ..close(),
        gold,
      )
      ..drawPath(
        Path()
          ..moveTo(foot.dx + w * .4, foot.dy - 1)
          ..quadraticBezierTo(
            foot.dx + w * .66 - sway,
            foot.dy - 6,
            foot.dx + w * .84 - sway,
            foot.dy + 1,
          )
          ..quadraticBezierTo(foot.dx + w * .62 - sway, foot.dy + 6, foot.dx + w * .4, foot.dy + 3)
          ..close(),
        Paint()..color = const Color(0xFFFFF0A8).withValues(alpha: light.dark ? .24 : .5),
      );
  }

  void _back(Canvas canvas) {
    canvas
      ..drawPath(
        plan.glass,
        Paint()..color = const Color(0xFFE9F4FF).withValues(alpha: light.dark ? .13 : .24),
      )
      ..drawOval(
        Rect.fromCenter(center: Offset(0, plan.mouth), width: plan.neck * 2, height: 9),
        Paint()..color = const Color(0xFF2A0F1E).withValues(alpha: .18),
      );
    for (final c in liquid.coins) {
      if (!c.wet) _coin(canvas, c);
    }
  }

  void _liquid(Canvas canvas, double t) {
    final half = plan.wide / 2, top = liquid.surface;
    const n = Liquid.columns;
    double x(int i) => (i / (n - 1) * 2 - 1) * half;
    // Never quite still.
    double y(int i) => top - liquid.heights[i] + math.sin(i * .34 + t * 1.5) * .9;

    Path body(double lift, double sag) {
      final p = Path()..moveTo(-half, 12);
      for (var i = 0; i < n; i++) {
        final u = i / (n - 1) * 2 - 1;
        p.lineTo(x(i), y(i) + lift + sag * (1 - u * u));
      }
      return p
        ..lineTo(half, 12)
        ..close();
    }

    // The far rim of the surface, then the body up to the near rim.
    canvas
      ..drawPath(body(0, -6.5), Paint()..color = light.on(_goldTop))
      ..drawPath(
        body(0, 5),
        Paint()
          ..shader = ui.Gradient.linear(
            Offset(0, top - 10),
            Offset(0, plan.floor),
            [light.on(_gold), light.on(const Color(0xFFF7A81B)), light.on(_goldDeep)],
            const [0, .5, 1],
          ),
      );
    // Glass bends the light at the sides.
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = plan.wide * .13
      ..color = light.on(const Color(0xFFC96A08)).withValues(alpha: .42);
    canvas
      ..save()
      ..clipPath(body(0, 5))
      ..drawPath(plan.inside, edge)
      ..drawPath(
        Path()
          ..moveTo(-half * .66, top)
          ..lineTo(-half * .4, top)
          ..lineTo(-half * .46, 0)
          ..lineTo(-half * .72, 0)
          ..close(),
        Paint()..color = const Color(0xFFFFE795).withValues(alpha: .34),
      );
    _bubbles(canvas, t, top);
    canvas.restore();
    for (final c in liquid.coins) {
      if (c.wet) _coin(canvas, c);
    }
    // A thin bright line where the surface meets the glass.
    final rim = Path();
    for (var i = 0; i < n; i++) {
      final u = i / (n - 1) * 2 - 1, at = Offset(x(i), y(i) + 5 * (1 - u * u));
      i == 0 ? rim.moveTo(at.dx, at.dy) : rim.lineTo(at.dx, at.dy);
    }
    canvas.drawPath(
      rim,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..color = const Color(0xFFFFF6CF).withValues(alpha: light.dark ? .6 : .9),
    );
  }

  void _bubbles(Canvas canvas, double t, double top) {
    final n = 9 + (liquid.stir * 22).round();
    final fill = Paint()..color = const Color(0xFFFFF1B0).withValues(alpha: .55);
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..color = const Color(0xFFFFF7D6).withValues(alpha: .85);
    for (var i = 0; i < n; i++) {
      final d = Dice(i * 37 + 5);
      final up = (t * (.06 + d.unit() * .08) + d.unit()) % 1;
      final x = (d.unit() * 2 - 1) * plan.wide * .4 + math.sin(t * 1.7 + i) * 3;
      final at = Offset(x, plan.floor + (top - plan.floor) * up + 3), r = 1 + d.unit() * 2.2;
      canvas.drawCircle(at, r, fill);
      if (r > 2) canvas.drawCircle(at, r + .8, ring);
    }
  }

  void _coin(Canvas canvas, Coin c) {
    final r = plan.wide * .085, face = c.lies ? .36 : math.cos(c.turn).abs() * .88 + .12;
    canvas
      ..save()
      ..translate(c.x, c.y)
      ..rotate(c.lies ? (c.slot % 3 - 1) * .09 : .25)
      ..drawOval(
        Rect.fromCenter(
          center: Offset(0, 1.8 + (1 - face) * 1.4),
          width: r * 2,
          height: r * 2 * face + 1,
        ),
        Paint()..color = light.on(const Color(0xFF9A5B0B)),
      )
      ..drawOval(
        Rect.fromCenter(center: Offset.zero, width: r * 2, height: r * 2 * face),
        Paint()..color = light.on(const Color(0xFFFFD75E)),
      )
      ..drawOval(
        Rect.fromCenter(center: Offset.zero, width: r * 1.35, height: r * 1.35 * face),
        Paint()..color = light.on(const Color(0xFFE79E1C)),
      )
      ..restore();
  }

  void _marks(Canvas canvas) {
    final right = plan.wide / 2;
    final p = Paint()
      ..color = light.cream.withValues(alpha: .92)
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;
    for (var i = 1; i <= 12; i++) {
      final y = plan.floor - plan.full * i / 12;
      canvas.drawLine(
        Offset(right - 5, y),
        Offset(right - (i == 12 ? 22 : (i % 3 == 0 ? 15 : 10)), y),
        p,
      );
    }
    // On a small jar only the amount fits beside the line.
    final (line, shade) = words.full.width > plan.wide * .7
        ? (words.amount, words.amountShade)
        : (words.full, words.fullShade);
    final at = Offset(right - 27 - line.width, plan.floor - plan.full - line.height / 2);
    shade.paint(canvas, at);
    line.paint(canvas, at);
  }

  void _front(Canvas canvas) {
    final w = plan.wide, h = plan.tall, n = plan.neck;
    final shine = Paint()..color = const Color(0xFFFFFFFF).withValues(alpha: light.dark ? .26 : .5);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeJoin = StrokeJoin.round
      ..color = const Color(0xFFFFFFFF).withValues(alpha: light.dark ? .3 : .55);
    canvas
      ..drawPath(plan.glass, line)
      ..drawRRect(
        RRect.fromLTRBR(
          -w * .435,
          plan.shoulder + h * .1,
          -w * .385,
          -h * .2,
          Radius.circular(w * .03),
        ),
        shine,
      )
      ..drawRRect(
        RRect.fromLTRBR(-w * .435, -h * .165, -w * .385, -h * .115, Radius.circular(w * .03)),
        shine,
      )
      ..drawRRect(
        RRect.fromLTRBR(
          n * .5,
          plan.mouth + h * .035,
          n * .68,
          plan.mouth + h * .075,
          const Radius.circular(3),
        ),
        shine,
      );
    // A brass ring round the lip.
    final lip = RRect.fromLTRBR(
      -n - 4,
      plan.mouth - h * .035,
      n + 4,
      plan.mouth + h * .012,
      const Radius.circular(4),
    );
    canvas
      ..drawRRect(lip, Paint()..color = light.brass)
      ..drawRRect(
        RRect.fromLTRBR(
          -n - 4,
          plan.mouth - h * .035 + lip.height * .58,
          n + 4,
          plan.mouth + h * .012,
          const Radius.circular(4),
        ),
        Paint()..color = light.brassDark,
      )
      ..drawRRect(
        RRect.fromLTRBR(
          -n + 2,
          plan.mouth - h * .024,
          -n * .3,
          plan.mouth - h * .013,
          const Radius.circular(2),
        ),
        Paint()..color = const Color(0xFFFFF1BE).withValues(alpha: .8),
      );
    _tag(canvas);
  }

  /// How full it is, on a paper tag tied to the end of the lip. It hangs beside
  /// the neck, clear of the writing on the glass, and swings after the jar.
  void _tag(Canvas canvas) {
    final text = words.share, scale = (plan.tall / 190).clamp(.8, 1.0);
    const string = 9.0;
    final box = Rect.fromLTWH(-text.width / 2 - 9, string, text.width + 18, text.height + 8);
    canvas
      ..save()
      ..translate(-plan.neck - 3, plan.mouth + plan.tall * .004)
      ..rotate(
        (.06 -
                liquid.tilt * 1.4 +
                math.sin(time.value * 1.1) * .03 -
                (liquid.heights.last - liquid.heights.first) / plan.wide * .35)
            .clamp(-.6, .6),
      )
      ..scale(scale)
      ..drawRRect(
        RRect.fromRectAndRadius(box.shift(const Offset(1.2, 2.4)), const Radius.circular(4)),
        Paint()..color = const Color(0xFF2A0F1E).withValues(alpha: .28),
      )
      ..drawRRect(
        RRect.fromRectAndRadius(box, const Radius.circular(4)),
        Paint()..color = light.on(Paper.sky.day),
      )
      ..drawCircle(
        const Offset(0, string + 4),
        1.7,
        Paint()..color = light.on(const Color(0xFF6D7FA8)),
      )
      ..drawLine(
        Offset.zero,
        const Offset(0, string + 4),
        Paint()
          ..strokeWidth = 1.4
          ..color = light.cream,
      );
    text.paint(canvas, Offset(-text.width / 2, string + 5));
    canvas.restore();
  }

  void _drops(Canvas canvas) {
    for (final d in liquid.drops) {
      final since = d.spilt;
      if (since == null) {
        canvas
          ..drawCircle(d.at, d.r, Paint()..color = light.on(_gold))
          ..drawCircle(
            d.at - Offset(d.r * .3, d.r * .3),
            d.r * .35,
            Paint()..color = const Color(0xFFFFF6CF),
          );
      } else if (since < 1.5) {
        final spread = 1 + (1 - math.exp(-since * 14)) * 1.6;
        canvas.drawOval(
          Rect.fromCenter(center: d.at, width: d.r * 3 * spread, height: d.r * spread),
          Paint()..color = light.on(_gold).withValues(alpha: (1 - since / 1.5) * .9),
        );
      }
    }
  }

  @override
  bool shouldRepaint(JarPainter old) =>
      old.plan != plan || old.light != light || old.words != words || old.liquid != liquid;
}

/// The writing on the glass and on its tag, laid out once.
class JarWords {
  JarWords({
    required String amount,
    required String share,
    required Color ink,
    required Color shade,
  }) : full = _lay('$amount billed', _glass.tint(ink)),
       fullShade = _lay('$amount billed', _around(shade)),
       amount = _lay(amount, _glass.tint(ink)),
       amountShade = _lay(amount, _around(shade)),
       share = _lay(share, T.figure.size(18).tint(Hues.slipInk));

  /// The sum of all bills, with the word "billed" and without it. A small jar has
  /// room only for the second.
  final TextPainter full, amount;

  /// The same words with a dark edge, for when the bright window is behind.
  final TextPainter fullShade, amountShade;
  final TextPainter share;

  static TextStyle get _glass => T.figureSmall.size(14.5).weight(700);
  static TextStyle _around(Color shade) => _glass.copyWith(
    foreground: Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.4
      ..strokeJoin = StrokeJoin.round
      ..color = shade,
  );

  static TextPainter _lay(String text, TextStyle style) => TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
  )..layout();

  void dispose() {
    for (final w in [full, fullShade, amount, amountShade, share]) {
      w.dispose();
    }
  }
}
