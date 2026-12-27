import 'dart:math' as math;

import '../../../core/core.dart';

/// The registrar's seal press, seen from straight above: a die at the end of a
/// screw, turned by a brass wheel with two handles.
///
/// [down] runs from 0, hanging over the paper, to 1, as far as it goes. It
/// touches the paper at [PressPainter.touch]; from there the gold spreads.
/// [away] from 0 to 1 is the press leaving after its work.
class PressPainter extends CustomPainter {
  PressPainter({required this.down, required this.away, required this.dark})
    : super(repaint: Listenable.merge([down, away]));
  final Animation<double> down;
  final Animation<double> away;
  final bool dark;

  static const touch = .48;

  static const _brass = Color(0xFFE3AC43),
      _pale = Color(0xFFFFE3A0),
      _deep = Color(0xFFA87226),
      _iron = Color(0xFF2B1B36),
      _ironLight = Color(0xFF54405F),
      _grip = Color(0xFFB72A63),
      _gripDeep = Color(0xFF7F1A45);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero), r = size.width / 2;
    final t = down.value, gone = Curves.easeInCubic.transform(away.value);
    if (gone >= 1) return;
    final fall = Curves.easeIn.transform((t / touch).clamp(0.0, 1.0));
    final squeeze = ((t - touch) / (1 - touch)).clamp(0.0, 1.0);
    _gold(canvas, c, r, squeeze);
    // How high the press hangs. The higher, the larger it looks.
    final high = (1 - fall) * .9 + gone * 1.8;
    final at = c + Offset(high * r * .16, -high * r * .3) + Offset(gone * r * 3.4, -gone * r * 2.6);
    final scale = 1 + high * .2 - squeeze * .025;
    final turn = -.5 + fall * 5.2 + squeeze * 1.3 - away.value * 3;
    Color on(Color color) => dark ? Color.lerp(color, const Color(0xFF1E1230), .16)! : color;
    final p = Paint();
    void shape(void Function(Paint paint, bool shadow) draw, {required bool turns}) {
      canvas
        ..save()
        ..translate(at.dx + 4 + high * 16, at.dy + 5 + high * 30)
        ..scale(scale);
      if (turns) canvas.rotate(turn);
      draw(
        p..color = const Color(0xFF150A1E).withValues(alpha: .34 - math.min(.16, high * .1)),
        true,
      );
      canvas
        ..restore()
        ..save()
        ..translate(at.dx, at.dy)
        ..scale(scale);
      if (turns) canvas.rotate(turn);
      draw(p, false);
      canvas.restore();
    }

    // The die, a little larger than the seal it leaves.
    shape((p, shadow) {
      canvas.drawCircle(Offset.zero, r * .69, shadow ? p : (p..color = on(_iron)));
      if (shadow) return;
      canvas
        ..drawCircle(Offset.zero, r * .61, p..color = on(_ironLight))
        ..drawCircle(Offset.zero, r * .53, p..color = on(_iron));
    }, turns: false);
    // The wheel on the screw.
    shape((p, shadow) {
      final bar = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: r * 2.06, height: r * .2),
        Radius.circular(r * .1),
      );
      final cross = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: r * .15, height: r * 1.02),
        Radius.circular(r * .07),
      );
      final rim = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * .13
        ..color = shadow ? p.color : on(_brass);
      canvas
        ..drawRRect(cross, shadow ? p : (p..color = on(_deep)))
        ..drawCircle(Offset.zero, r * .52, rim)
        ..drawRRect(bar, shadow ? p : (p..color = on(_brass)));
      for (final side in const [-1.0, 1.0]) {
        final knob = Offset(side * r * .98, 0);
        canvas.drawCircle(knob, r * .2, shadow ? p : (p..color = on(_gripDeep)));
        if (shadow) continue;
        canvas
          ..drawCircle(knob - Offset(r * .015, r * .02), r * .17, p..color = on(_grip))
          ..drawCircle(
            knob - Offset(r * .06, r * .07),
            r * .045,
            p..color = on(const Color(0xFFFFD9E7)),
          );
      }
      if (shadow) return;
      canvas
        ..drawLine(
          Offset(-r * .74, -r * .055),
          Offset(r * .74, -r * .055),
          Paint()
            ..color = on(_pale)
            ..strokeWidth = r * .03
            ..strokeCap = StrokeCap.round,
        )
        ..drawCircle(Offset.zero, r * .23, p..color = on(_deep))
        ..drawCircle(Offset.zero, r * .17, p..color = on(_pale));
    }, turns: true);
    // The highlight on the rim does not turn with the wheel.
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..scale(scale)
      ..drawArc(
        Rect.fromCircle(center: Offset.zero, radius: r * .53),
        -2.7,
        .9,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * .035
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xFFFFF4E2),
      )
      ..restore();
  }

  /// Soft gold that comes out under the die, first here and there, then all
  /// the way round.
  void _gold(Canvas canvas, Offset c, double r, double squeeze) {
    if (squeeze <= 0 || away.value > 0) return;
    final edge = Path();
    const steps = 84;
    for (var i = 0; i <= steps; i++) {
      final a = i / steps * math.pi * 2;
      final eager = .5 + .5 * math.sin(a * 5 + 1.3) * math.cos(a * 2);
      final d =
          r *
          (.6 +
              .22 * Curves.easeOut.transform((squeeze * (1.1 + eager * .7)).clamp(0.0, 1.0)) +
              .012 * math.cos(a * 28));
      final at = c + Offset(math.cos(a), math.sin(a)) * d;
      i == 0 ? edge.moveTo(at.dx, at.dy) : edge.lineTo(at.dx, at.dy);
    }
    edge.close();
    canvas
      ..drawPath(edge.shift(const Offset(1.5, 3)), Paint()..color = const Color(0x553A2205))
      ..drawPath(edge, Paint()..color = const Color(0xFFF1BE3E))
      ..drawPath(
        edge,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4
          ..color = const Color(0xFFFFE9A8),
      );
  }

  @override
  bool shouldRepaint(PressPainter old) => old.dark != dark;
}
