import 'dart:math' as math;

import '../../../../core/core.dart';

/// Words as large as the space allows. No word is ever broken, and if even
/// the smallest size is too tall the words scroll.
class FitWords extends StatelessWidget {
  const FitWords(this.text, {super.key, required this.ink, this.most = 66, this.least = 24});
  final String text;
  final Color ink;
  final double most;
  final double least;

  TextStyle _style(double size) => T.style(size, 780, width: 108, height: 1.02, track: -size * .016).tint(ink);

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        // The size is worked out from the space, so the scale of the phone
        // only sets how small it may get.
        final floor = MediaQuery.textScalerOf(context).scale(least);
        final widest = text.split(RegExp(r'\s+')).reduce((a, b) => a.length >= b.length ? a : b);
        final paint = TextPainter(textDirection: TextDirection.ltr);
        bool fits(double size) {
          paint
            ..text = TextSpan(text: widest, style: _style(size))
            ..layout();
          if (paint.width > box.maxWidth) return false;
          paint
            ..text = TextSpan(text: text, style: _style(size))
            ..layout(maxWidth: box.maxWidth);
          return paint.height <= box.maxHeight;
        }

        var size = math.max(most, floor);
        while (size > floor && !fits(size)) {
          size -= 2;
        }
        size = math.max(size, floor);
        final words = Text(text, textScaler: TextScaler.noScaling, style: _style(size));
        final all = fits(size);
        paint.dispose();
        return all ? Align(alignment: Alignment.centerLeft, child: words) : SingleChildScrollView(child: words);
      });
}
