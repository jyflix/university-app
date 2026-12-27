import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../campus/store.dart' show Dice;
import 'blossom_spec.dart';

/// Draws a flower, or a flower halfway to becoming another one.
class BlossomPainter extends CustomPainter {
  BlossomPainter({
    required this.spec,
    this.next,
    this.morph = 0,
    this.open = 1,
    this.spin = 0,
    this.shade = true,
  });

  final BlossomSpec spec;

  /// The flower this one is turning into, or null. [morph] says how far it is, from
  /// 0 to 1.
  final BlossomSpec? next;
  final double morph;

  /// 0 is a closed bud, 1 a full bloom.
  final double open;

  /// Rotation in turns.
  final double spin;

  /// Draws the folded side of each petal. Turn off below 20 pixels.
  final bool shade;

  @override
  void paint(Canvas canvas, Size size) {
    if (open <= 0) return;
    final r = size.shortestSide / 2;
    canvas
      ..save()
      ..translate(size.width / 2, size.height / 2);
    paintBlossom(canvas, r, spec, next: next, morph: morph, open: open, spin: spin, shade: shade);
    canvas.restore();
  }

  @override
  bool shouldRepaint(BlossomPainter old) =>
      old.spec != spec ||
      old.next != next ||
      old.morph != morph ||
      old.open != open ||
      old.spin != spin ||
      old.shade != shade;
}

/// Paints a flower of radius [r] around the origin. The other values are those of
/// [BlossomPainter].
void paintBlossom(
  Canvas canvas,
  double r,
  BlossomSpec spec, {
  BlossomSpec? next,
  double morph = 0,
  double open = 1,
  double spin = 0,
  bool shade = true,
}) {
  final to = next ?? spec;
  final s = next == null ? spec : BlossomSpec.lerp(spec, to, morph);
  final biggest = math.max(1.0, s.crown);
  final reach = r / biggest;

  canvas
    ..save()
    ..rotate((s.turn + spin + (open - 1) * .18) * 2 * math.pi);

  final paint = Paint()..isAntiAlias = true;
  for (var ring = 0; ring < s.rings; ring++) {
    final ringA = ring < spec.rings ? 1.0 : 0.0;
    final ringB = ring < to.rings ? 1.0 : 0.0;
    final ringSize = math.pow(s.ringScale, ring) * ui.lerpDouble(ringA, ringB, morph)!;
    if (ringSize <= .01) continue;
    final offset = ring.isOdd ? .5 : 0.0;
    // Inner rings open later, and are lighter the deeper they sit.
    final lift = s.rings == 1 ? 0.0 : ring / s.rings;
    final edge = Color.lerp(s.edge, s.base, lift * .7)!;

    // The first petal is painted last so the crown sits on top.
    for (var k = s.petals - 1; k >= 0; k--) {
      final inA = k < spec.petals;
      final inB = k < to.petals;
      final angleA = (inA ? k : spec.petals - 1) / spec.petals;
      final angleB = (inB ? k : to.petals - 1) / to.petals;
      final present = ui.lerpDouble(inA ? 1 : 0, inB ? 1 : 0, morph)!;
      if (present <= .01) continue;
      final turn = ui.lerpDouble(angleA, angleB, morph)! + offset / s.petals;

      final late = (k / s.petals) * .35 + ring * .1;
      final grown = Curves.easeOutBack.transform(
        ((open * (1.35 + ring * .1)) - late).clamp(0.0, 1.0),
      );
      if (grown <= 0) continue;

      final isCrown = k == 0 && ring == 0 && (s.crown != 1 || s.crownEdge != s.edge);
      final len = reach * ringSize * present * grown * (isCrown ? s.crown : 1);
      if (len < .5) continue;
      canvas
        ..save()
        ..rotate(turn * 2 * math.pi);
      _petal(
        canvas,
        paint,
        s,
        len,
        edge: isCrown ? s.crownEdge : edge,
        base: isCrown ? s.crownBase : s.base,
        wide: isCrown ? s.crownWidth : 1,
        speckled: isCrown && s.speckle > .05,
        shade: shade,
        steps: r > 60 ? 40 : 18,
      );
      canvas.restore();
    }
  }
  _heart(canvas, paint, s, reach, open);
  canvas.restore();
}

