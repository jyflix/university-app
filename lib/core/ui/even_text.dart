import 'package:material_ui/material_ui.dart';

/// Text that breaks into lines of about the same length, so no word is left
/// alone on the last one.
class EvenText extends StatefulWidget {
  const EvenText(this.text, {super.key, required this.style, this.align = TextAlign.start});
  final String text;
  final TextStyle style;
  final TextAlign align;

  @override
  State<EvenText> createState() => _EvenTextState();
}

class _EvenTextState extends State<EvenText> {
  (String, double, TextScaler)? _for;
  double _width = 0;

  /// The narrowest width at which the text takes no more lines than it does in
  /// the full width, [room].
  double _fit(double room, TextScaler scaler) {
    final now = (widget.text, room, scaler);
    if (_for == now) return _width;
    _for = now;
    final p = TextPainter(
      text: TextSpan(
        text: widget.text,
        style: DefaultTextStyle.of(context).style.merge(widget.style),
      ),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout(maxWidth: room);
    final tall = p.height;
    var tight = 0.0, loose = room;
    while (loose - tight > 2) {
      final width = (tight + loose) / 2;
      p.layout(maxWidth: width);
      p.height > tall ? tight = width : loose = width;
    }
    p.dispose();
    return _width = loose;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => Align(
      alignment: Alignment.topLeft,
      widthFactor: 1,
      heightFactor: 1,
      child: SizedBox(
        width: _fit(box.maxWidth, MediaQuery.textScalerOf(context)),
        child: Text(widget.text, textAlign: widget.align, style: widget.style),
      ),
    ),
  );
}
