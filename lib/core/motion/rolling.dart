import 'package:flutter/widgets.dart';

import '../fmt.dart';
import 'motion.dart';

/// A number whose digits roll like an odometer when it changes.
class RollingNumber extends StatelessWidget {
  const RollingNumber(this.value, {super.key, required this.style, this.decimals = 0, this.prefix = '', this.suffix = '', this.grouped = true, this.fromZero = false, this.duration = const Duration(milliseconds: 700)});

  final num value;

  /// Use one of the tabular styles, such as `T.figure`.
  final TextStyle style;

  /// Digits after the point, as in `8.94`.
  final int decimals;
  final String prefix;
  final String suffix;

  /// Adds Indian digit grouping.
  final bool grouped;

  /// Rolls up from zero the first time it is shown.
  final bool fromZero;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    final figures = decimals > 0 ? value.toStringAsFixed(decimals) : (grouped ? Fmt.count(value.round()) : '${value.round()}');
    final text = '$prefix$figures$suffix';
    final full = DefaultTextStyle.of(context).style.merge(style);
    final scaler = MediaQuery.textScalerOf(context);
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
              _Digit(key: ValueKey(chars.length - i), digit: digit, style: full, scaler: scaler, fromZero: fromZero, duration: context.motion(duration + Duration(milliseconds: 60 * (chars.length - i))))
            else
              Text(ch, style: full),
        ],
      ),
    );
  }
}

class _Digit extends StatelessWidget {
  const _Digit({super.key, required this.digit, required this.style, required this.scaler, required this.fromZero, required this.duration});
  final int digit;
  final TextStyle style;
  final TextScaler scaler;
  final bool fromZero;
  final Duration duration;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: fromZero ? 0 : digit.toDouble(), end: digit.toDouble()),
        duration: duration,
        curve: Moves.inOut,
        builder: (_, v, _) {
          final low = v.floor();
          final part = v - low;
          if (part < .001) return Text('$low', style: style);
          return ClipRect(
            child: Stack(
              alignment: Alignment.center,
              children: [
                FractionalTranslation(translation: Offset(0, -part), child: Text('${low % 10}', style: style)),
                Positioned.fill(
                  child: Center(
                    child: FractionalTranslation(translation: Offset(0, 1 - part), child: Text('${(low + 1) % 10}', style: style)),
                  ),
                ),
              ],
            ),
          );
        },
      );
}