/// The outline of one petal that points up from the origin, [len] long. [wide]
/// multiplies its width. With a [half] other than 0 it is only the right half.
/// [steps] is the number of points on each side; flowers that fill a screen need
/// more of them.
Path petalPath(BlossomSpec s, double len, {double wide = 1, int half = 0, int steps = 18}) {
  final b = ui.lerpDouble(.5, 1.05, s.tip.clamp(0.0, 1.0))!;
  final a = b * s.belly / (1 - s.belly);
  final peak = math.pow(s.belly, a) * math.pow(1 - s.belly, b);
  final w = s.width * wide * len;

  Offset at(double t, double side) {
    var h = peak == 0 ? 0.0 : math.pow(t, a) * math.pow(1 - t, b) / peak;
    if (s.claw > 0) {
      final k = (t / .55).clamp(0.0, 1.0);
      h *= ui.lerpDouble(1, k * k * (3 - 2 * k), s.claw)!;
    }
    var y = t;
    if (s.notch > 0) {
      final z = (t - .9) / .09;
      y += s.notch * (math.exp(-z * z) * .5 - (t > .94 ? (t - .94) / .06 : 0));
    }
    if (s.ruffle > 0 && t > .35) {
      final amount = s.ruffle * ((t - .35) / .65);
      final wave = math.sin(t * 34 + side * 1.7);
      h += amount * wave * 1.1;
      y += amount * math.cos(t * 41 - side) * .45;
    }
    final sweep = s.curl * t * t * len;
    return Offset(side * h * w + sweep, -y * len);
  }

  final path = Path()..moveTo(0, 0);
  void run(double side, bool up) {
    for (var i = 1; i <= steps; i++) {
      final f = i / steps;
      // More points near the tip, where the outline turns fastest.
      final t = up ? 1 - math.pow(1 - f, 1.8).toDouble() : math.pow(1 - f, 1).toDouble();
      final p = at(up ? t : 1 - math.pow(f, 1.8).toDouble(), side);
      path.lineTo(p.dx, p.dy);
    }
  }

  switch (half) {
    case 0:
      run(-1, true);
      run(1, false);
    default:
      // Only the right half, closed along the middle rib.
      run(0, true);
      run(1, false);
  }
  return path..close();
}

/// Petals one pixel long and the gradients that fill them, kept to be used
/// again. While a flower sways, opens or grows, its petals only turn and change
/// in size, so the same outlines serve for every frame.
final _petals = <(BlossomSpec, double, int, int), Path>{};
final _fills = <(Color, Color), ui.Shader>{};

Path _cut(BlossomSpec s, double wide, int half, int steps) {
  // A flower that turns into another one has a new shape on every frame, so
  // the store would grow without end.
  if (_petals.length > 200) _petals.clear();
  return _petals[(s, wide, half, steps)] ??= petalPath(s, 1, wide: wide, half: half, steps: steps);
}

ui.Shader _fill(Color base, Color edge) {
  if (_fills.length > 200) _fills.clear();
  return _fills[(base, edge)] ??= ui.Gradient.radial(
    Offset.zero,
    1,
    [base, Color.lerp(base, edge, .82)!, edge],
    const [0, .52, 1],
  );
}

