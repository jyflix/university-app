import '../../../../core/core.dart';

/// Lays out the words on the paper tags once and keeps them.
class TagInk {
  final _words = <(String, double), TextPainter>{};

  TextPainter of(String text, double size) => _words.putIfAbsent(
      (text, size),
      () => TextPainter(
            text: TextSpan(text: text, style: T.figureSmall.size(size).weight(700).tint(Hues.slipInk)),
            textDirection: TextDirection.ltr,
          )..layout());

  void dispose() {
    for (final p in _words.values) {
      p.dispose();
    }
  }
}

/// A paper tag on a string, hanging from [hook] and swinging by [angle].
/// [side] is the part of its width that hangs left of the string.
void paintTag(Canvas canvas, Offset hook, TextPainter words, Color paper, {double angle = 0, double string = 9, double side = .22, Color thread = const Color(0xFFFFF4E2)}) {
  final w = words.width + 15, h = words.height + 7;
  final box = Rect.fromLTWH(-w * side, string, w, h);
  final shape = Path()
    ..addRRect(RRect.fromRectAndRadius(box, const Radius.circular(3.5)))
    ..addOval(Rect.fromCircle(center: Offset(0, string + 3.4), radius: 1.5))
    ..fillType = PathFillType.evenOdd;
  canvas
    ..save()
    ..translate(hook.dx, hook.dy)
    ..rotate(angle)
    ..drawPath(shape.shift(const Offset(1, 2)), Paint()..color = const Color(0xFF1C1030).withValues(alpha: .24))
    ..drawPath(shape, Paint()..color = paper)
    ..drawLine(Offset.zero, Offset(0, string + 3.4), Paint()
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round
      ..color = thread);
  words.paint(canvas, Offset(box.left + 7.5, box.top + 4));
  canvas.restore();
}
