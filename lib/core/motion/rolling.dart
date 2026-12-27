import 'package:flutter/widgets.dart';

import '../fmt.dart';
import 'motion.dart';

/// A number whose digits roll like an odometer when it changes: up when it
/// grows, down when it shrinks.
class RollingNumber extends StatelessWidget {
  const RollingNumber(
    this.value, {
    super.key,
    required this.style,
    this.decimals = 0,
    this.prefix = '',
    this.suffix = '',
    this.fromZero = false,
    this.duration = const Duration(milliseconds: 700),
  });

  final num value;

  /// Use one of the tabular styles, such as `T.figure`.
  final TextStyle style;

  /// Digits after the point, as in `8.94`.
  final int decimals;
  final String prefix;
  final String suffix;

  /// Rolls up from zero the first time it is shown.
  final bool fromZero;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    final figures = decimals > 0 ? value.toStringAsFixed(decimals) : Fmt.count(value.round());
    final text = '$prefix$figures$suffix';
    final full = DefaultTextStyle.of(context).style.merge(style);
    final chars = text.characters.toList();
    return Semantics(
      label: text,
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          for (final (i, ch) in chars.indexed)
            if (int.tryParse(ch) case final digit?)
              // Keyed from the right so units stay units when a digit is added.
              _Digit(
                key: ValueKey(chars.length - i),
                digit: digit,
                of: value,
                style: full,
                fromZero: fromZero,
                duration: context.motion(
                  duration + Duration(milliseconds: 60 * (chars.length - i)),
                ),
              )
            else
              Text(ch, style: full),
        ],
      ),
    );
  }
}

class _Digit extends StatefulWidget {
  const _Digit({
    super.key,
    required this.digit,
    required this.of,
    required this.style,
    required this.fromZero,
    required this.duration,
  });
  final int digit;

  /// The whole number the digit belongs to. Whether it grows or shrinks decides
  /// which way the digit rolls.
  final num of;
  final TextStyle style;
  final bool fromZero;
  final Duration duration;

  @override
  State<_Digit> createState() => _DigitState();
}

class _DigitState extends State<_Digit> {
  /// Where the wheel stands, counted on past nine and below zero.
  late int _turned = widget.digit;

  @override
  void didUpdateWidget(_Digit old) {
    super.didUpdateWidget(old);
    final by = (widget.digit - _turned) % 10;
    if (by != 0) _turned += widget.of < old.of ? by - 10 : by;
  }

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: widget.fromZero ? 0 : widget.digit.toDouble(), end: _turned.toDouble()),
    duration: widget.duration,
    curve: Moves.inOut,
    builder: (_, v, _) {
      final low = v.floor();
      final part = v - low;
      final style = widget.style;
      if (part < .001) return Text('${low % 10}', style: style);
      return ClipRect(
        child: Stack(
          alignment: Alignment.center,
          children: [
            FractionalTranslation(
              translation: Offset(0, -part),
              child: Text('${low % 10}', style: style),
            ),
            Positioned.fill(
              child: Center(
                child: FractionalTranslation(
                  translation: Offset(0, 1 - part),
                  child: Text('${(low + 1) % 10}', style: style),
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}