void _petal(
  Canvas canvas,
  Paint paint,
  BlossomSpec s,
  double len, {
  required Color edge,
  required Color base,
  required double wide,
  required bool speckled,
  required bool shade,
  required int steps,
}) {
  final folded = shade && len > 9;
  paint
    ..style = PaintingStyle.fill
    ..color = const Color(0xFF000000)
    ..shader = _fill(base, edge);
  canvas
    ..save()
    ..scale(len)
    ..drawPath(_cut(s, wide, 0, steps), paint);
  paint.shader = null;
  if (folded) {
    canvas.drawPath(
      _cut(s, wide, 1, steps),
      paint..color = s.vein.withValues(alpha: s.vein.a * .42),
    );
  }
  canvas.restore();

  if (folded && len > 26 && s.vein.a > 0) {
    paint
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(.6, len * .011)
      ..strokeCap = StrokeCap.round
      ..color = s.vein;
    final w = s.width * wide * len;
    for (final side in const [-1.0, 0.0, 1.0]) {
      final spread = side * w * .46;
      final sweep = s.curl * len;
      canvas.drawPath(
        Path()
          ..moveTo(0, -len * .16)
          ..quadraticBezierTo(
            spread * .9 + sweep * .2,
            -len * .45,
            spread + sweep * .62,
            -len * (side == 0 ? .84 : .74),
          ),
        paint,
      );
    }
    paint.style = PaintingStyle.fill;
  }

  if (speckled && len > 12) {
    final d = Dice(11);
    paint.color = const Color(0xFFD9341A).withValues(alpha: .85 * s.speckle.clamp(0.0, 1.0));
    for (var i = 0; i < 26; i++) {
      final t = .28 + d.unit() * .52;
      final x = (d.unit() - .5) * s.width * wide * len * 1.25 * t;
      canvas.drawCircle(Offset(x, -t * len), len * (.011 + d.unit() * .017), paint);
    }
  }
}

void _heart(Canvas canvas, Paint paint, BlossomSpec s, double r, double open) {
  final grown = Curves.easeOutBack.transform(((open - .35) / .65).clamp(0.0, 1.0));
  if (grown <= 0) return;
  if (s.stamens > 0 && s.stamen > .02) {
    paint
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = math.max(.7, r * .018)
      ..color = s.stamenColor;
    final dot = Paint()..color = Color.lerp(s.stamenColor, const Color(0xFFFFE9A8), .35)!;
    for (var i = 0; i < s.stamens; i++) {
      final a = (i + .5) / s.stamens * 2 * math.pi;
      final reach = r * s.stamen * grown * (i.isEven ? 1 : .84);
      final tip = Offset(math.sin(a) * reach, -math.cos(a) * reach);
      final bend = Offset(math.sin(a + .22) * reach * .55, -math.cos(a + .22) * reach * .55);
      canvas.drawPath(
        Path()
          ..moveTo(0, 0)
          ..quadraticBezierTo(bend.dx, bend.dy, tip.dx, tip.dy),
        paint,
      );
      canvas.drawCircle(tip, math.max(.8, r * .028), dot);
    }
    paint.style = PaintingStyle.fill;
  }
  final c = r * s.core * grown;
  if (c < .4) return;
  paint.color = s.coreColor;
  canvas.drawCircle(Offset.zero, c, paint);
  if (c > 5) {
    // Seeds, packed the way a sunflower packs them.
    final n = (s.core * 150).round().clamp(5, 90);
    paint.color = Color.lerp(
      s.coreColor,
      s.core > .4 ? s.edge : const Color(0xFF3A1A00),
      s.core > .4 ? .7 : .28,
    )!;
    for (var i = 0; i < n; i++) {
      final a = i * 2.39996;
      final d = c * .9 * math.sqrt((i + .5) / n);
      canvas.drawCircle(
        Offset(math.cos(a) * d, math.sin(a) * d),
        c * (s.core > .4 ? .045 : .075),
        paint,
      );
    }
  }
}

/// The outline of a whole flower of radius [r] around the origin, for
/// silhouettes and for cutting pages to its shape. [spin] is in turns.
///
/// [heart] is the radius of the solid middle that closes the gaps between
/// narrow petals, compared with [r].
Path blossomOutline(BlossomSpec spec, double r, {double spin = 0, double heart = .46}) {
  final out = Path();
  final petal = _cut(spec, 1, 0, r > 60 ? 40 : 18);
  for (var i = 0; i < spec.petals; i++) {
    final m = Matrix4.rotationZ((i / spec.petals + spec.turn + spin) * 2 * math.pi)
      ..scaleByDouble(r, r, 1, 1);
    out.addPath(petal.transform(m.storage), Offset.zero);
  }
  out.addOval(Rect.fromCircle(center: Offset.zero, radius: r * heart));
  return out;
}
