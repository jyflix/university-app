import '../../../core/core.dart';

/// The slip of paper with a token number, as somebody on the bench holds it on
/// their lap.
class _TokenPaper {
  _TokenPaper(int number, {required this.next})
    : _text = TextPainter(
        text: TextSpan(text: '$number', style: T.figure.size(25).tint(Hues.slipInk)),
        textDirection: TextDirection.ltr,
      )..layout();

  /// Whether its holder is the next to go in. Their paper is cream instead of
  /// mint, so that it stands out.
  final bool next;
  final TextPainter _text;

  static final _sheet = RRect.fromLTRBR(-39, -29, -1, 3, const Radius.circular(3.5));

  void paint(Canvas canvas) {
    canvas
      ..drawRRect(_sheet.shift(const Offset(0, 1.8)), Paint()..color = const Color(0x40241C30))
      ..drawRRect(_sheet, Paint()..color = next ? const Color(0xFFFFF4E2) : Paper.mint.day);
    _text.paint(canvas, _sheet.center - Offset(_text.width / 2, _text.height / 2));
  }
}

/// Keeps the painted token papers, so that the text of each number is laid out
/// only once.
class TokenBox {
  final _out = <(int, bool), _TokenPaper>{};

  /// Returns the function that paints the paper with this number. It works until
  /// the box is disposed of.
  void Function(Canvas canvas) of(int number, {required bool next}) =>
      (_out[(number, next)] ??= _TokenPaper(number, next: next)).paint;

  void dispose() {
    for (final paper in _out.values) {
      paper._text.dispose();
    }
  }
}
