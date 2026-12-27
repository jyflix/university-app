import 'dart:math' as math;

import '../../../../core/core.dart';
import 'gate_layout.dart';

/// The crown of the banyan at the gate. Its leaves fill the top of the picture,
/// so the headline stands on dark green and can be read at any hour.
class BanyanCrown extends CustomPainter {
  BanyanCrown(this.gate, this.tone);
  final GateLayout gate;
  final SkyTone tone;

  static const deep = Color(0xFF1B5247);
  static const ink = Color(0xFFFFF4E2);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final d = Dice(41);
    final p = Paint();
    // Three rows of leaf masses, the lightest at the edge where the sun gets in.
    for (final (drop, color) in const [
      (9.0, Color(0xFF3E8A57)),
      (0.0, Color(0xFF2B6E50)),
      (-13.0, deep),
    ]) {
      p.color = tone.on(color);
      canvas.drawRect(Rect.fromLTRB(0, 0, w, gate.clear - 12), p);
      for (var x = -10.0; x < w + 24; x += 19) {
        final k = x / w;
        final r = 15 + d.unit() * 9;
        canvas.drawCircle(
          Offset(
            x + d.unit() * 6,
            gate.leaves(k) + drop * gate.leafy - r * .8 + (d.unit() - .5) * 8,
          ),
          r,
          p,
        );
        canvas.drawCircle(Offset(x + 8, gate.leaves(k) + drop - r * 1.7), r * 1.2, p);
      }
    }
    // Boughs run through the shade.
    final bough = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..color = tone.on(const Color(0xFF174438));
    for (final (x, y, dx, dy, wide) in const [
      (-.02, .52, .5, .2, 15.0),
      (-.02, .7, .36, .88, 10.0),
      (.42, .3, .9, .1, 9.0),
      (.5, .26, 1.02, .52, 8.0),
    ]) {
      canvas.drawPath(
        Path()
          ..moveTo(w * x, gate.clear * y)
          ..quadraticBezierTo(
            w * (x + dx) / 2,
            gate.clear * (y * .3 + dy * .7) + 6,
            w * dx,
            gate.clear * dy,
          ),
        bough..strokeWidth = wide,
      );
    }
    // Whole leaves along the edge, big enough to know the tree by.
    for (var i = 0; i < 40; i++) {
      final k = i / 39;
      final at = Offset(w * k + (d.unit() - .5) * 12, gate.leaves(k) + 5 - d.unit() * 13);
      leaf(
        canvas,
        at,
        (8 + d.unit() * 5) * gate.leafy,
        1.57 + (d.unit() - .5) * 1.7,
        tone.on(
          d.pick(const [
            Color(0xFF5BA55F),
            Color(0xFF7ABB68),
            Color(0xFF4A9660),
            Color(0xFF3E8A57),
          ]),
        ),
        tone.on(const Color(0xFFC6DE93)),
      );
    }
  }

  @override
  bool shouldRepaint(BanyanCrown old) => old.gate != gate || old.tone != tone;
}

/// One banyan leaf, [long] from stalk to tip, pointing along [turn].
void leaf(Canvas canvas, Offset at, double long, double turn, Color color, Color rib) {
  canvas
    ..save()
    ..translate(at.dx, at.dy)
    ..rotate(turn)
    ..drawPath(
      Path()
        ..moveTo(0, 0)
        ..cubicTo(long * .2, -long * .52, long * .85, -long * .42, long * 1.12, 0)
        ..cubicTo(long * .85, long * .42, long * .2, long * .52, 0, 0)
        ..close(),
      Paint()..color = color,
    )
    ..drawLine(
      Offset(long * .1, 0),
      Offset(long * .9, 0),
      Paint()
        ..color = rib
        ..strokeWidth = math.max(.7, long * .06),
    )
    ..restore();
}

/// The trunk at the edge of the picture, the hanging roots, and the leaves
/// that come down when the bar brushes the tree.
class BanyanRoots extends CustomPainter {
  BanyanRoots(this.gate, this.tone, this.time, this.brushed) : super(repaint: time);
  final GateLayout gate;
  final SkyTone tone;
  final ValueNotifier<double> time;

