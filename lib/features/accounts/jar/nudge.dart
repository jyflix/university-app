import '../../../core/core.dart';

/// A small arrow that keeps leaning towards [way]: this can be pushed.
class Nudge extends StatelessWidget {
  const Nudge({super.key, required this.way, required this.color});

  /// One step to a side, up or down.
  final Offset way;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final time = Ambient.of(context);
    return ExcludeSemantics(
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: time,
          builder: (_, child) {
            final wave = (time.value * .9) % 2;
            final go = wave < 1 ? Curves.easeOut.transform(wave) : 1.0;
            return Opacity(opacity: wave < 1 ? .85 - .6 * go : .25, child: Transform.translate(offset: way * 5 * go, child: child));
          },
          child: Icon(
            switch (way) { Offset(dx: > 0) => Icons.chevron_right_rounded, Offset(dx: < 0) => Icons.chevron_left_rounded, _ => Icons.keyboard_arrow_up_rounded },
            size: 22,
            color: color,
          ),
        ),
      ),
    );
  }
}
