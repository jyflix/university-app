import 'dart:math' as math;

import '../../../core/core.dart';

/// A real pile: one layer per sheet, so a glance tells how long it will take.
class PaperPile extends StatelessWidget {
  const PaperPile(this.count, {super.key, this.max = 40});
  final int count;

  /// The pile never shows more layers than this.
  final int max;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: math.min(count, max).toDouble()),
    duration: context.motion(const Duration(milliseconds: 900)),
    curve: Curves.easeOutCubic,
    builder: (_, v, _) => CustomPaint(
      size: const Size(148, 176),
      painter: _PilePainter(v, count, Paper.white.of(context)),
    ),
  );
}

class _PilePainter extends CustomPainter {
  _PilePainter(this.shown, this.count, this.paper);
  final double shown;
  final int count;
  final Color paper;

  static const _layer = 3.6;

  /// A sheet lying flat, seen from the chair. [at] is the middle of its front
  /// edge.
  Path _sheet(Offset at, double w, double lean) {
    final d = w * .42;
    return Path()
      ..moveTo(at.dx - w / 2, at.dy)
      ..lineTo(at.dx + w / 2, at.dy)
      ..lineTo(at.dx + w / 2 - 15 + lean, at.dy - d)
      ..lineTo(at.dx - w / 2 + 15 + lean, at.dy - d)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width * .84;
    final floor = size.height - 10;
    final p = Paint();
    canvas.drawPath(
      _sheet(Offset(size.width / 2 + 5, floor + 5), w + 8, 0),
      p..color = const Color(0xFF1C1030).withValues(alpha: .13),
    );
    final n = shown.ceil();
    final edge = Color.lerp(paper, const Color(0xFF6B5A8C), .3)!;
    var top = Offset(size.width / 2, floor);
    for (var i = 0; i < n; i++) {
      final d = Dice(i * 31 + count);
      final drop = i == n - 1 ? (1 - (shown - (n - 1))) * 26 : 0.0;
      top = Offset(size.width / 2 + (d.unit() - .5) * 9, floor - i * _layer - drop);
      final s = _sheet(top, w, (d.unit() - .5) * 5);
      canvas
        ..drawPath(s.shift(const Offset(0, 1.7)), p..color = edge)
        ..drawPath(
          s,
          p..color = i.isEven ? paper : Color.lerp(paper, const Color(0xFFE9E2F2), .6)!,
        );
    }
    if (n == 0) return;
    // Writing on the top sheet.
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF2A3F9E).withValues(alpha: .55);
    for (var i = 0; i < 4; i++) {
      final y = top.dy - 8 - i * 9.0;
      canvas.drawLine(
        Offset(top.dx - w * (.38 - i * .022), y),
        Offset(top.dx + w * (i == 2 ? .02 : .2 - i * .03), y),
        pen,
      );
    }
    // The red pen rests on it.
    canvas
      ..save()
      ..translate(top.dx + w * .27, top.dy - 22)
      ..rotate(-.62)
      ..drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(-28, -2.6, 50, 6.2), const Radius.circular(3)),
        p..color = const Color(0xFF1C1030).withValues(alpha: .15),
      )
      ..drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(-28, -4.6, 50, 6.2), const Radius.circular(3)),
        p..color = const Color(0xFFC4302B),
      )
      ..drawRect(const Rect.fromLTWH(8, -4.6, 3, 6.2), p..color = const Color(0xFFFFD9A0))
      ..drawPath(
        Path()
          ..moveTo(-28, -4)
          ..lineTo(-36, -1.5)
          ..lineTo(-28, 1)
          ..close(),
        p..color = const Color(0xFF241C30),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_PilePainter old) =>
      old.shown != shown || old.count != count || old.paper != paper;
}
