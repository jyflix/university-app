import 'dart:math' as math;
import 'dart:ui' as ui;

import '../../../core/core.dart';
import 'plant_look.dart';

/// Height of the stem at each stage, from seed to bloom, in the units of
/// [paintPlant].
const _heights = [3.0, 30.0, 60.0, 86.0, 106.0];

/// How tall the stem is at a [growth] from 0 to 4, in the units of
/// [paintPlant].
double stemAt(double growth) {
  final g = growth.clamp(0.0, 4.0);
  final i = math.min(3, g.floor());
  return ui.lerpDouble(_heights[i], _heights[i + 1], g - i)!;
}

/// The growth at which the stem is [height] tall. A finger that pulls a plant
/// asks for this.
double growthFor(double height) {
  if (height <= _heights.first) return 0;
  for (var i = 0; i < 4; i++) {
    if (height <= _heights[i + 1]) {
      return i + (height - _heights[i]) / (_heights[i + 1] - _heights[i]);
    }
  }
  return 4;
}

double _ease(double t) {
  final x = t.clamp(0.0, 1.0);
  return x * x * (3 - 2 * x);
}

/// Paints one plant with its stem coming out of the ground at the origin.
///
/// [growth] runs through all five stages without a break: 0 is a seed, 1 a
/// sprout, 2 a sapling, 3 a bud and 4 a flower. [bend] pushes the top sideways
/// (wind, a shake of the head), [droop] lets it hang. [light] says what the
/// light does to every colour. Returns where the top of the stem is.
Offset paintPlant(
  Canvas canvas,
  PlantLook look,
  double growth, {
  double unit = 1,
  double droop = 0,
  double bend = 0,
  required Color Function(Color) light,
}) {
  final brush = _PlantBrush(canvas, look, growth.clamp(0.0, 4.0), droop, bend, light);
  canvas
    ..save()
    ..scale(unit);
  final tip = brush.paint();
  canvas.restore();
  return tip * unit;
}

class _PlantBrush {
  _PlantBrush(this.canvas, this.look, this.g, this.droop, this.bend, this.light);
  final Canvas canvas;
  final PlantLook look;
  final double g;
  final double droop;
  final double bend;
  final Color Function(Color) light;

  static const _parts = 18;
  late final double length = stemAt(g) * look.tall;
  final _points = <Offset>[];
  final _angles = <double>[];
  final _fill = Paint();
  final _line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  late final Color _tired = Color.lerp(
    Color.lerp(look.species.leaf, const Color(0xFFFFF3A6), look.tint * .16),
    const Color(0xFFB59A45),
    droop * .5,
  )!;
  late final Color leaf = light(_tired);
  late final Color leafDark = light(Color.lerp(_tired, const Color(0xFF0F4638), .3)!);
  late final Color stem = light(Color.lerp(_tired, const Color(0xFFD9E08A), .22)!);

  /// The stem as a chain of short straight parts, each turned a little more
  /// than the one below it.
  void _bendStem() {
    var at = Offset.zero;
    final step = length / _parts;
    for (var i = 0; i <= _parts; i++) {
      final s = i / _parts;
      final a =
          look.lean +
          look.curve * math.sin(s * math.pi * 1.6) * math.min(1, g / 2) +
          bend * math.pow(s, 1.3) +
          droop * look.side * 2.2 * s * s * math.min(1, .35 + g * .3);
      _points.add(at);
      _angles.add(a);
      at += Offset(math.sin(a), -math.cos(a)) * step;
    }
  }

  (Offset, double) _along(double height) {
    final f = (height / math.max(length, .01)).clamp(0.0, 1.0) * _parts;
    final i = math.min(_parts - 1, f.floor());
    return (Offset.lerp(_points[i], _points[i + 1], f - i)!, _angles[i]);
  }

  Offset paint() {
    _bendStem();
    final tip = _points.last;
    if (g > .04) {
      _shoots();
      _stem();
      _leaves();
      _top(tip, _angles.last);
    }
    if (g < .95) _seed();
    return tip;
  }

