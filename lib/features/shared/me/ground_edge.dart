import '../../../core/core.dart';

/// The rolling line where a scene turns into the page.
class GroundEdge extends StatelessWidget {
  const GroundEdge({super.key});

  @override
  Widget build(BuildContext context) => Positioned(
    left: 0,
    right: 0,
    bottom: -1,
    height: 34,
    child: IgnorePointer(child: CustomPaint(painter: _GroundEdge(context.hues.ground))),
  );
}

class _GroundEdge extends CustomPainter {
  _GroundEdge(this.ground);
  final Color ground;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, b = size.height;
    canvas.drawPath(
      Path()
        ..moveTo(0, b * .4)
        ..cubicTo(w * .2, b * .9, w * .38, b * .8, w * .55, b * .42)
        ..cubicTo(w * .7, b * .1, w * .88, b * .2, w, b * .56)
        ..lineTo(w, b)
        ..lineTo(0, b)
        ..close(),
      Paint()..color = ground,
    );
  }

  @override
  bool shouldRepaint(_GroundEdge old) => old.ground != ground;
}
