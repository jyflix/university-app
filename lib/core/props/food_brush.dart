import 'dart:math' as math;

import '../core.dart';

/// Short methods for painting food in a 100 by 100 box around the origin, and
/// the colours that many dishes share.
class FoodBrush {
  FoodBrush(this.canvas);
  final Canvas canvas;
  final _fill = Paint();
  final _line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  static const cream = Color(0xFFFFF4E2),
      leaf = Color(0xFF3F9A4B),
      leafDark = Color(0xFF2C7A3B),
      onion = Color(0xFFC85C94),
      chilli = Color(0xFFD8301F);
  static const steel = Color(0xFFDDE3EA),
      steelDark = Color(0xFFA9B4C0),
      steelDeep = Color(0xFF84909E),
      steelLight = Color(0xFFF7FAFC);

  void dot(Color c, double x, double y, double r) =>
      canvas.drawCircle(Offset(x, y), r, _fill..color = c);

  void oval(Color c, double x, double y, double w, double h, [double turn = 0]) => at(
    x,
    y,
    turn,
    () => canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: w, height: h),
      _fill..color = c,
    ),
  );

  void box(Color c, double x, double y, double w, double h, {double r = 3, double turn = 0}) => at(
    x,
    y,
    turn,
    () => canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: w, height: h),
        Radius.circular(r),
      ),
      _fill..color = c,
    ),
  );

  void shape(Color c, Path p) => canvas.drawPath(p, _fill..color = c);

  void ring(Color c, double x, double y, double r, double wide) => canvas.drawCircle(
    Offset(x, y),
    r,
    _line
      ..color = c
      ..strokeWidth = wide,
  );

  void stroke(Color c, double wide, Path p) => canvas.drawPath(
    p,
    _line
      ..color = c
      ..strokeWidth = wide,
  );

  void arc(Color c, double wide, double x, double y, double r, double from, double sweep) =>
      canvas.drawArc(
        Rect.fromCircle(center: Offset(x, y), radius: r),
        from,
        sweep,
        false,
        _line
          ..color = c
          ..strokeWidth = wide,
      );

  /// Calls [paint] with the origin moved to [x] and [y], and turned by [turn]
  /// radians.
  void at(double x, double y, double turn, VoidCallback paint) {
    canvas
      ..save()
      ..translate(x, y)
      ..rotate(turn);
    paint();
    canvas.restore();
  }

  /// Calls [paint] for [n] points spread evenly over a disc, always the same
  /// way for one [seed].
  void scatter(
    int seed,
    int n,
    double x,
    double y,
    double r,
    void Function(double x, double y, double turn, int i) paint,
  ) {
    final d = Dice(seed * 97 + 13);
    for (var i = 0; i < n; i++) {
      final a = i * 2.39996 + d.unit() * .5;
      final q = r * math.sqrt((i + .5) / n) * (.94 + d.unit() * .08);
      paint(x + math.cos(a) * q, y + math.sin(a) * q, d.unit() * math.pi, i);
    }
  }

  // Things several dishes share.

  void plate([double r = 48]) {
    dot(const Color(0xFF1C1030).withValues(alpha: .13), 1.5, 3.5, r);
    dot(steelDark, 0, 0, r);
    dot(steel, 0, -.8, r - 1.4);
    ring(steelDark, 0, 0, r - 7, 1.4);
    arc(steelLight, 2.2, 0, 0, r - 4, 3.5, 1.1);
  }

  /// A bowl seen from above, filled with [food].
  void bowl(double x, double y, double r, Color food, {Color rim = steel, Color edge = steelDeep}) {
    dot(const Color(0xFF1C1030).withValues(alpha: .15), x + 1, y + 2, r);
    dot(edge, x, y, r);
    dot(rim, x, y, r - r * .06);
    dot(Color.lerp(food, const Color(0xFF2A1210), .3)!, x, y, r * .8);
    dot(food, x + r * .03, y + r * .05, r * .75);
    arc(const Color(0x66FFFFFF), r * .09, x, y, r * .87, 3.4, 1.2);
  }

  void bananaLeaf() {
    final p = Path()
      ..moveTo(-49, 6)
      ..cubicTo(-46, -26, -14, -42, 22, -40)
      ..cubicTo(44, -38, 53, -22, 49, -4)
      ..cubicTo(45, 26, 14, 42, -20, 39)
      ..cubicTo(-42, 36, -52, 24, -49, 6)
      ..close();
    shape(const Color(0xFF1C1030).withValues(alpha: .13), p.shift(const Offset(1.5, 3.5)));
    shape(const Color(0xFF3C9650), p);
    canvas
      ..save()
      ..clipPath(p);
    shape(
      const Color(0xFF57AE62),
      Path()
        ..moveTo(-52, 10)
        ..quadraticBezierTo(0, -2, 52, -12)
        ..lineTo(52, -50)
        ..lineTo(-52, -50)
        ..close(),
    );
    for (var i = -5; i < 6; i++) {
      stroke(
        const Color(0x33174D28),
        1,
        Path()
          ..moveTo(i * 11.0, 0)
          ..lineTo(i * 11.0 + 9, -42)
          ..moveTo(i * 11.0, 0)
          ..lineTo(i * 11.0 - 5, 44),
      );
    }
    stroke(
      const Color(0xFFA9D88C),
      2,
      Path()
        ..moveTo(-50, 9)
        ..quadraticBezierTo(0, -2, 50, -12),
    );
    canvas.restore();
  }

  void coriander(int seed, int n, double x, double y, double r) =>
      scatter(seed, n, x, y, r, (x, y, turn, i) {
        oval(i.isEven ? leaf : leafDark, x, y, 4.6, 2.3, turn);
        oval(i.isEven ? leaf : leafDark, x, y, 4.6, 2.3, turn + 1.4);
      });

  void grains(
    int seed,
    int n,
    double x,
    double y,
    double r,
    List<Color> colors, {
    double size = 1,
  }) => scatter(
    seed,
    n,
    x,
    y,
    r,
    (x, y, turn, i) => oval(colors[i % colors.length], x, y, 6 * size, 1.9 * size, turn),
  );

  /// A flat bread with toasted spots.
  void bread(
    double x,
    double y,
    double r, {
    Color base = const Color(0xFFE9C182),
    Color spot = const Color(0xFFB9763A),
    int seed = 1,
  }) {
    dot(Color.lerp(base, const Color(0xFF7A3E17), .35)!, x + .6, y + 1.4, r);
    dot(base, x, y, r);
    dot(Color.lerp(base, cream, .4)!, x - r * .16, y - r * .18, r * .66);
    scatter(
      seed,
      9,
      x,
      y,
      r * .82,
      (x, y, turn, i) =>
          oval(spot.withValues(alpha: .75), x, y, r * (.16 + i % 3 * .05), r * .13, turn),
    );
  }
}
