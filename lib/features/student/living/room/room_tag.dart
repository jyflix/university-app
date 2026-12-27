import 'dart:math' as math;

import '../../../../core/core.dart';

/// Lays out the words on the paper tags once and keeps them.
class TagInk {
  final _words = <(String, double), TextPainter>{};

  TextPainter of(String text, double size) => _words.putIfAbsent(
    (text, size),
    () => TextPainter(
      text: TextSpan(text: text, style: T.figureSmall.size(size).weight(700).tint(Hues.slipInk)),
      textDirection: TextDirection.ltr,
    )..layout(),
  );

  void dispose() {
    for (final p in _words.values) {
      p.dispose();
    }
  }
}

/// Draws a paper tag on a string that hangs from [hook], turned by [angle] in
/// radians. [string] is the length of the string, and [side] the share of the tag
/// that is to the left of it.
void paintTag(
  Canvas canvas,
  Offset hook,
  TextPainter words,
  Color paper, {
  double angle = 0,
  double string = 9,
  double side = .22,
  Color thread = const Color(0xFFFFF4E2),
}) {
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
    ..drawPath(
      shape.shift(const Offset(1, 2)),
      Paint()..color = const Color(0xFF1C1030).withValues(alpha: .24),
    )
    ..drawPath(shape, Paint()..color = paper)
    ..drawLine(
      Offset.zero,
      Offset(0, string + 3.4),
      Paint()
        ..strokeWidth = 1.2
        ..strokeCap = StrokeCap.round
        ..color = thread,
    );
  words.paint(canvas, Offset(box.left + 7.5, box.top + 4));
  canvas.restore();
}

/// Draws up to three bills under one red pin, which is at the origin. The front
/// one carries the [words]. [u] is the drawing unit of the room.
void paintBills(
  Canvas canvas,
  int count,
  TextPainter words,
  double u, {
  required Color paper,
  required Color Function(Color, [double]) tone,
  double sway = 0,
}) {
  final page = Rect.fromLTWH(
    -math.max(18 * u, words.width / 2 + 7),
    -4 * u,
    math.max(36 * u, words.width + 14),
    43 * u,
  );
  final line = Paint()
    ..strokeWidth = 1.5 * u
    ..strokeCap = StrokeCap.round
    ..color = tone(const Color(0xFF3E5F8C), .4).withValues(alpha: .7);
  for (var i = math.min(count, 3) - 1; i >= 0; i--) {
    canvas
      ..save()
      ..translate(i * 7 * u, i * 2.4 * u)
      ..rotate(const [-.04, .09, -.13][i] + sway * (1 + i * .4))
      ..drawRect(
        page.shift(const Offset(1.5, 2.5)),
        Paint()..color = const Color(0xFF2A1A3E).withValues(alpha: .18),
      )
      ..drawRect(
        page,
        Paint()..color = i == 0 ? paper : Color.lerp(paper, const Color(0xFF3E5F8C), .24)!,
      );
    if (i == 0) {
      words.paint(canvas, Offset(-words.width / 2, 3 * u + 1));
      for (var y = 3 * u + words.height + 4; y < page.bottom - 3.4 * u; y += 5.6 * u) {
        canvas.drawLine(Offset(page.left + 6 * u, y), Offset(page.right - 6 * u, y), line);
      }
    }
    canvas.restore();
  }
  canvas
    ..drawCircle(Offset.zero, 3 * u, Paint()..color = tone(const Color(0xFFD42A1C), .5))
    ..drawCircle(
      Offset(-1 * u, -.8 * u),
      1 * u,
      Paint()..color = tone(const Color(0xFFFFB4A6), .5),
    );
}

/// Draws parcels that stand on the origin. The lowest is wide enough for the
/// [words] on its label. [u] is the drawing unit of the room.
void paintParcels(
  Canvas canvas,
  int count,
  TextPainter words,
  double u, {
  required Color label,
  required Color Function(Color, [double]) tone,
}) {
  void box(Rect r) => canvas
    ..drawRRect(
      RRect.fromRectAndRadius(r, Radius.circular(2 * u)),
      Paint()..color = tone(const Color(0xFFCE9A5E), .15),
    )
    ..drawRect(
      Rect.fromLTRB(r.right - r.width * .2, r.top, r.right, r.bottom),
      Paint()..color = tone(const Color(0xFFAF7B43), .15),
    )
    ..drawRect(
      Rect.fromLTWH(r.left + r.width * .3, r.top, 6 * u, r.height),
      Paint()..color = tone(const Color(0xFFF0D3A0), .15),
    );

  final w = math.max(46 * u, words.width + 18), h = math.max(33 * u, words.height + 13);
  if (count > 1) box(Rect.fromLTWH(-w * .34, -h - 19 * u, w * .7, 19 * u));
  box(Rect.fromLTWH(-w / 2, -h, w, h));
  final paper = Rect.fromCenter(
    center: Offset(-1, -h / 2 + 2),
    width: words.width + 10,
    height: words.height + 3,
  );
  canvas
    ..save()
    ..rotate(-.03)
    ..drawRRect(RRect.fromRectAndRadius(paper, const Radius.circular(2)), Paint()..color = label);
  words.paint(canvas, Offset(-1 - words.width / 2, -h / 2 + 2 - words.height / 2));
  canvas.restore();
}
