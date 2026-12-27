import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import '../core.dart';

/// The registrar's seal in pressed gold foil. It catches the light as [tilt]
/// moves, and a little by itself.
class GoldSeal extends StatelessWidget {
  const GoldSeal({super.key, this.size = 118, this.tilt, this.ribbons = true});
  final double size;

  /// How far the paper is tilted, -1 to 1 in each direction. Null when it lies
  /// still.
  final ValueListenable<Offset>? tilt;
  final bool ribbons;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Gold seal of the registrar',
    child: RepaintBoundary(
      child: CustomPaint(
        size: Size.square(size),
        painter: _SealPainter(tilt, Ambient.of(context), ribbons),
      ),
    ),
  );
}

class _SealPainter extends CustomPainter {
  _SealPainter(this.tilt, this.time, this.ribbons) : super(repaint: Listenable.merge([tilt, time]));
  final ValueListenable<Offset>? tilt;
  final ValueNotifier<double> time;
  final bool ribbons;

  static const _pale = Color(0xFFFFF3C2),
      _gold = Color(0xFFF1BE3E),
      _deep = Color(0xFFC6841B),
      _dark = Color(0xFF8F560F);

  @override
  void paint(Canvas canvas, Size size) {
    final k = tilt?.value ?? Offset.zero, t = time.value;
    final r = size.width / 2, c = size.center(Offset.zero);
    // The angle the light comes from. It follows the tilt, and drifts a little
    // by itself.
    final light = -2.2 + k.dx * 1.5 - k.dy * 1.1 + math.sin(t * .5) * .12;
    final p = Paint();
    canvas
      ..save()
      ..translate(c.dx, c.dy);
    if (ribbons) {
      for (final (turn, tone) in const [(.36, Color(0xFFB3261A)), (-.36, Color(0xFFDB3515))]) {
        canvas
          ..save()
          ..rotate(turn)
          ..drawPath(
            Path()..addPolygon([
              Offset(-r * .2, r * .5),
              Offset(r * .2, r * .5),
              Offset(r * .2, r * 1.32),
              Offset(0, r * 1.18),
              Offset(-r * .2, r * 1.32),
            ], true),
            p..color = tone,
          )
          ..restore();
      }
    }
    final edge = Path();
    const bumps = 28;
    for (var i = 0; i <= bumps * 8; i++) {
      final a = i / (bumps * 8) * math.pi * 2;
      final d = r * (.955 + .035 * math.cos(a * bumps));
      i == 0
          ? edge.moveTo(d * math.cos(a), d * math.sin(a))
          : edge.lineTo(d * math.cos(a), d * math.sin(a));
    }
    edge.close();
    canvas
      ..drawPath(
        edge.shift(Offset(1.5 - k.dx * 2, 2.5 - k.dy * 2)),
        p..color = const Color(0x4D3A2205),
      )
      ..drawPath(edge, _foil(r, light))
      ..drawCircle(Offset.zero, r * .87, _foil(r, light + math.pi))
      ..drawCircle(Offset.zero, r * .84, _foil(r, light + .5))
      ..drawCircle(Offset.zero, r * .6, _foil(r, light + math.pi))
      ..drawCircle(Offset.zero, r * .575, p..color = _deep);
    _rim(canvas, r);
    _flower(canvas, r * .5, light);
    // The band of light that slides over the foil.
    final at = (k.dx * .95 - k.dy * .6 + math.sin(t * .35) * .28) * r * 1.5;
    canvas
      ..clipPath(edge)
      ..rotate(.6)
      ..drawRect(
        Rect.fromLTRB(at - r * .42, -r * 1.5, at + r * .42, r * 1.5),
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = ui.Gradient.linear(
            Offset(at - r * .42, 0),
            Offset(at + r * .42, 0),
            const [Color(0x00FFF3C2), Color(0x8CFFF3C2), Color(0x00FFF3C2)],
            const [0, .5, 1],
          ),
      )
      ..restore();
    _glint(
      canvas,
      c + Offset(math.cos(light), math.sin(light)) * r * .72,
      r * (.17 + k.distance.clamp(0, 1) * .16),
    );
  }

  Paint _foil(double r, double from) => Paint()
    ..shader = ui.Gradient.sweep(
      Offset.zero,
      const [_pale, _gold, _deep, _gold, _pale, _gold, _deep, _gold, _pale],
      const [0, .13, .3, .42, .5, .6, .74, .9, 1],
      TileMode.clamp,
      0,
      math.pi * 2,
      (Matrix4.rotationZ(from)).storage,
    );

  void _rim(Canvas canvas, double r) {
    if (r < 40) return;
    const words = 'GULMOHAR UNIVERSITY   VANAGIRI   ';
    for (var i = 0; i < words.length; i++) {
      if (words[i] == ' ') continue;
      final glyph = TextPainter(
        text: TextSpan(
          text: words[i],
          style: T.style(r * .16, 800, width: 80, height: 1).tint(_dark),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      canvas
        ..save()
        ..rotate(i / words.length * math.pi * 2 - math.pi * .62)
        ..translate(-glyph.width / 2, -r * .72 - glyph.height / 2);
      glyph.paint(canvas, Offset.zero);
      canvas.restore();
      glyph.dispose();
    }
  }

  /// A gulmohar flower, pressed into the foil.
  void _flower(Canvas canvas, double r, double light) {
    final petal = Path()
      ..moveTo(0, 0)
      ..cubicTo(-r * .12, -r * .4, -r * .52, -r * .62, -r * .34, -r * .92)
      ..cubicTo(-r * .2, -r * 1.08, r * .2, -r * 1.08, r * .34, -r * .92)
      ..cubicTo(r * .52, -r * .62, r * .12, -r * .4, 0, 0);
    final p = Paint();
    for (var i = 0; i < 5; i++) {
      final a = i * math.pi * 2 / 5;
      // Petals that face the light are bright.
      final facing = (math.cos(a - math.pi / 2 - light) + 1) / 2;
      canvas
        ..save()
        ..rotate(a)
        ..drawPath(petal.shift(const Offset(1, 1.6)), p..color = _dark.withValues(alpha: .55))
        ..drawPath(petal, p..color = Color.lerp(_gold, _pale, facing)!)
        ..drawLine(
          Offset(0, -r * .3),
          Offset(0, -r * .8),
          Paint()
            ..strokeWidth = r * .05
            ..strokeCap = StrokeCap.round
            ..color = _deep.withValues(alpha: .7),
        )
        ..restore();
    }
    canvas
      ..drawCircle(Offset.zero, r * .17, p..color = _deep)
      ..drawCircle(Offset(-r * .02, -r * .03), r * .11, p..color = _pale);
  }

  void _glint(Canvas canvas, Offset at, double s) {
    final star = Path()..moveTo(at.dx, at.dy - s);
    for (final (x, y) in [(s, 0.0), (0.0, s), (-s, 0.0), (0.0, -s)]) {
      star.quadraticBezierTo(at.dx, at.dy, at.dx + x, at.dy + y);
    }
    canvas.drawPath(star, Paint()..color = const Color(0xF2FFFFFF));
  }

  @override
  bool shouldRepaint(_SealPainter old) => old.tilt != tilt || old.ribbons != ribbons;
}
