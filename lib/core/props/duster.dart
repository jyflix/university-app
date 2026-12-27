import 'dart:math' as math;

import 'package:flutter/animation.dart';
import 'package:flutter/rendering.dart';

/// Where a duster is on its way over a board: up from the ledge at the right
/// end, to and fro in [rows] strokes, and down again. [t] runs from 0 to 1 over
/// the whole way.
class DusterStroke {
  DusterStroke(Size size, this.t, {this.rows = 2}) {
    s = ((t - .1) / .8).clamp(0.0, 1.0) * rows;
    held = _between(0, .13, t) * (1 - _between(.88, 1, t));
    row = math.min(s.floor(), rows - 1);
    final right = size.width - 20, along = (1 - math.cos((s - row) * math.pi)) / 2;
    x = row.isEven ? right + (12 - right) * along : 12 + (right - 12) * along;
    var y = .5;
    for (var i = 1; i < rows; i++) {
      y += _between(i - .24, i + .24, s);
    }
    final rest = Offset(rows.isEven ? right : 40, size.height + 2);
    at = Offset.lerp(
      t < .5 ? Offset(right, size.height + 2) : rest,
      Offset(x, size.height * y / rows),
      held,
    )!;
  }

  final double t;
  final int rows;

  /// How many strokes are done. 1.5 is half way through the second.
  late final double s;
  late final int row;

  /// How far the duster has been lifted: 0 on the ledge, 1 on the board.
  late final double held;
  late final double x;
  late final Offset at;

  static double _between(double a, double b, double x) =>
      Curves.easeInOut.transform(((x - a) / (b - a)).clamp(0, 1));

  /// The parts of the board that are clean already. The edge that wipes runs
  /// ahead of the hand.
  List<Rect> clean(Size size) {
    if (s <= 0) return const [];
    const reach = 26.0;
    final r = size.width + 90;
    double edge(int i) => i == 0 ? -20 : (i == rows ? size.height + 20 : size.height * i / rows);
    return [
      for (var i = 0; i < row; i++) Rect.fromLTRB(-20, edge(i), r, edge(i + 1)),
      row.isEven
          ? Rect.fromLTRB(s >= rows ? -20 : x - reach, edge(row), r, edge(row + 1))
          : Rect.fromLTRB(-20, edge(row), s >= rows ? r : x + reach, edge(row + 1)),
    ];
  }
}

/// Clips the writing on a board to the part that the duster has not wiped yet.
class NotWiped extends CustomClipper<Path> {
  NotWiped(this.t, {this.rows = 2});
  final double t;
  final int rows;

  @override
  Path getClip(Size size) {
    final path = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Rect.fromLTRB(-20, -20, size.width + 90, size.height + 20));
    for (final r in DusterStroke(size, t, rows: rows).clean(size)) {
      path.addRect(r);
    }
    return path;
  }

  @override
  bool shouldReclip(NotWiped old) => old.t != t || old.rows != rows;
}

/// The duster on its way, the pale streaks it leaves, and the chalk that falls
/// from it.
class DusterPainter extends CustomPainter {
  DusterPainter(this.t, {this.rows = 2, this.scale = 1});
  final double t;
  final int rows;
  final double scale;

  static const _chalk = Color(0xFFFFF4E2);

  @override
  void paint(Canvas canvas, Size size) {
    final s = DusterStroke(size, t, rows: rows);
    final p = Paint();
    final fade = ((1 - t) / .3).clamp(0.0, 1.0);
    for (final r in s.clean(size)) {
      final band = Rect.fromLTRB(
        math.max(-6, r.left),
        math.max(-4, r.top),
        math.min(size.width, r.right),
        math.min(size.height + 4, r.bottom),
      );
      if (band.width < 1) continue;
      p.color = _chalk.withValues(alpha: .07 * fade);
      for (var i = 0; i < 3; i++) {
        final h = band.height / 3;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(band.left, band.top + h * i, band.width, h - (i.isEven ? 1.5 : 4)),
            const Radius.circular(6),
          ),
          p,
        );
      }
    }
    for (var i = 0; i < 12; i++) {
      final born = .14 + i * .062, age = t - born;
      if (age <= 0 || age > .24) continue;
      final from = DusterStroke(size, born, rows: rows).at;
      p.color = _chalk.withValues(alpha: .55 * (1 - age / .24));
      canvas.drawCircle(
        from + Offset((i * 37 % 40) - 20, 14 + age * 40 + age * age * 700),
        1 + i % 3 * .4,
        p,
      );
    }
    paintDuster(
      canvas,
      s.at,
      held: s.held,
      turn: -math.sin(s.s * math.pi) * .16 * s.held,
      seen: math.min(t / .06, (1 - t) / .07).clamp(0, 1),
      scale: scale,
    );
  }

  @override
  bool shouldRepaint(DusterPainter old) => old.t != t || old.rows != rows;
}

/// Paints a felt duster with a wooden back, its middle at [at]. With [held] at 0
/// it is seen from the side, as it lies on the ledge; at 1 from the back, as it
/// is pressed to the board. [seen] is its opacity.
void paintDuster(
  Canvas canvas,
  Offset at, {
  double held = 1,
  double turn = 0,
  double seen = 1,
  double scale = 1,
}) {
  const w = 58.0;
  final h = 20 + 16 * held, p = Paint();
  Color fade(Color c) => seen >= 1 ? c : c.withValues(alpha: seen);
  final felt = RRect.fromRectAndRadius(
    Rect.fromCenter(center: Offset.zero, width: w, height: h),
    const Radius.circular(6),
  );
  final wood = RRect.fromLTRBR(
    -w / 2 + 3 * held,
    -h / 2 + 3 * held,
    w / 2 - 3 * held,
    h / 2 - 9 + 5 * held,
    const Radius.circular(5),
  );
  canvas
    ..save()
    ..translate(at.dx, at.dy)
    ..rotate(turn)
    ..scale(scale)
    ..drawRRect(
      felt.shift(Offset(2 * held, 5 * held)),
      p..color = const Color(0xFF000000).withValues(alpha: .2 * held),
    )
    ..drawRRect(felt, p..color = fade(const Color(0xFF7A6FB5)))
    ..drawRRect(wood, p..color = fade(const Color(0xFFE2A667)))
    ..drawRRect(
      RRect.fromLTRBR(
        wood.left + 6,
        wood.top + 3,
        wood.right - 6,
        wood.top + 6.5,
        const Radius.circular(2),
      ),
      p..color = fade(const Color(0xFFF6C88F)),
    )
    ..restore();
}
