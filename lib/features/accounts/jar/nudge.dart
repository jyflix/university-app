import '../../../core/core.dart';

/// A small arrow that keeps leaning towards [way]: this can be pushed.
class Nudge extends StatelessWidget {
  const Nudge({super.key, required this.way, required this.color});

  /// One step to a side, up or down.
  final Offset way;
  final Color color;

  /// How far it has gone, 0 to 1. It then waits a little.
  static double _go(double time) => Curves.easeOut.transform(((time * .9) % 2).clamp(0, 1));

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: IgnorePointer(
          child: Sway(
            slide: (t) => way * 5 * _go(t),
            fade: (t) => .85 - .6 * _go(t),
            child: Icon(
              switch (way) { Offset(dx: > 0) => Icons.chevron_right_rounded, Offset(dx: < 0) => Icons.chevron_left_rounded, _ => Icons.keyboard_arrow_up_rounded },
              size: 22,
              color: color,
            ),
          ),
        ),
      );
}
