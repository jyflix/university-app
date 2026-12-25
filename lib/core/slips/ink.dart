import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../campus/outpass.dart' show Handwriting;

/// The colour ink dries to, and the brighter one it has while wet.
const dryInk = Color(0xFF1B2E8A), wetInk = Color(0xFF2B49D8);

/// Draws handwriting the way it was written: thick where the finger was slow.
void paintInk(Canvas canvas, Handwriting ink, Color color) {
  final p = Paint()
    ..strokeCap = StrokeCap.round
    ..color = color;
  Offset at((double, double, double) point) => Offset(point.$1, point.$2);
  for (final s in ink) {
    if (s.isEmpty) continue;
    if (s.length < 3) {
      canvas.drawCircle(at(s.first), s.first.$3 * .7, p);
      continue;
    }
    // Curves from middle to middle, in short pieces so the width can change.
    var from = at(s.first);
    var wide = s.first.$3;
    for (var i = 1; i < s.length - 1; i++) {
      final bend = at(s[i]), w = s[i].$3;
      final to = (bend + at(s[i + 1])) / 2;
      final n = ((to - from).distance / 3).ceil().clamp(2, 9);
      var last = from;
      for (var k = 1; k <= n; k++) {
        final t = k / n;
        final o = Offset.lerp(Offset.lerp(from, bend, t), Offset.lerp(bend, to, t), t)!;
        canvas.drawLine(last, o, p..strokeWidth = wide + (w - wide) * t);
        last = o;
      }
      from = to;
      wide = w;
    }
    canvas.drawLine(from, at(s.last), p..strokeWidth = math.max(1, wide * .7));
  }
}

/// Handwriting on a slip, scaled to fit its line.
class InkMark extends StatelessWidget {
  const InkMark(this.ink, {super.key, this.size = const Size(132, 44)});
  final Handwriting ink;
  final Size size;

  @override
  Widget build(BuildContext context) => RepaintBoundary(child: CustomPaint(size: size, painter: _InkPainter(ink)));
}

class _InkPainter extends CustomPainter {
  _InkPainter(this.ink);
  final Handwriting ink;

  Rect _bounds() {
    var left = double.infinity, top = double.infinity, right = -double.infinity, bottom = -double.infinity;
    for (final s in ink) {
      for (final (x, y, _) in s) {
        left = math.min(left, x - 2);
        top = math.min(top, y - 2);
        right = math.max(right, x + 2);
        bottom = math.max(bottom, y + 2);
      }
    }
    return Rect.fromLTRB(left, top, right, bottom);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (ink.every((s) => s.isEmpty)) return;
    final from = _bounds();
    final k = math.min(1.0, math.min(size.width / from.width, size.height / from.height));
    canvas
      ..save()
      ..translate(0, size.height - from.height * k)
      ..scale(k)
      ..translate(-from.left, -from.top);
    paintInk(canvas, ink, dryInk);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_InkPainter old) => old.ink != ink;
}
