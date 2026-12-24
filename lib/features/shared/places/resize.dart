import '../../../core/core.dart';

/// Grows and shrinks with its child. With motion off it simply is the child,
/// because an `AnimatedSize` that takes no time fails during layout.
class Resize extends StatelessWidget {
  const Resize({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => context.calm ? child : AnimatedSize(duration: Moves.brisk, curve: Moves.ease, alignment: Alignment.topCenter, child: child);
}
