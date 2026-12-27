import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../design/theme.dart';
import '../design/type.dart';
import '../motion/stretch.dart';

/// The large line on a scene, with a small line above and below. Touches go
/// through it to the picture.
class SceneTitle extends StatelessWidget {
  const SceneTitle(
    this.line, {
    super.key,
    this.above,
    this.below,
    required this.ink,
    this.size = 34,
    this.oneLine = false,
  });
  final String line;
  final String? above;
  final String? below;
  final Color ink;
  final double size;

  /// Whether [line] gets smaller instead of breaking when it is too long. For
  /// scenes where the picture starts right below.
  final bool oneLine;

  // The most the text grows with the font size of the phone. It is large
  // already, and the picture below needs its room.
  static const _grow = 1.15;
  TextStyle get _aboveStyle => T.label.size(16);
  TextStyle get _belowStyle => T.body.size(16).weight(520);
  TextStyle _lineStyle(BuildContext context) {
    if (!oneLine) return T.hero.size(size);
    final p = _lay(context, line, T.hero.size(size), 1, double.infinity);
    final room = _widthIn(context) - 4, wide = p.width;
    p.dispose();
    return T.hero.size(wide <= room ? size : math.max(21, size * room / wide));
  }

  static double _widthIn(BuildContext context) => MediaQuery.sizeOf(context).width - 2 * Gap.page;

  static TextPainter _lay(
    BuildContext context,
    String text,
    TextStyle style,
    int lines,
    double width,
  ) => TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
    textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: _grow),
    maxLines: lines,
  )..layout(maxWidth: width);

  /// Where a headline starts on a scene, measured from the top of the screen.
  static double topOf(BuildContext context) => MediaQuery.paddingOf(context).top + 66;

  /// Where [headline] ends on a scene, measured from the top of the screen.
  /// The subject of the picture belongs below this line.
  static double clearOf(BuildContext context, Widget headline) =>
      topOf(context) + endsOf(context, headline).last;

  /// Where the parts of [headline] end, measured from its top.
  static List<double> endsOf(BuildContext context, Widget headline) => switch (headline) {
    final SceneTitle title => title._endsIn(context),
    SceneHeadline(:final like) => like._endsIn(context),
    _ => const [86],
  };

  /// Where each part ends, from the top: the line above, the large line with all
  /// its breaks, and the line below. Parts that are missing are left out.
  List<double> _endsIn(BuildContext context) {
    double tall(String text, TextStyle style, int lines) {
      final p = _lay(context, text, style, lines, _widthIn(context));
      final height = p.height;
      p.dispose();
      return height;
    }

    var at = 0.0;
    return [
      if (above != null) at += tall(above!, _aboveStyle, 1),
      at += 3 + tall(line, _lineStyle(context), 3),
      if (below != null) at += 6 + tall(below!, _belowStyle, 2),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final style = _lineStyle(context).tint(ink);
    // Light letters may be a little transparent. Dark ones may not, or they
    // would be hard to read on a darker evening sky.
    final soft = ink.computeLuminance() > .3 ? ink.withValues(alpha: .87) : ink;
    return IgnorePointer(
      child: Semantics(
        header: true,
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: _grow,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (above != null)
                Text(
                  above!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _aboveStyle.tint(soft),
                ),
              const SizedBox(height: 3),
              StretchText(line, style: style),
              if (below != null) ...[
                const SizedBox(height: 6),
                Text(
                  below!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: _belowStyle.tint(soft),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// A headline that does more than a [SceneTitle], such as fade or count, and
/// takes about the room of one.
class SceneHeadline extends StatelessWidget {
  const SceneHeadline({super.key, required this.like, required this.child});

  /// A title that takes about the same room as [child]. It is never shown, only
  /// measured to find out where the headline ends, see [SceneTitle.clearOf].
  final SceneTitle like;
  final Widget child;

  @override
  Widget build(BuildContext context) => IgnorePointer(child: child);
}
