import 'dart:math' as math;

import '../core.dart';

/// A rating from one to five as a flower with five petals. Touching a petal
/// leaves that many on the flower, touching the last one takes it off, and
/// touching a gap puts petals back. One petal always stays.
class PetalRating extends StatelessWidget {
  const PetalRating({super.key, required this.value, this.onChanged, this.size = 150});
  final int value;

  /// Called with the new rating. When it is null, the flower only shows [value]
  /// and cannot be touched.
  final ValueChanged<int>? onChanged;
  final double size;

  static const words = ['', 'Barely holds', 'It will do', 'Fine', 'Good work', 'Better than new'];

  void _touch(BuildContext context, Offset at) {
    final o = at - Offset(size / 2, size / 2);
    if (o.distance < size * .1) return;
    // Petal 1 points up and the rest follow clockwise.
    final turn = (math.atan2(o.dx, -o.dy) / (2 * math.pi)) % 1;
    final petal = (turn * 5).round() % 5 + 1;
    Buzz.tick(context);
    onChanged!(petal == value ? math.max(1, value - 1) : petal);
  }

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final flower = SizedBox.square(
      dimension: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (var i = 0; i < 5; i++)
            TweenAnimationBuilder<double>(
              tween: Tween(end: i < value ? 0 : 1),
              duration: context.motion(Duration(milliseconds: i < value ? 420 : 760)),
              curve: i < value ? Moves.bouncy : Curves.easeIn,
              builder: (_, gone, _) => CustomPaint(
                size: Size.square(size),
                painter: _PetalPainter(i, gone, h.bloom, h.line, h.pollen),
              ),
            ),
          Center(
            child: Container(
              width: size * .17,
              height: size * .17,
              decoration: BoxDecoration(
                color: h.pollen,
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFFFFF4E2), width: 3),
              ),
            ),
          ),
        ],
      ),
    );
    if (onChanged == null) {
      return Semantics(
        label: '$value petals out of 5',
        child: ExcludeSemantics(child: flower),
      );
    }
    return Semantics(
      slider: true,
      label: 'Your rating',
      value: '$value out of 5, ${words[value]}',
      increasedValue: value < 5 ? '${value + 1} out of 5' : null,
      decreasedValue: value > 1 ? '${value - 1} out of 5' : null,
      onIncrease: value < 5 ? () => onChanged!(value + 1) : null,
      onDecrease: value > 1 ? () => onChanged!(value - 1) : null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (d) => _touch(context, d.localPosition),
        child: flower,
      ),
    );
  }
}

/// One petal. [gone] runs from 0, in place, to 1, fallen. Its outline stays.
class _PetalPainter extends CustomPainter {
  _PetalPainter(this.index, this.gone, this.color, this.rest, this.pollen);
  final int index;
  final double gone;
  final Color color;
  final Color rest;
  final Color pollen;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2;
    final petal = Path()
      ..moveTo(0, -r * .08)
      ..cubicTo(-r * .56, -r * .34, -r * .5, -r * .98, -r * .08, -r * .93)
      ..quadraticBezierTo(0, -r * .86, r * .08, -r * .93)
      ..cubicTo(r * .5, -r * .98, r * .56, -r * .34, 0, -r * .08)
      ..close();
    final angle = index * 2 * math.pi / 5;
    canvas
      ..save()
      ..translate(r, r)
      ..save()
      ..rotate(angle)
      ..scale(.94)
      ..drawPath(
        petal,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = rest,
      )
      ..restore();
    final g = gone.clamp(-.2, 1.0);
    if (g < 1) {
      final alpha = (1 - g).clamp(0.0, 1.0);
      canvas
        ..translate(math.sin(g * 5) * 14, g * r * 1.1)
        ..rotate(angle + g * 1.5)
        ..scale((1 - g * .25) * .98)
        ..drawPath(petal, Paint()..color = color.withValues(alpha: alpha));
      final vein = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * .022
        ..strokeCap = StrokeCap.round
        ..color = pollen.withValues(alpha: .8 * alpha);
      for (final s in const [-.13, 0.0, .13]) {
        canvas.drawLine(
          Offset(s * r * .5, -r * .3),
          Offset(s * r * 1.3, -r * (s == 0 ? .66 : .58)),
          vein,
        );
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PetalPainter old) =>
      old.gone != gone || old.color != color || old.rest != rest;
}
