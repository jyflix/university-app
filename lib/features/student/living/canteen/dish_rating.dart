import 'dart:math' as math;

import '../../../../core/core.dart';

/// Rates an order from 1 to 5 with the petals of a gulmohar flower. Touch the
/// petal you mean, or go around the flower with a finger, and the petals open
/// one after another.
class DishRating extends StatefulWidget {
  const DishRating({super.key, required this.value, required this.onRate});

  /// The rating so far, 1 to 5, or null when there is none.
  final int? value;

  /// Called with the number of petals when the finger leaves the flower.
  final ValueChanged<int> onRate;

  static const words = [
    'Left most of it',
    'It was food',
    'All right',
    'Good',
    'I would queue for it again',
  ];

  @override
  State<DishRating> createState() => _DishRatingState();
}

class _DishRatingState extends State<DishRating> {
  static const _size = 208.0;
  late int _petals = widget.value ?? 0;

  void _touch(Offset at) {
    final d = at - const Offset(_size / 2, _size / 2);
    if (d.distance < 16) return;
    final turn = (math.atan2(d.dy, d.dx) + math.pi / 2 + math.pi / 5) % (math.pi * 2);
    _set((turn / (math.pi * 2 / 5)).floor() + 1);
  }

  void _set(int n) {
    if (n == _petals) return;
    Buzz.tick(context);
    setState(() => _petals = n.clamp(1, 5));
  }

  void _done() {
    if (_petals == 0) return;
    widget.onRate(_petals);
    if (_petals == 5) PetalBurst.fire(context, Flowers.gulmohar);
  }

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    return Semantics(
      slider: true,
      label: 'Petals',
      value: _petals == 0 ? 'Not rated' : '$_petals of 5, ${DishRating.words[_petals - 1]}',
      increasedValue: '${math.min(5, _petals + 1)} of 5',
      decreasedValue: '${math.max(1, _petals - 1)} of 5',
      onIncrease: () {
        _set(math.min(5, _petals + 1));
        _done();
      },
      onDecrease: () {
        _set(math.max(1, _petals - 1));
        _done();
      },
      child: ExcludeSemantics(
        child: Column(
          children: [
            GestureDetector(
              onTapDown: (d) => _touch(d.localPosition),
              onTapUp: (_) => _done(),
              onPanUpdate: (d) => _touch(d.localPosition),
              onPanEnd: (_) => _done(),
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: _petals.toDouble()),
                duration: context.motion(const Duration(milliseconds: 520)),
                curve: Moves.spring,
                builder: (_, open, _) => CustomPaint(
                  size: const Size.square(_size),
                  painter: _PetalsPainter(open, h.well, h.line),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Swap(
              alignment: Alignment.center,
              child: Text(
                _petals == 0 ? 'Touch a petal' : DishRating.words[_petals - 1],
                key: ValueKey(_petals),
                textAlign: TextAlign.center,
                style: T.lead.size(18).tint(_petals == 0 ? h.inkSoft : h.ink),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PetalsPainter extends CustomPainter {
  _PetalsPainter(this.open, this.bud, this.line);

  /// How many petals are in colour. With a fraction, the last one is still
  /// opening.
  final double open;
  final Color bud;
  final Color line;

  @override
  void paint(Canvas canvas, Size size) {
    const flower = Flowers.gulmohar;
    final r = size.width / 2;
    canvas.translate(r, r);
    for (var i = 0; i < 5; i++) {
      final t = (open - i).clamp(0.0, 1.15);
      canvas
        ..save()
        ..rotate(i * math.pi * 2 / 5);
      final blank = petalPath(flower, r * .86, wide: .92);
      canvas
        ..drawPath(blank, Paint()..color = bud)
        ..drawPath(
          blank,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5
            ..color = line,
        );
      if (t > .01) {
        final petal = petalPath(flower, r * .92 * (.3 + .7 * t), wide: .5 + .5 * t);
        canvas
          ..drawPath(
            petal,
            Paint()
              ..shader = RadialGradient(
                colors: [
                  i == 0 ? flower.crownBase : flower.base,
                  i == 0 ? flower.crownEdge : flower.edge,
                ],
                stops: const [.12, .85],
              ).createShader(Rect.fromCircle(center: Offset.zero, radius: r * .92)),
          )
          ..drawPath(
            petalPath(flower, r * .92 * (.3 + .7 * t), wide: .5 + .5 * t, half: 1),
            Paint()..color = const Color(0x1F5B0F0A),
          );
      }
      canvas.restore();
    }
    canvas.drawCircle(Offset.zero, r * .08, Paint()..color = flower.coreColor);
  }

  @override
  bool shouldRepaint(_PetalsPainter old) => old.open != open || old.bud != bud || old.line != line;
}
