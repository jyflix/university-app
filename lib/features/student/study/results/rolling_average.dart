import '../../../../core/core.dart';

/// A grade average whose digits roll: `8.94`.
class RollingAverage extends StatelessWidget {
  const RollingAverage(this.value, {super.key, required this.style});
  final double value;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final hundredths = (value * 100).round();
    return Semantics(
      label: value.toStringAsFixed(2),
      child: ExcludeSemantics(
        child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
          RollingNumber(hundredths ~/ 100, style: style, duration: const Duration(milliseconds: 700)),
          Text('.', style: style),
          RollingNumber(hundredths ~/ 10 % 10, style: style, duration: const Duration(milliseconds: 900)),
          RollingNumber(hundredths % 10, style: style, duration: const Duration(milliseconds: 1100)),
        ]),
      ),
    );
  }
}