  /// When the bar last touched the leaves, on the clock of [time]. Null when it
  /// has not yet.
  final ValueNotifier<double?> brushed;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, floor = gate.floor + 20, t = time.value;
    final top = gate.clear - 24;
    final bark = Paint()..color = tone.on(const Color(0xFF6E4C40));
    final shade = Paint()..color = tone.on(const Color(0xFF523735));
    final light = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.2
      ..color = tone.on(const Color(0xFF93695A));
    final foot = w * .1;
    canvas
      ..drawPath(
        Path()
          ..moveTo(-10, top)
          ..lineTo(foot * .95, top)
          ..cubicTo(foot * .5, top + 60, foot * .62, floor - 50, foot * 1.25, floor + 3)
          ..quadraticBezierTo(foot * .6, floor - 5, foot * .4, floor + 9)
          ..lineTo(-10, floor + 9)
          ..close(),
        bark,
      )
      ..drawPath(
        Path()
          ..moveTo(foot * .55, top)
          ..lineTo(foot * .95, top)
          ..cubicTo(foot * .5, top + 60, foot * .62, floor - 50, foot * 1.25, floor + 3)
          ..quadraticBezierTo(foot * .75, floor - 6, foot * .62, floor - 2)
          ..cubicTo(foot * .3, floor - 60, foot * .3, top + 60, foot * .55, top)
          ..close(),
        shade,
      );
    for (final (x, a, b) in const [(.1, .1, .62), (.22, .3, .9), (.02, .45, .95)]) {
      canvas.drawLine(
        Offset(foot * x, top + (floor - top) * a),
        Offset(foot * (x + .06), top + (floor - top) * b),
        light,
      );
    }

    // Hanging roots: thin ones swing, thick ones have reached the ground.
    final root = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final room = gate.floor - gate.clear;
    for (final (i, (x, long, wide)) in const [
      (.125, .62, 2.6),
      (.15, .44, 1.8),
      (.185, .3, 1.6),
      (.8, .12, 1.5),
      (.87, .16, 1.5),
      (.94, .12, 1.6),
      (.99, .5, 2.8),
    ].indexed) {
      final from = Offset(w * x, gate.leaves(x) - 16);
      final swing = math.sin(t * .8 + i * 1.9) * long * 9 + math.sin(t * .31 + i) * long * 6;
      final to = from + Offset(swing, room * long + 14);
      canvas.drawPath(
        Path()
          ..moveTo(from.dx, from.dy)
          ..quadraticBezierTo(from.dx, (from.dy + to.dy) / 2, to.dx, to.dy),
        root
          ..strokeWidth = wide
          ..color = tone.on(i.isEven ? const Color(0xFF8A6352) : const Color(0xFF75513F)),
      );
      if (long > .25) {
        canvas
          ..drawLine(to, to + Offset(swing * .2 - 2.5, 7), root..strokeWidth = wide * .55)
          ..drawLine(to, to + Offset(swing * .2 + 2.5, 8), root);
      }
    }
    _fall(canvas, t);
  }

  void _fall(Canvas canvas, double t) {
    final since = brushed.value == null ? null : t - brushed.value!;
    if (since == null || since < 0 || since > 3.4) return;
    final d = Dice(9);
    for (var i = 0; i < 7; i++) {
      final age = since - i * .09;
      final from = Offset(gate.pivot.dx - 26 + d.unit() * 60, gate.leaves(.68) - 8 + d.unit() * 12);
      final pace = 44 + d.unit() * 22, wide = 8 + d.unit() * 10, turn = d.unit() * 6;
      if (age < 0) continue;
      final at = from + Offset(math.sin(age * 3 + turn) * wide - age * 7, age * pace);
      if (at.dy > gate.floor + 26) continue;
      leaf(
        canvas,
        at,
        8.5,
        turn + math.sin(age * 3.4 + turn) * 1.1,
        tone.on(i.isEven ? const Color(0xFF7ABB68) : const Color(0xFFD9B24A)),
        tone.on(const Color(0xFFE6EFB4)),
      );
    }
  }

  @override
  bool shouldRepaint(BanyanRoots old) => old.gate != gate || old.tone != tone;
}
