import 'package:flutter/widgets.dart';

import 'motion.dart';

/// Grows and shrinks with its child. Use it in place of `AnimatedSize`, which
/// fails during layout when it is given no time.
class Resize extends StatelessWidget {
  const Resize({
    super.key,
    required this.child,
    this.duration = Moves.brisk,
    this.alignment = Alignment.topCenter,
  });
  final Widget child;
  final Duration duration;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) => context.calm
      ? child
      : AnimatedSize(duration: duration, curve: Moves.ease, alignment: alignment, child: child);
}