  void _stem() {
    final low = 1.4 + g * .3, high = 1.1 + g * .1;
    final left = <Offset>[], right = <Offset>[];
    for (var i = 0; i <= _parts; i++) {
      final w = ui.lerpDouble(low, high, i / _parts)!;
      final n = Offset(math.cos(_angles[i]), math.sin(_angles[i])) * w;
      left.add(_points[i] - n);
      right.add(_points[i] + n);
    }
    canvas.drawPath(Path()..addPolygon([...left, ...right.reversed], true), _fill..color = stem);
  }

  void _leaves() {
    // The first two leaves of any plant are round and plain.
    final first = _ease((length - 15) / 15);
    if (first > 0) {
      final (at, a) = _along(math.min(length, 23 * look.tall));
      final shrink = 1 - _ease(g - 1.6) * .35;
      for (final side in const [-1.0, 1.0]) {
        _leaf(at, a, side, 14.5 * shrink, first, LeafShape.round, lift: .1);
      }
    }
    const nodes = [38.0, 51, 66, 83];
    for (final (i, height) in nodes.indexed) {
      final open = _ease((length / look.tall - height) / 20);
      if (open <= 0) break;
      final (at, a) = _along(height * look.tall);
      final side = i.isEven ? look.side : -look.side;
      final size = (23 - i * 2.4) * (.92 + look.tint * .16);
      _leaf(at, a, side, size, open, look.species.shape);
      _leaf(at, a, -side, size * .82, open, look.species.shape, lift: .22);
    }
  }

  /// One leaf, folded up along the stem until it is [open].
  void _leaf(
    Offset at,
    double stemAngle,
    double side,
    double size,
    double open,
    LeafShape shape, {
    double lift = 0,
  }) {
    final spread = ui.lerpDouble(.12, 1.12 - lift, open)! + droop * .85;
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..rotate(stemAngle + side * spread)
      ..scale(side * (.35 + .65 * open), .4 + .6 * open);
    if (shape == LeafShape.feather) {
      _feather(size * 1.18);
    } else {
      final body = _blade(shape, size, 0);
      canvas
        ..drawPath(body, _fill..color = leaf)
        ..drawPath(_blade(shape, size, 1), _fill..color = leafDark);
    }
    canvas.restore();
  }

  /// Outline of a leaf pointing up. With [half], only the side turned away from
  /// the light.
  static Path _blade(LeafShape shape, double l, int half) {
    final (wide, low, high) = switch (shape) {
      LeafShape.lance => (.27, .3, .72),
      LeafShape.heart => (.52, -.14, .52),
      _ => (.44, .28, .9),
    };
    final w = l * wide;
    final path = Path()..moveTo(0, 0);
    if (half == 0) {
      path.cubicTo(-w * 1.25, -l * low, -w * 1.1, -l * high, 0, -l);
    } else {
      path.lineTo(0, -l);
    }
    return path
      ..cubicTo(w * 1.1, -l * high, w * 1.25, -l * low, 0, 0)
      ..close();
  }

  /// A leaf made of small leaflets, as on every amaltas.
  void _feather(double l) {
    canvas.drawLine(
      Offset.zero,
      Offset(0, -l * .92),
      _line
        ..strokeWidth = 1.1
        ..color = stem,
    );
    for (var i = 0; i < 4; i++) {
      final y = -l * (.24 + i * .2), s = l * (.34 - i * .035);
      for (final side in const [-1.0, 1.0]) {
        canvas
          ..save()
          ..translate(0, y)
          ..rotate(side * 1.05)
          ..drawOval(
            Rect.fromCenter(center: Offset(0, -s * .52), width: s * .5, height: s),
            _fill..color = side < 0 ? leaf : leafDark,
          )
          ..restore();
      }
    }
    canvas.drawOval(
      Rect.fromCenter(center: Offset(0, -l * .98), width: l * .16, height: l * .3),
      _fill..color = leaf,
    );
  }

