import 'dart:math' as math;

import '../../../core/core.dart';
import '../kitchen/kitchen_life_painter.dart' show PlateSheet;
import '../kitchen/kitchen_light.dart';
import '../kitchen/ticket_art.dart';

/// Where things stand on the counter at the end of the day.
class TillLayout {
  TillLayout(this.size, this.clear, this.n);
  final Size size;

  /// Where the headline ends, in pixels from the top.
  final double clear;

  /// How many stacks of plates.
  final int n;

  double get counter => size.height - 46;
  double get _room => counter - clear;
  Rect get till {
    final w = math.min(size.width * .37, _room * .82);
    return Rect.fromLTWH(12, counter - w * .92, w, w * .92);
  }

  double get _left => till.right + 14;
  double get pitch => n == 0 ? 0 : (size.width - _left - 6) / n;
  double get plate => math.min(pitch * .435, _room * .15).clamp(8, 30);
  double stack(int i) => _left + pitch * (i + .5);

  /// The tallest a stack may get. The dish on top of it and the number above
  /// that still fit under the headline.
  double get most => math.max(12, _room - plate * 2 - (festive ? 62 : 30));

  /// Whether there is enough wall for a garland.
  bool get festive => _room > 170;

  /// Whether there is room for a clock beside the headline.
  bool get roomy => size.height > 420;
}

/// The counter with the till on the left and what sold best beside it: one
/// plate on the stack for every portion.
class TillPainter extends CustomPainter {
  TillPainter({
    required this.layout,
    required this.light,
    required this.sold,
    required this.takings,
    required this.picked,
    required this.grow,
    required this.wobble,
    required this.drawer,
    required this.ink,
    required this.plates,
    required this.time,
  }) : super(repaint: Listenable.merge([grow, wobble, drawer, time]));
  final TillLayout layout;
  final KitchenLight light;
  final List<(Dish, int)> sold;
  final String takings;
  final int picked;

  /// How far the stacks have built up, 0 to 1.
  final Animation<double> grow;

  /// Seconds since the picked stack was touched.
  final ValueNotifier<double> wobble;

  /// How far the drawer of the till is out, 0 to 1.
  final Animation<double> drawer;
  final TicketInk ink;
  final PlateSheet plates;
  final ValueNotifier<double> time;

  Color _wall(Color c) => light.dark ? Color.lerp(c, const Color(0xFF1C1230), .72)! : light.on(c);

  @override
  void paint(Canvas canvas, Size size) {
    final l = layout, t = time.value;
    canvas.drawRect(Offset.zero & size, Paint()..color = _wall(const Color(0xFFF9B49B)));
    // The lower half of the wall is painted darker, against greasy elbows.
    final dado = l.counter - (l.counter - l.clear) * .36;
    canvas
      ..drawRect(
        Rect.fromLTRB(0, dado, size.width, size.height),
        Paint()..color = _wall(const Color(0xFFE9846F)),
      )
      ..drawRect(
        Rect.fromLTRB(0, dado - 5, size.width, dado),
        Paint()..color = _wall(const Color(0xFFFFDFC4)),
      );
    if (l.roomy) _clock(canvas, Offset(size.width - 46, l.clear - 36), 25);
    if (l.festive) _garland(canvas, size, t);
    for (final (i, s) in sold.indexed) {
      _stack(canvas, i, s.$1.id, s.$2);
    }
    _counter(canvas, size);
    _till(canvas);
  }

  void _clock(Canvas canvas, Offset c, double r) {
    canvas
      ..drawCircle(c + const Offset(2, 4), r, Paint()..color = const Color(0x2E120D24))
      ..drawCircle(c, r, Paint()..color = light.on(KitchenLight.tile))
      ..drawCircle(c, r - 4, Paint()..color = light.on(KitchenLight.cream));
    final hand = Paint()
      ..strokeCap = StrokeCap.round
      ..color = light.on(Hues.slipInk);
    for (var i = 0; i < 12; i += 3) {
      final a = i * math.pi / 6;
      canvas.drawCircle(c + Offset(math.sin(a), -math.cos(a)) * (r - 8), 1.5, hand);
    }
    void point(double turn, double long, double wide) => canvas.drawLine(
      c,
      c + Offset(math.sin(turn * 2 * math.pi), -math.cos(turn * 2 * math.pi)) * long,
      hand..strokeWidth = wide,
    );
    point(light.hour / 12, r * .42, 3.4);
    point(light.hour % 1, r * .6, 2.4);
    canvas.drawCircle(c, 2.6, Paint()..color = light.on(const Color(0xFFD8301F)));
  }

