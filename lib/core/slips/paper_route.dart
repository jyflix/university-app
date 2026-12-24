import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart';

import '../design/theme.dart';
import '../motion/motion.dart';
import 'slip.dart';

/// Opens a page out of a sheet of paper: the sheet lifts off the desk, turns a
/// little, and grows until it is the page. Going back puts it down again.
class PaperRoute<R> extends MaterialPageRoute<R> {
  PaperRoute({required super.builder, required this.paper, required this.from, super.settings});
  final Paper paper;

  /// Where the sheet lies now, on the screen.
  final Rect from;

  @override
  Duration get transitionDuration => const Duration(milliseconds: 540);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 380);

  @override
  bool canTransitionFrom(TransitionRoute<dynamic> previousRoute) => false;

  @override
  Widget buildTransitions(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation, Widget child) {
    // Once open it behaves like any other page, swipe back included.
    if (animation.isCompleted || popGestureInProgress) return super.buildTransitions(context, animation, secondaryAnimation, child);
    if (context.calm) return FadeTransition(opacity: animation, child: child);
    final full = Offset.zero & MediaQuery.sizeOf(context);
    final t = Moves.inOut.transform(animation.value);
    final box = Rect.lerp(from, full, t)!;
    final show = Curves.easeOut.transform(((animation.value - .34) / .4).clamp(0, 1));
    return Stack(children: [
      Positioned.fromRect(
        rect: box,
        child: Transform.rotate(
          angle: -.09 * math.sin(math.pi * t) * (1 - t * .4),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Color.lerp(paper.of(context), context.hues.ground, show),
              borderRadius: BorderRadius.circular(lerpDouble(6, 0, t)!),
              boxShadow: [BoxShadow(color: const Color(0xFF1C1030).withValues(alpha: .24 * (1 - t)), blurRadius: 34, offset: const Offset(0, 16))],
            ),
            child: ClipRect(
              child: OverflowBox(
                alignment: Alignment.topCenter,
                minWidth: full.width,
                maxWidth: full.width,
                minHeight: full.height,
                maxHeight: full.height,
                child: Transform.scale(alignment: Alignment.topCenter, scale: box.width / full.width, child: Opacity(opacity: show, child: child)),
              ),
            ),
          ),
        ),
      ),
    ]);
  }
}

extension PaperNavigation on BuildContext {
  /// Opens [page] out of the widget this context belongs to.
  Future<R?> pushPaper<R>(Widget page, {required Paper paper}) {
    final navigator = Navigator.of(this);
    final box = findRenderObject()! as RenderBox;
    return navigator.push<R>(PaperRoute(builder: (_) => page, paper: paper, from: box.localToGlobal(Offset.zero, ancestor: navigator.context.findRenderObject()) & box.size));
  }
}

/// Lets a compact slip in a list grow into the full slip on its own page. Wrap
/// both, with the same [id]. The slip is built twice while it grows, so a
/// [GlobalKey] goes on this widget, never inside it.
class SlipHero extends StatelessWidget {
  const SlipHero({super.key, required this.id, required this.child});
  final String id;
  final Widget child;

  @override
  Widget build(BuildContext context) => Hero(
        tag: 'slip-$id',
        transitionOnUserGestures: true,
        flightShuttleBuilder: (context, animation, direction, from, to) {
          final push = direction == HeroFlightDirection.push;
          final small = ((push ? from : to).widget as Hero).child;
          final large = ((push ? to : from).widget as Hero).child;
          Widget loose(Widget w) => OverflowBox(alignment: Alignment.topCenter, minHeight: 0, maxHeight: double.infinity, child: w);
          return AnimatedBuilder(
            animation: animation,
            builder: (context, _) {
              final t = animation.value;
              return Stack(fit: StackFit.expand, children: [
                Opacity(opacity: (1 - t * 2.4).clamp(0, 1), child: loose(small)),
                Opacity(opacity: ((t - .14) / .5).clamp(0, 1), child: loose(large)),
              ]);
            },
          );
        },
        child: child,
      );
}