  void _shoots() {
    final grown = _ease((g - 2.45) / .55);
    if (grown <= 0) return;
    for (var i = 0; i < look.shoots; i++) {
      final (at, a) = _along(length * (i == 0 ? .62 : .44));
      final side = i == 0 ? -look.side : look.side;
      final reach = (i == 0 ? 36.0 : 31.0) * grown;
      final lean = a + side * (.92 + droop * .8);
      final elbow = at + Offset(math.sin(lean), -math.cos(lean)) * reach * .62;
      final end = elbow + Offset(math.sin(a + side * .25), -math.cos(a + side * .25)) * reach * .5;
      canvas.drawPath(
        Path()
          ..moveTo(at.dx, at.dy)
          ..quadraticBezierTo(elbow.dx, elbow.dy, end.dx, end.dy),
        _line
          ..strokeWidth = 1.9
          ..color = stem,
      );
      _flower(
        end,
        a + side * .3,
        (i == 0 ? .62 : .5) * grown,
        ((g - 3.18 - i * .16) / .62).clamp(0.0, 1.0),
      );
    }
  }

  /// The growing tip: two young leaves, then a bud, then the flower.
  void _top(Offset at, double angle) {
    final young = (1 - _ease((g - 2.2) / .5)) * _ease((g - .55) / .4);
    if (young > .02) {
      for (final side in const [-1.0, 1.0]) {
        canvas
          ..save()
          ..translate(at.dx, at.dy)
          ..rotate(angle + side * .42)
          ..drawPath(
            _blade(LeafShape.lance, 9 * young + 2, 0),
            _fill..color = side < 0 ? leaf : leafDark,
          )
          ..restore();
      }
    }
    final bud = _ease((g - 2.25) / .7);
    if (bud > 0) _flower(at, angle, bud, ((g - 3.05) / .85).clamp(0.0, 1.0));
  }

  void _flower(Offset at, double angle, double size, double open) {
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..rotate(angle);
    final closed = 1 - _ease(open / .4);
    if (closed > 0) {
      final w = 6.6 * size * (1 + open * .9), h = 19.0 * size;
      final petals = Path()
        ..moveTo(-w * .8, -h * .3)
        ..cubicTo(-w * 1.35, -h * .72, -w * .5, -h * .98, 0, -h * 1.12)
        ..cubicTo(w * .5, -h * .98, w * 1.35, -h * .72, w * .8, -h * .3)
        ..close();
      final color = look.species.color;
      canvas
        ..drawPath(petals, _fill..color = light(color).withValues(alpha: closed))
        ..save()
        ..clipPath(petals)
        ..drawPath(
          Path()..addPolygon([
            Offset(0, -h * 1.2),
            Offset(w * .35, -h * .2),
            Offset(w * 2, 0),
            Offset(w * 2, -h * 1.2),
          ], true),
          _fill
            ..color = light(Color.lerp(color, const Color(0xFF2A1038), .24)!)
                .withValues(alpha: closed),
        )
        ..restore();
    }
    // The green cup that holds the petals.
    for (final side in const [-1.0, 1.0, 0.0]) {
      canvas
        ..save()
        ..rotate(side * (.34 + open * .9))
        ..drawPath(
          _blade(LeafShape.round, 11.5 * size, 0),
          _fill..color = side > 0 ? leafDark : leaf,
        )
        ..restore();
    }
    if (open > .02) {
      canvas.translate(0, -7 * size);
      paintBlossom(
        canvas,
        23.5 * size,
        look.species.flower,
        open: open,
        spin: look.tint * .3 + (1 - open) * .1,
        shade: size > .7,
      );
    }
    canvas.restore();
  }

