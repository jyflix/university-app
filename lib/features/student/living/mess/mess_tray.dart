import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../../../core/core.dart';

/// The steel tray with what the mess serves at one meal. When the meal is
/// [skipped], the tray lies face down.
class MessTray extends StatelessWidget {
  const MessTray(this.items, {super.key, this.width = 148, this.skipped = false});
  final List<String> items;
  final double width;
  final bool skipped;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: TweenAnimationBuilder<double>(
      tween: Tween(end: skipped ? 1 : 0),
      duration: context.motion(const Duration(milliseconds: 640)),
      curve: Moves.spring,
      builder: (context, t, _) {
        final back = t > .5;
        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, .0022)
            ..rotateX(t * math.pi),
          child: CustomPaint(
            size: Size(width, width * .8),
            painter: _TrayPainter(back ? const [] : items, context.hues.dark),
          ),
        );
      },
    ),
  );
}

class _TrayPainter extends CustomPainter {
  const _TrayPainter(this.items, this.dark);

  /// The food on the tray. Empty while the tray lies face down.
  final List<String> items;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    const edge = 7.0, gap = 5.0;
    // Rice and bread first: they lie in front, in the larger wells.
    final food = [...items.where(isStaple), ...items.where((i) => !isStaple(i))];
    final inner = Rect.fromLTWH(edge, edge, size.width - edge * 2, size.height - edge * 2);
    final half = (inner.width - gap) / 2;
    final low = (inner.height - gap) * .55, high = inner.height - gap - low;
    final wells = switch (food.length) {
      0 => [inner.deflate(9)],
      1 => [inner],
      2 => [
        for (var i = 0; i < 2; i++)
          Rect.fromLTWH(inner.left + i * (half + gap), inner.top, half, inner.height),
      ],
      _ => [
        for (var i = 0; i < 2; i++)
          Rect.fromLTWH(inner.left + i * (half + gap), inner.bottom - low, half, low),
        for (var i = 0; i < 2; i++)
          Rect.fromLTWH(inner.left + i * (half + gap), inner.top, half, high),
      ],
    };
    SteelTrayPainter(wells, dark: dark, corner: 17).paint(canvas, size);
    for (final (i, name) in food.take(wells.length).indexed) {
      paintMessFood(
        canvas,
        name,
        wells[i].center + const Offset(0, .5),
        wells[i].shortestSide / 2 - 1.5,
      );
    }
  }

  @override
  bool shouldRepaint(_TrayPainter old) => old.dark != dark || !listEquals(old.items, items);
}
