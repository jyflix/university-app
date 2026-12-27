import 'dart:math' as math;

import '../../../../core/core.dart';

/// The sign that somebody is writing: three petals of their flower that open
/// one after the other.
class TypingPetals extends StatelessWidget {
  const TypingPetals(this.role, {super.key, this.size = 17});
  final Role role;

  /// Length of a petal.
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Typing',
    child: RepaintBoundary(
      child: CustomPaint(
        size: Size(size * 3, size * 1.1),
        painter: _TypingPainter(
          RoleLook.of(role).flower,
          context.hues.inkSoft,
          size,
          Ambient.of(context),
        ),
      ),
    ),
  );
}

class _TypingPainter extends CustomPainter {
  _TypingPainter(this.flower, this.rim, this.petal, this.time) : super(repaint: time);
  final BlossomSpec flower;
  final Color rim;
  final double petal;
  final ValueNotifier<double> time;
  // A simpler shape than the real petal, whose details would be lost at this
  // size.
  late final Path _shape = Path()
    ..cubicTo(-petal * .5, -petal * .3, -petal * .42, -petal, 0, -petal)
    ..cubicTo(petal * .42, -petal, petal * .5, -petal * .3, 0, 0);

  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint()..color = flower.edge;
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .8
      ..color = rim.withValues(alpha: .45);
    for (var i = 0; i < 3; i++) {
      final wave = math.sin(time.value * 5.4 - i * .95);
      final open = .62 + .38 * math.max(0, wave);
      canvas
        ..save()
        ..translate(size.width * (i + .5) / 3, size.height)
        ..rotate((i - 1) * .28)
        ..scale(open)
        ..drawPath(_shape, fill)
        ..drawPath(_shape, edge)
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_TypingPainter old) => old.flower != flower || old.rim != rim;
}
