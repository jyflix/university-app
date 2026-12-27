import '../../../core/core.dart';

/// The mint paper from the token box, as it is held on the lap. It is painted
/// in the hand of a figure.
class _TokenPaper {
  _TokenPaper(int number, {required this.next})
    : _text = TextPainter(
        text: TextSpan(text: '$number', style: T.figure.size(25).tint(Hues.slipInk)),
        textDirection: TextDirection.ltr,
      )..layout();

  /// The next one in has a paper that stands out.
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

/// All papers that are out. Everybody keeps theirs, so that nothing is laid out
/// twice.
class TokenBox {
  final _out = <(int, bool), _TokenPaper>{};

  /// Paints the paper with this number. Whoever has got this may go on painting
  /// with it for as long as the box is there.
  void Function(Canvas canvas) of(int number, {required bool next}) =>
      (_out[(number, next)] ??= _TokenPaper(number, next: next)).paint;

  void dispose() {
    for (final paper in _out.values) {
      paper._text.dispose();
    }
  }
}
