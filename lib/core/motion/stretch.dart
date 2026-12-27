import 'dart:ui' show lerpDouble;

import 'package:flutter/widgets.dart';

import '../design/type.dart';
import 'motion.dart';

/// A line of type that arrives narrow and light, then opens out to its full
/// width and weight. It does so again whenever [text] changes.
class StretchText extends StatefulWidget {
  const StretchText(this.text, {super.key, required this.style});

  final String text;

  /// Gives the size, height and colour. The weight and width are animated and
  /// replace those of the style.
  final TextStyle style;

  @override
  State<StretchText> createState() => _StretchTextState();
}

class _StretchTextState extends State<StretchText> with SingleTickerProviderStateMixin {
  static const _weight = 740.0, _width = 108.0, _lines = 3;
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 780));
  String? _shown;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_shown == null) _play();
  }

  @override
  void didUpdateWidget(StretchText old) {
    super.didUpdateWidget(old);
    if (old.text != widget.text) _play();
  }

  void _play() {
    _shown = widget.text;
    context.calm ? _c.value = 1 : _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  /// The text with a line break wherever it wraps at its final size. Null when it
  /// needs more than [_lines] lines.
  String? _broken(BuildContext context, TextStyle full, double room) {
    final p = TextPainter(
      text: TextSpan(text: widget.text, style: DefaultTextStyle.of(context).style.merge(full)),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: _lines,
    )..layout(maxWidth: room);
    final text = widget.text, lines = <String>[];
    var at = 0;
    while (at < text.length) {
      final end = p.getLineBoundary(TextPosition(offset: at)).end;
      if (end <= at) break;
      lines.add(text.substring(at, end).trimRight());
      at = end < text.length && text[end] == '\n' ? end + 1 : end;
    }
    final whole = at >= text.length && !p.didExceedMaxLines;
    p.dispose();
    return whole ? lines.join('\n') : null;
  }

  @override
  Widget build(BuildContext context) {
    final full = widget.style.weight(_weight).width(_width);
    return Stack(
      children: [
        // Invisible. It holds the final size, so that nothing around the line
        // moves, and it is what a screen reader reads.
        Opacity(
          opacity: 0,
          alwaysIncludeSemantics: true,
          child: Text(widget.text, style: full, maxLines: _lines, overflow: TextOverflow.ellipsis),
        ),
        Positioned.fill(
          child: ExcludeSemantics(
            child: LayoutBuilder(
              builder: (context, box) {
                // Every word keeps its line, also where the spring makes the type a
                // little wider than its place.
                final broken = _broken(context, full, box.maxWidth);
                return AnimatedBuilder(
                  animation: _c,
                  builder: (_, _) {
                    final t = Moves.spring.transform(_c.value);
                    return Opacity(
                      opacity: Curves.easeOut.transform((_c.value * 3.2).clamp(0, 1)),
                      child: Text(
                        broken ?? widget.text,
                        softWrap: broken == null,
                        maxLines: _lines,
                        overflow: broken == null ? TextOverflow.ellipsis : TextOverflow.visible,
                        style: widget.style
                            .weight(lerpDouble(380, _weight, t)!.clamp(100, 800))
                            .width(lerpDouble(78, _width, t)!.clamp(75, 125)),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}