  void _seed() {
    final split = _ease(g / .55), sink = _ease((g - .45) / .5);
    final shell = light(Color.lerp(const Color(0xFF8A5230), look.species.color, .3)!);
    final dark = light(Color.lerp(const Color(0xFF5E3420), look.species.color, .16)!);
    for (final side in const [-1.0, 1.0]) {
      canvas
        ..save()
        ..translate(side * split * 5.5, -3.6 + sink * 5)
        ..rotate(-.5 + look.lean * 3 + side * split * .75)
        ..scale(1.2 - sink * .4);
      final half = Path()
        ..moveTo(0, -6.2)
        ..cubicTo(side * 8.6, -6.6, side * 8.6, 5.6, 0, 5.4)
        ..close();
      canvas
        ..drawPath(half, _fill..color = side < 0 ? shell : dark)
        ..restore();
    }
    if (split < .3) {
      canvas.drawLine(
        const Offset(-4.4, -5.6),
        const Offset(-1.6, -7.8),
        _line
          ..strokeWidth = 1.5
          ..color = light(const Color(0xFFFFF4E2)).withValues(alpha: .75 * (1 - split * 3)),
      );
    }
  }
}

/// Size of a pot in the units of [paintPlant]: the plant grows out of its top.
const potWide = 46.0, potTall = 34.0;

/// Paints a clay pot whose soil is at the origin. The rim is glazed in the
/// colour the plant will flower in. [name] is laid out and disposed of by the
/// caller. It stays large enough to read when the pot is small.
void paintPot(
  Canvas canvas,
  PlantLook look, {
  double unit = 1,
  TextPainter? name,
  bool picked = false,
  required Color Function(Color) light,
}) {
  final fill = Paint();
  const clay = Color(0xFFD77B4B), deep = Color(0xFFB4582F);
  canvas
    ..save()
    ..scale(unit);
  final body = Path()
    ..moveTo(-19, 4)
    ..lineTo(19, 4)
    ..lineTo(14.5, potTall - 2)
    ..quadraticBezierTo(14.2, potTall, 12, potTall)
    ..lineTo(-12, potTall)
    ..quadraticBezierTo(-14.2, potTall, -14.5, potTall - 2)
    ..close();
  canvas
    ..drawPath(
      Path()..addOval(const Rect.fromLTRB(-17, -4.2, 17, 5)),
      fill..color = light(const Color(0xFF5B3A2B)),
    )
    ..drawPath(body, fill..color = light(clay))
    ..save()
    ..clipPath(body)
    ..drawRect(
      const Rect.fromLTRB(5, 0, 24, potTall),
      fill..color = light(deep).withValues(alpha: .55),
    )
    ..drawRect(
      const Rect.fromLTRB(-24, 7, 24, 10.5),
      fill..color = light(const Color(0xFF7E3A20)).withValues(alpha: .4),
    )
    ..restore();
  final glaze = look.species.color;
  const rim = Rect.fromLTRB(-22, 0, 22, 8.5);
  canvas
    ..drawRRect(RRect.fromRectAndRadius(rim, const Radius.circular(3)), fill..color = light(glaze))
    ..drawRRect(
      RRect.fromLTRBAndCorners(
        7,
        0,
        22,
        8.5,
        topRight: const Radius.circular(3),
        bottomRight: const Radius.circular(3),
      ),
      fill..color = light(Color.lerp(glaze, const Color(0xFF2A1038), .2)!),
    )
    ..drawRRect(
      RRect.fromLTRBR(-18, 1.8, -6, 3.6, const Radius.circular(1)),
      fill..color = light(const Color(0xFFFFF4E2)).withValues(alpha: .6),
    );
  if (name != null) {
    final grow = math.max(1.0, .92 / unit);
    final fit = math.min(grow, (grow > 1 ? 47 : 37) / name.width);
    final w = name.width * fit + 5, h = 13.5 * math.max(1, fit);
    final label = RRect.fromRectAndRadius(
      Rect.fromCenter(center: const Offset(0, 19.5), width: w, height: h),
      const Radius.circular(2),
    );
    canvas
      ..drawRRect(label.shift(const Offset(.6, 1)), fill..color = const Color(0x332A1038))
      ..drawRRect(
        label,
        fill..color = picked ? const Color(0xFFFFFFFF) : light(const Color(0xFFFFF4E2)),
      )
      ..translate(-name.width * fit / 2, 19.5 - name.height * fit / 2)
      ..scale(fit);
    name.paint(canvas, Offset.zero);
  }
  canvas.restore();
}
