import 'dart:ui' show PointMode;

import 'package:flutter/widgets.dart';

import '../campus/blackboards.dart';
import '../campus/store.dart';

/// The colour each stick of chalk leaves on the board.
extension ChalkInk on ChalkColor {
  Color get ink => switch (this) {
    ChalkColor.white => const Color(0xFFFFF4E2),
    ChalkColor.yellow => const Color(0xFFFFDC7A),
    ChalkColor.pink => const Color(0xFFFFB3C0),
    ChalkColor.blue => const Color(0xFF9FD3F2),
  };
}

/// Makes [child] look written in chalk: specks and scratches in the colour of
/// the [board] lie over it, as if the chalk had skipped over a rough surface.
class ChalkGrain extends StatelessWidget {
  const ChalkGrain({super.key, required this.board, required this.child});
  final Color board;
  final Widget child;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(foregroundPainter: ChalkGrainPainter(board), child: child),
  );
}

/// Paints the specks and scratches of [ChalkGrain] over the whole canvas.
class ChalkGrainPainter extends CustomPainter {
  ChalkGrainPainter(this.board);
  final Color board;

  /// The side of the square of specks and scratches that is repeated over the
  /// whole board.
  static const _side = 120.0;
  static final (List<Offset>, List<Offset>) _rough = () {
    final d = Dice(77);
    Offset any() => Offset(d.unit() * _side, d.unit() * _side);
    return (
      [for (var i = 0; i < 560; i++) any()],
      [
        for (var i = 0; i < 62; i++)
          for (final o in [any()]) ...[o, o + Offset(3 + d.unit() * 5, -1.6 - d.unit() * 2)],
      ],
    );
  }();

  @override
  void paint(Canvas canvas, Size size) {
    final (specks, scratches) = _rough;
    final p = Paint()
      ..strokeCap = StrokeCap.round
      ..color = board.withValues(alpha: .62);
    canvas
      ..save()
      ..clipRect(Offset.zero & size);
    for (var y = 0.0; y < size.height; y += _side) {
      for (var x = 0.0; x < size.width; x += _side) {
        canvas
          ..save()
          ..translate(x, y)
          ..drawPoints(PointMode.points, specks, p..strokeWidth = 1.05)
          ..drawPoints(PointMode.lines, scratches, p..strokeWidth = .7)
          ..restore();
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(ChalkGrainPainter old) => old.board != board;
}
