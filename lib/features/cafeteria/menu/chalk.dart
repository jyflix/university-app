import 'dart:math' as math;
import 'dart:ui' show PointMode;

import '../../../core/core.dart';

/// The slate in the kitchen passage and the chalks that lie under it.
abstract final class Chalk {
  static Color board(bool dark) => dark ? const Color(0xFF15211F) : const Color(0xFF243B36);
  static const white = Color(0xFFF6F2E6), soft = Color(0xFFB9CBC3), yellow = Color(0xFFFFD76A), pink = Color(0xFFFFA9B8), blue = Color(0xFF9FD3F2), green = Color(0xFFA9E08F), red = Color(0xFFFF9C86);

  static Color of(MenuSection s) => switch (s) {
        MenuSection.breakfast => yellow,
        MenuSection.meals => pink,
        MenuSection.snacks => green,
        MenuSection.drinks => blue,
      };
}

/// Lets the slate show through whatever is written on it.
class ChalkGrain extends StatelessWidget {
  const ChalkGrain({super.key, required this.board, required this.child});
  final Color board;
  final Widget child;

  @override
  Widget build(BuildContext context) => CustomPaint(foregroundPainter: _GrainPainter(board), child: child);
}

class _GrainPainter extends CustomPainter {
  _GrainPainter(this.board);
  final Color board;

  /// One square of specks, laid side by side.
  static const _side = 120.0;
  static final List<Offset> _specks = [
    for (final d in [Dice(77)])
      for (var i = 0; i < 640; i++) Offset(d.unit() * _side, d.unit() * _side),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1
      ..color = board.withValues(alpha: .6);
    canvas
      ..save()
      ..clipRect(Offset.zero & size);
    for (var y = 0.0; y < size.height; y += _side) {
      for (var x = 0.0; x < size.width; x += _side) {
        canvas
          ..save()
          ..translate(x, y)
          ..drawPoints(PointMode.points, _specks, p)
          ..restore();
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_GrainPainter old) => old.board != board;
}

/// A line drawn by hand: never quite straight, a little rough.
Path chalkLine(Offset a, Offset b, {int seed = 1, double rough = 1.4}) {
  final d = Dice(seed);
  final n = math.max(2, ((b - a).distance / 22).round());
  final p = Path()..moveTo(a.dx, a.dy);
  for (var i = 1; i <= n; i++) {
    final o = Offset.lerp(a, b, i / n)!;
    p.lineTo(o.dx + (d.unit() - .5) * rough, o.dy + (d.unit() - .5) * rough * 2);
  }
  return p;
}

/// Strokes [path] twice, so it looks pressed on.
void drawChalk(Canvas canvas, Path path, Color color, double wide) {
  final p = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  canvas
    ..drawPath(path, p..strokeWidth = wide
      ..color = color.withValues(alpha: .5))
    ..drawPath(path, p..strokeWidth = wide * .55
      ..color = color);
}

/// A frame drawn round something important.
class ChalkFrame extends CustomPainter {
  ChalkFrame(this.color, {this.dashed = false});
  final Color color;
  final bool dashed;

  @override
  void paint(Canvas canvas, Size size) {
    final r = (Offset.zero & size).deflate(3);
    if (dashed) {
      final p = Paint()
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round
        ..color = color.withValues(alpha: .7);
      void dashes(Offset a, Offset b) {
        final n = ((b - a).distance / 14).floor();
        for (var i = 0; i < n; i++) {
          canvas.drawLine(Offset.lerp(a, b, i / n)!, Offset.lerp(a, b, (i + .5) / n)!, p);
        }
      }

      dashes(r.topLeft, r.topRight);
      dashes(r.topRight, r.bottomRight);
      dashes(r.bottomRight, r.bottomLeft);
      dashes(r.bottomLeft, r.topLeft);
      return;
    }
    for (final (i, (a, b)) in [(r.topLeft + const Offset(-3, 0), r.topRight + const Offset(2, 1)), (r.topRight + const Offset(0, -3), r.bottomRight + const Offset(-1, 2)), (r.bottomRight + const Offset(3, 0), r.bottomLeft + const Offset(-2, -1)), (r.bottomLeft + const Offset(1, 3), r.topLeft + const Offset(0, -2))].indexed) {
      drawChalk(canvas, chalkLine(a, b, seed: i + 3), color, 3.4);
    }
  }

  @override
  bool shouldRepaint(ChalkFrame old) => old.color != color || old.dashed != dashed;
}

/// The tray under the board, with what is left of the chalk and the duster.
class ChalkTray extends CustomPainter {
  const ChalkTray();

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height - 16;
    void piece(double x, double w, Color c, double turn) => canvas
      ..save()
      ..translate(x, y - 5)
      ..rotate(turn)
      ..drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(0, -4, w, 8), const Radius.circular(3)), Paint()..color = c)
      ..drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(0, 1, w, 3), const Radius.circular(2)), Paint()..color = const Color(0x22000000))
      ..restore();
    piece(26, 34, Chalk.white, 0);
    piece(72, 22, Chalk.pink, -.05);
    piece(108, 28, Chalk.yellow, .03);
    final d = size.width - 92;
    canvas
      ..drawRRect(RRect.fromLTRBR(d, y - 12, d + 62, y - 1, const Radius.circular(2)), Paint()..color = const Color(0xFFD9C9B0))
      ..drawRRect(RRect.fromLTRBR(d - 2, y - 26, d + 64, y - 11, const Radius.circular(5)), Paint()..color = const Color(0xFFB5683C))
      ..drawRRect(RRect.fromLTRBR(d + 4, y - 23, d + 58, y - 20, const Radius.circular(2)), Paint()..color = const Color(0xFFD08853))
      ..drawRRect(RRect.fromLTRBR(0, y, size.width, y + 12, const Radius.circular(4)), Paint()..color = const Color(0xFF9A5A35))
      ..drawRRect(RRect.fromLTRBR(0, y, size.width, y + 4, const Radius.circular(3)), Paint()..color = const Color(0xFFC47C4B));
  }

  @override
  bool shouldRepaint(ChalkTray old) => false;
}
