import 'package:flutter/widgets.dart';

import 'ambient.dart';

/// Paints something that keeps moving with the campus's breath, without a
/// painter class for every small picture. [of] says when the picture itself is
/// a different one.
class LivePaint extends StatelessWidget {
  const LivePaint(this.paint, {super.key, required this.of, this.size = Size.infinite});
  final void Function(Canvas canvas, Size size, double time) paint;

  /// Everything [paint] reads. The picture is redrawn when it changes.
  final Object of;
  final Size size;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(size: size, painter: _LivePainter(paint, of, Ambient.of(context))),
  );
}

class _LivePainter extends CustomPainter {
  _LivePainter(this.draw, this.of, this.time) : super(repaint: time);
  final void Function(Canvas canvas, Size size, double time) draw;
  final Object of;
  final ValueNotifier<double> time;

  @override
  void paint(Canvas canvas, Size size) => draw(canvas, size, time.value);

  @override
  bool shouldRepaint(_LivePainter old) => old.of != of;
}
