import 'package:flutter/widgets.dart';

import 'glide.dart';
import 'motion.dart';

/// Brings its child in once, when its page opens: a short rise, a fade and a
/// spring. Give rows in a list increasing [index] values and they follow each
/// other. Rows that are added to an open page are brought in by a [Glide].
class Appear extends StatefulWidget {
  const Appear({
    super.key,
    required this.child,
    this.index = 0,
    this.from = const Offset(0, 22),
    this.scale = 1,
    this.turn = 0,
    this.curve = Moves.spring,
  });

  final Widget child;
  final int index;

  /// Where it starts, in pixels from its place.
  final Offset from;

  /// Size it starts at.
  final double scale;

  /// Rotation it starts at, in turns.
  final double turn;
  final Curve curve;

  @override
  State<Appear> createState() => _AppearState();
}

class _AppearState extends State<Appear> with SingleTickerProviderStateMixin {
  static const _step = 55;
  late final int _wait = widget.index.clamp(0, 9) * _step;
  late final _c = AnimationController(
    vsync: this,
    duration: Moves.settle + Duration(milliseconds: _wait),
  );
  late final _move = CurvedAnimation(
    parent: _c,
    curve: Interval(_wait / _c.duration!.inMilliseconds, 1, curve: widget.curve),
  );
  late final _fade = CurvedAnimation(
    parent: _c,
    curve: Interval(
      _wait / _c.duration!.inMilliseconds,
      (_wait + 260) / _c.duration!.inMilliseconds,
      curve: Curves.easeOut,
    ),
  );
  bool _begun = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_begun) return;
    _begun = true;
    context.calm || Glide.comes(context) ? _c.value = 1 : _c.forward();
  }

  @override
  void dispose() {
    _move.dispose();
    _fade.dispose();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      // The same wrappers to the end, or the child would be built anew and play
      // its own beginning twice.
      builder: (context, child) {
        final t = _move.value;
        return Opacity(
          opacity: _fade.value,
          child: Transform.translate(
            offset: widget.from * (1 - t),
            child: Transform.rotate(
              angle: widget.turn * (1 - t) * 6.28318,
              child: Transform.scale(scale: widget.scale + (1 - widget.scale) * t, child: child),
            ),
          ),
        );
      },
    );
  }
}

/// Swaps between children with a small upward pass. The old one is gone before
/// the new one is readable, so two texts never lie over each other. Give each
/// child a key.
class Swap extends StatelessWidget {
  const Swap({
    super.key,
    required this.child,
    this.up = 14,
    this.alignment = Alignment.topLeft,
    this.duration = Moves.brisk,
  });
  final Widget child;
  final double up;
  final AlignmentGeometry alignment;
  final Duration duration;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: context.motion(duration),
    switchInCurve: const Interval(.28, 1, curve: Moves.ease),
    switchOutCurve: const Interval(.6, 1, curve: Curves.easeInQuad),
    layoutBuilder: (current, previous) =>
        Stack(alignment: alignment, children: [...previous, ?current]),
    transitionBuilder: (child, a) => FadeTransition(
      opacity: a,
      child: AnimatedBuilder(
        animation: a,
        builder: (_, c) => Transform.translate(
          offset: Offset(0, (a.status == AnimationStatus.reverse ? -up : up) * (1 - a.value)),
          child: c,
        ),
        child: child,
      ),
    ),
    child: child,
  );
}

/// Changes one whole page for another in place. The old page stays solid until
/// the new one covers it, so the dark window behind never shines through. Give
/// each page a key.
///
/// Set [ground] when both pages have the same background colour. That colour
/// then covers the old page before the new one appears, so two titles never lie
/// over each other.
class PageSwap extends StatelessWidget {
  const PageSwap({super.key, required this.child, this.ground});
  final Widget child;
  final Color? ground;

  Widget _over(Widget page, Animation<double> t) => Stack(
    fit: StackFit.passthrough,
    children: [
      Positioned.fill(
        child: FadeTransition(
          opacity: CurveTween(curve: const Interval(0, .45)).animate(t),
          child: ColoredBox(color: ground!),
        ),
      ),
      FadeTransition(
        opacity: CurveTween(curve: const Interval(.45, 1)).animate(t),
        alwaysIncludeSemantics: true,
        child: page,
      ),
    ],
  );

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: context.motion(ground == null ? Moves.brisk : const Duration(milliseconds: 420)),
    switchInCurve: ground == null ? Moves.ease : Curves.linear,
    switchOutCurve: const Threshold(0),
    transitionBuilder: ground == null ? AnimatedSwitcher.defaultTransitionBuilder : _over,
    // Both pages may show the same slip as a Hero. When somebody goes back
    // during the change, only the one on the new page may fly.
    layoutBuilder: (now, before) => Stack(
      alignment: Alignment.center,
      children: [
        for (final page in before) HeroMode(key: page.key, enabled: false, child: page),
        if (now != null) HeroMode(key: now.key, child: now),
      ],
    ),
    child: child,
  );
}

/// Opens and closes its child by height.
class Fold extends StatelessWidget {
  const Fold({
    super.key,
    required this.open,
    required this.child,
    this.alignment = Alignment.topCenter,
  });
  final bool open;
  final Widget child;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) => ClipRect(
    child: AnimatedAlign(
      alignment: alignment,
      duration: context.motion(const Duration(milliseconds: 420)),
      curve: Moves.inOut,
      heightFactor: open ? 1 : 0,
      child: AnimatedOpacity(
        opacity: open ? 1 : 0,
        duration: context.motion(Moves.brisk),
        child: ExcludeFocus(
          excluding: !open,
          child: ExcludeSemantics(
            excluding: !open,
            child: IgnorePointer(ignoring: !open, child: child),
          ),
        ),
      ),
    ),
  );
}
