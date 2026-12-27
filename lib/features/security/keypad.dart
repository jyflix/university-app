import 'dart:math' as math;

import '../../core/core.dart';

/// The keys for a code, large enough for a thumb in the rain.
class Keypad extends StatelessWidget {
  const Keypad({super.key, required this.onDigit, required this.onDelete});
  final ValueChanged<String> onDigit;

  /// Null while there is nothing to take back.
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final tall = MediaQuery.sizeOf(context).height;
    final high = tall < 700 ? 50.0 : math.min(74.0, tall * .083);
    Widget key(Widget child, String label, VoidCallback? onTap, {bool bare = false}) => Expanded(
      child: Padding(
        padding: const EdgeInsets.all(5),
        child: Press(
          onTap: onTap,
          give: .93,
          label: label,
          child: ExcludeSemantics(
            child: Container(
              height: high,
              alignment: Alignment.center,
              decoration: ShapeDecoration(
                color: bare ? Colors.transparent : h.well,
                shape: Corners.soft(22),
              ),
              child: child,
            ),
          ),
        ),
      ),
    );
    Widget digit(String d) =>
        key(Text(d, style: T.figureLarge.size(32).tint(h.ink)), d, () => onDigit(d));
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.15,
      child: Column(
        children: [
          for (final row in const ['123', '456', '789'])
            Row(children: [for (final d in row.split('')) digit(d)]),
          Row(
            children: [
              const Spacer(),
              digit('0'),
              key(
                Icon(
                  Icons.backspace_rounded,
                  size: 27,
                  color: onDelete == null ? h.inkFaint : h.ink,
                ),
                'Delete the last digit',
                onDelete,
                bare: true,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Four boxes that show the digits typed so far.
class DigitBoxes extends StatefulWidget {
  const DigitBoxes(this.text, {super.key});
  final String text;

  @override
  State<DigitBoxes> createState() => DigitBoxesState();
}

/// Public, so that a page can [shake] the boxes when the code is wrong.
class DigitBoxesState extends State<DigitBoxes> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
    value: 1,
  );

  void shake() {
    if (!context.calm) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final high = MediaQuery.sizeOf(context).height < 700 ? 60.0 : 74.0;
    return Semantics(
      liveRegion: true,
      label: widget.text.isEmpty ? 'No digits yet' : 'Typed ${widget.text.split('').join(' ')}',
      excludeSemantics: true,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, child) => Transform.translate(
          offset: Offset(math.sin(_c.value * math.pi * 6) * 13 * (1 - _c.value), 0),
          child: child,
        ),
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.1,
          child: Row(
            children: [
              for (var i = 0; i < 4; i++)
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(left: i == 0 ? 0 : 10),
                    child: AnimatedContainer(
                      duration: context.motion(Moves.quick),
                      height: high,
                      alignment: Alignment.center,
                      decoration: ShapeDecoration(
                        color: i < widget.text.length ? h.bloomWash : h.paper,
                        shape: Corners.soft(
                          18,
                          BorderSide(
                            color: i == widget.text.length ? h.bloom : h.line,
                            width: i == widget.text.length ? 2.4 : 1.4,
                          ),
                        ),
                      ),
                      child: Swap(
                        up: 22,
                        alignment: Alignment.center,
                        duration: Moves.quick,
                        child: Text(
                          i < widget.text.length ? widget.text[i] : '',
                          key: ValueKey(i < widget.text.length ? widget.text[i] : ''),
                          style: T.figureLarge.size(38).tint(h.ink),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
