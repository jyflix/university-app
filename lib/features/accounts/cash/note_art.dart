import 'dart:math' as math;

import '../../../core/core.dart';

/// The colour of each note.
Color noteColor(int value) => switch (value) {
  500 => const Color(0xFFA9B0A4),
  200 => const Color(0xFFF3A93B),
  100 => const Color(0xFFB49AD8),
  50 => const Color(0xFF55B9CE),
  20 => const Color(0xFFB9C94E),
  _ => const Color(0xFFC08A5E),
};

/// A note lying flat, seen from above.
class NotePicture extends StatelessWidget {
  const NotePicture(this.value, {super.key, this.width = 74});
  final int value;
  final double width;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '${Fmt.rupees(value)} note',
    child: CustomPaint(
      size: Size(width, width * .46),
      painter: _NotePainter(value, dark: context.hues.dark),
    ),
  );
}

class _NotePainter extends CustomPainter {
  _NotePainter(this.value, {required this.dark});
  final int value;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) => paintNote(
    canvas,
    size,
    value,
    (c) => dark ? Color.lerp(c, const Color(0xFF1E1030), .16)! : c,
  );

  @override
  bool shouldRepaint(_NotePainter old) => old.value != value || old.dark != dark;
}

/// Paints a note of [value] rupees, with a gulmohar flower where a real one has
/// its portrait. [on] turns each colour into the one for the present light.
void paintNote(Canvas canvas, Size size, int value, Color Function(Color) on) {
  final base = noteColor(value), w = size.width, h = size.height;
  final deep = on(Color.lerp(base, const Color(0xFF2A1A3E), .42)!);
  final p = Paint();
  canvas
    ..drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(h * .07)),
      p..color = on(base),
    )
    ..drawRRect(
      RRect.fromRectAndRadius((Offset.zero & size).deflate(h * .08), Radius.circular(h * .05)),
      p..color = on(Color.lerp(base, const Color(0xFFFFFFFF), .34)!),
    )
    ..drawRect(Rect.fromLTWH(w * .84, h * .08, w * .05, h * .84), p..color = on(base))
    ..drawCircle(Offset(w * .6, h * .5), h * .31, p..color = on(base));
  for (var i = 0; i < 5; i++) {
    final a = i * math.pi * 2 / 5 - math.pi / 2;
    canvas.drawCircle(
      Offset(w * .6 + math.cos(a) * h * .14, h * .5 + math.sin(a) * h * .14),
      h * .1,
      p..color = deep,
    );
  }
  canvas.drawCircle(Offset(w * .6, h * .5), h * .06, p..color = on(const Color(0xFFFFF4E2)));
  final text = TextPainter(
    text: TextSpan(text: '$value', style: T.figure.size(h * .44).weight(780).tint(deep)),
    textDirection: TextDirection.ltr,
  )..layout();
  text
    ..paint(canvas, Offset(w * .08, h * .5 - text.height / 2))
    ..dispose();
}