  /// Marigolds on a string with mango leaves, as over every counter that opens
  /// with a prayer.
  void _garland(Canvas canvas, Size size, double t) {
    final y = layout.clear + 12;
    const swags = 3;
    final wide = (size.width + 20) / swags;
    final deep = Paint()..color = light.on(const Color(0xFFE0641A)),
        bright = Paint()..color = light.on(const Color(0xFFFFB21E)),
        leaf = Paint()..color = light.on(const Color(0xFF3F8A52));
    for (var s = 0; s < swags; s++) {
      final x = -10 + s * wide;
      const n = 13;
      for (var i = 0; i <= n; i++) {
        final k = i / n;
        final sag = math.sin(k * math.pi) * (17 + math.sin(t * .9 + s) * 1.4);
        final c = Offset(x + wide * k + math.sin(t * .9 + s) * sag * .05, y + sag);
        canvas
          ..drawCircle(c, 6.4, i.isEven ? deep : bright)
          ..drawCircle(c, 3, i.isEven ? bright : deep);
      }
      if (s == 0) continue;
      canvas
        ..save()
        ..translate(x, y)
        ..rotate(math.sin(t * .8 + s) * .05);
      for (final a in const [-.42, 0.0, .42]) {
        canvas
          ..save()
          ..rotate(a)
          ..drawPath(
            Path()
              ..moveTo(0, 2)
              ..quadraticBezierTo(8, 14, 0, 30)
              ..quadraticBezierTo(-8, 14, 0, 2)
              ..close(),
            leaf,
          )
          ..restore();
      }
      canvas
        ..drawCircle(const Offset(0, 1), 8.4, deep)
        ..drawCircle(const Offset(0, 1), 4.4, bright)
        ..restore();
    }
  }

