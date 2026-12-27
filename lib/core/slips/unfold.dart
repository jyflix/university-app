import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../motion/motion.dart';

/// Shows its child like a letter folded in three that opens as soon as it
/// appears. Then [onDone] is called.
class Unfold extends StatefulWidget {
  const Unfold({
    super.key,
    required this.child,
    this.duration = const Duration(milliseconds: 950),
    this.onDone,
  });
  final Widget child;
  final Duration duration;
  final VoidCallback? onDone;

  @override
  State<Unfold> createState() => _UnfoldState();
}

class _UnfoldState extends State<Unfold> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: widget.duration);
  bool _begun = false;

  /// Keeps the state of the child when the three folds give way to the open
  /// letter.
  final _letter = GlobalKey();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_begun) return;
    _begun = true;
    if (context.calm) {
      _c.value = 1;
      afterFrame(this, widget.onDone);
    } else {
      _c.forward().whenComplete(() => widget.onDone?.call());
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  /// How much of its height a flap shows on its way down, so that it pushes
  /// along what follows instead of lying under it.
  static double _seen(double open) {
    if (open >= 1) return 1;
    final up = (1 - open) * math.pi / 2;
    return (math.cos(up) / (1 - .16 * math.sin(up))).clamp(0, 1);
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (context, _) {
      final letter = KeyedSubtree(key: _letter, child: widget.child);
      if (_c.isCompleted) return letter;
      final a = Curves.easeOutCubic.transform((_c.value / .55).clamp(0, 1));
      final b = Curves.easeOutBack.transform(((_c.value - .38) / .62).clamp(0, 1));
      Widget third(int i) => ClipRect(
        child: Align(
          alignment: Alignment(0, -1.0 + i),
          heightFactor: 1 / 3,
          child: i == 0 ? letter : widget.child,
        ),
      );
      Widget flap(int i, double open, Widget child) => Align(
        alignment: Alignment.topCenter,
        heightFactor: _seen(open),
        child: Transform(
          alignment: Alignment.topCenter,
          transform: Matrix4.identity()
            ..setEntry(3, 2, .0011)
            ..rotateX(-(1 - open) * math.pi / 2),
          child: Stack(
            children: [
              child,
              Positioned.fill(
                child: IgnorePointer(
                  child: ColoredBox(
                    color: const Color(0xFF1C1030).withValues(alpha: .3 * (1 - open).clamp(0, 1)),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
      return ExcludeSemantics(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [third(0), if (a > 0) flap(1, a, third(1)), if (b > 0) flap(2, b, third(2))],
        ),
      );
    },
  );
}
