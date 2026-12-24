import 'dart:ui' show lerpDouble;

import 'package:flutter/widgets.dart';

import '../design/type.dart';
import 'motion.dart';

/// A line of type that arrives narrow and light, then opens out to its full
/// width and weight. It does so again whenever [text] changes.
class StretchText extends StatefulWidget {
  const StretchText(this.text, {super.key, required this.style, this.weight = 740, this.width = 108, this.align = TextAlign.start, this.maxLines = 3, this.wait = Duration.zero});

  final String text;

  /// Size, height and colour. Its weight and width are replaced by the ones
  /// given here, because they move.
  final TextStyle style;
  final double weight;
  final double width;
  final TextAlign align;
  final int maxLines;
  final Duration wait;

  @override
  State<StretchText> createState() => _StretchTextState();
}

class _StretchTextState extends State<StretchText> with SingleTickerProviderStateMixin {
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

  Future<void> _play() async {
    _shown = widget.text;
    if (context.calm) {
      _c.value = 1;
      return;
    }
    _c.value = 0;
    if (widget.wait > Duration.zero) await Future<void>.delayed(widget.wait);
    if (mounted) await _c.forward(from: 0).orCancel.catchError((_) {});
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final full = widget.style.weight(widget.weight).width(widget.width);
    return Stack(children: [
      // Holds the final size, so nothing around the line moves.
      Opacity(opacity: 0, child: Text(widget.text, style: full, textAlign: widget.align, maxLines: widget.maxLines, overflow: TextOverflow.ellipsis)),
      Positioned.fill(
        child: ExcludeSemantics(
          child: AnimatedBuilder(
            animation: _c,
            builder: (_, _) {
              final t = Moves.spring.transform(_c.value);
              return Opacity(
                opacity: Curves.easeOut.transform((_c.value * 3.2).clamp(0, 1)),
                child: Text(
                  widget.text,
                  textAlign: widget.align,
                  maxLines: widget.maxLines,
                  overflow: TextOverflow.ellipsis,
                  style: widget.style.weight(lerpDouble(380, widget.weight, t)!.clamp(100, 800)).width(lerpDouble(78, widget.width, t)!.clamp(75, 125)),
                ),
              );
            },
          ),
        ),
      ),
    ]);
  }
}