  void _stack(Canvas canvas, int i, String dish, int count) {
    final l = layout;
    final most = sold.first.$2;
    // Plates keep their thickness until there are too many of them.
    final thick = math.min(9.0, l.most / most);
    final own = Curves.easeOut.transform(((grow.value - i * .1) / .7).clamp(0, 1));
    final n = (count * own).round();
    final on = i == picked;
    final sway = on && wobble.value < 1.6
        ? math.sin(wobble.value * 15) * math.pow(1 - wobble.value / 1.6, 2) * .05
        : 0.0;
    final r = l.plate, x = l.stack(i);
    var at = Offset(x, l.counter + 3);
    canvas.drawOval(
      Rect.fromCenter(center: at + const Offset(2, 1), width: r * 2.1, height: 9),
      Paint()..color = const Color(0x38120D24),
    );
    final rim = Paint()..color = light.on(KitchenLight.steel),
        under = Paint()..color = light.on(KitchenLight.steelDeep),
        shine = Paint()..color = light.on(KitchenLight.steelShine);
    for (var p = 0; p < n; p++) {
      final shift = sway * p * p * thick * .5 + (p * 7 % 5 - 2) * .35;
      at = Offset(x + shift, l.counter + 1 - (p + 1) * thick);
      final h = math.max(1.6, thick * .62);
      canvas
        ..drawRRect(
          RRect.fromRectAndCorners(
            Rect.fromLTRB(at.dx - r * .62, at.dy + h * .5, at.dx + r * .62, at.dy + thick),
            bottomLeft: Radius.circular(thick * .5),
            bottomRight: Radius.circular(thick * .5),
          ),
          under,
        )
        ..drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTRB(at.dx - r, at.dy, at.dx + r, at.dy + h),
            Radius.circular(h),
          ),
          rim,
        )
        ..drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTRB(at.dx - r * .82, at.dy, at.dx + r * .1, at.dy + h * .4),
            Radius.circular(h),
          ),
          shine,
        );
    }
    final top = at - Offset(0, r * .86);
    canvas
      ..save()
      ..translate(top.dx, top.dy)
      ..rotate(sway * 3)
      ..scale(r / 50)
      ..drawPicture(plates.of(dish))
      ..restore();
    final words = ink.of(
      '$n',
      T.figureLarge
          .size(on ? 30 : 23)
          .tint(light.dark ? KitchenLight.cream.withValues(alpha: on ? 1 : .8) : Hues.slipInk),
    );
    words.paint(canvas, Offset(top.dx - words.width / 2, top.dy - r - words.height - 2));
  }

  void _counter(Canvas canvas, Size s) {
    final y = layout.counter;
    canvas
      ..drawRect(
        Rect.fromLTRB(0, y + 14, s.width, s.height),
        Paint()..color = light.on(const Color(0xFF8E4A32)),
      )
      ..drawRect(
        Rect.fromLTRB(0, y + 12, s.width, y + 19),
        Paint()..color = const Color(0x40120D24),
      )
      ..drawRect(
        Rect.fromLTRB(0, y + 1, s.width, y + 14),
        Paint()..color = light.on(const Color(0xFFC97A4A)),
      )
      ..drawRect(
        Rect.fromLTRB(0, y + 1, s.width, y + 4),
        Paint()..color = light.on(const Color(0xFFE09A66)),
      );
    final slat = Paint()
      ..strokeWidth = 1.6
      ..color = light.on(const Color(0xFF743A27));
    for (var x = 28.0; x < s.width; x += 46) {
      canvas.drawLine(Offset(x, y + 19), Offset(x, s.height), slat);
    }
  }

  /// An old till in teal enamel. What came in today stands in its window.
  void _till(Canvas canvas) {
    final r = layout.till, u = r.width / 130;
    final body = Paint()..color = light.on(KitchenLight.tile),
        deep = Paint()..color = light.on(const Color(0xFF1F5F5B)),
        brass = Paint()..color = light.on(KitchenLight.brass),
        brassDeep = Paint()..color = light.on(KitchenLight.brassDeep);
    canvas
      ..drawOval(
        Rect.fromCenter(
          center: Offset(r.center.dx + 3, r.bottom + 4),
          width: r.width * 1.06,
          height: 11,
        ),
        Paint()..color = const Color(0x38120D24),
      )
      ..save()
      ..translate(r.left, r.bottom + 3)
      ..scale(u);
    // From here on the till is drawn 130 wide, with its foot on y = 0.
    final out = drawer.value;
    canvas
      ..drawPath(
        Path()
          ..moveTo(12, -30)
          ..lineTo(26, -84)
          ..lineTo(104, -84)
          ..lineTo(118, -30)
          ..close(),
        body,
      )
      ..drawPath(
        Path()
          ..moveTo(104, -84)
          ..lineTo(118, -30)
          ..lineTo(100, -30)
          ..lineTo(92, -84)
          ..close(),
        deep,
      );
    // Keys, three rows.
    for (var row = 0; row < 3; row++) {
      for (var k = 0; k < 5; k++) {
        final c = Offset(33 + k * 12.6 - row * 1.8 + row * k * .9, -70 + row * 14.0);
        canvas
          ..drawCircle(c + const Offset(0, 1.6), 4.7, deep)
          ..drawCircle(
            c,
            4.4,
            row == 2 && k == 4
                ? (Paint()..color = light.on(const Color(0xFFD8301F)))
                : (Paint()..color = light.on(KitchenLight.cream)),
          );
      }
    }
    // The window on top.
    final head = RRect.fromLTRBR(6, -120, 124, -84, const Radius.circular(9));
    canvas
      ..drawRRect(head, brass)
      ..drawRRect(RRect.fromLTRBR(6, -92, 124, -84, const Radius.circular(5)), brassDeep)
      ..drawRRect(
        RRect.fromLTRBR(13, -114, 117, -91, const Radius.circular(5)),
        Paint()..color = const Color(0xFF241C30),
      );
    final words = ink.of(takings, T.figure.size(22).tint(const Color(0xFFFFE08A)));
    final fit = math.min(1.0, 96 / words.width);
    canvas
      ..save()
      ..translate(65, -102.5)
      ..scale(fit);
    words.paint(canvas, Offset(-words.width / 2, -words.height / 2));
    canvas
      ..restore()
      // The box with the drawer.
      ..drawRRect(RRect.fromLTRBR(2, -32, 128, 0, const Radius.circular(5)), deep)
      ..drawRRect(RRect.fromLTRBR(2, -32, 128, -27, const Radius.circular(3)), brass);
    if (out > .01) {
      canvas.drawRect(
        Rect.fromLTRB(8, -25, 122, -25 + 10 * out),
        Paint()..color = const Color(0xFF1A1420),
      );
      const coins = [
        Color(0xFFF2B93B),
        Color(0xFFDDE3EA),
        Color(0xFFC98A4B),
        Color(0xFFF2B93B),
        Color(0xFFDDE3EA),
      ];
      for (var i = 0; i < 10; i++) {
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(17 + i * 10.6, -24 + 9 * out - (i % 3) * 1.2),
            width: 11,
            height: 5.5 * out,
          ),
          Paint()..color = light.on(coins[i % 5]),
        );
      }
    }
    final front = Rect.fromLTRB(8 - out * 4, -25 + 9 * out, 122 + out * 4, -4 + 13 * out);
    canvas
      ..drawRRect(RRect.fromRectAndRadius(front, const Radius.circular(3)), body)
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: front.center, width: 30, height: 6),
          const Radius.circular(3),
        ),
        brass,
      );
    // The crank.
    canvas
      ..drawLine(
        const Offset(120, -50),
        Offset(134, -58 + out * 12),
        Paint()
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round
          ..color = brassDeep.color,
      )
      ..drawCircle(
        Offset(134, -60 + out * 12),
        5.4,
        Paint()..color = light.on(const Color(0xFFD8301F)),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(TillPainter old) =>
      old.picked != picked ||
      old.takings != takings ||
      old.light != light ||
      old.sold.toString() != sold.toString() ||
      old.layout.size != layout.size ||
      old.layout.clear != layout.clear;
}
