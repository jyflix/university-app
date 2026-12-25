import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart';

import '../design/theme.dart';
import '../motion/motion.dart';
import 'slip.dart';

/// Opens a page out of a sheet of paper: the sheet lifts off the desk, turns a
/// little, and grows until it is the page. Going back puts it down again. When
/// there is no such sheet on the desk any more, the page slides off it.
class PaperRoute<R> extends MaterialPageRoute<R> {
  PaperRoute({required super.builder, required this.paper, required this.sheet, super.settings}) : _from = _place(sheet)!;
  final Paper paper;

  /// The sheet on the page below.
  final BuildContext sheet;

  /// Where it lies on the screen.
  Rect _from;

  /// On the way back: the sheet is no longer there.
  bool? _gone;

  static Rect? _place(BuildContext sheet) {
    if (!sheet.mounted) return null;
    final box = sheet.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero, ancestor: Navigator.of(sheet).context.findRenderObject()) & box.size;
  }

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
    if (animation.status == AnimationStatus.reverse) {
      final place = _place(sheet);
      _gone ??= place == null;
      _from = place ?? _from;
    } else {
      _gone = null;
    }
    if (_gone ?? false) return _putAway(context, 1 - animation.value, child);
    final full = Offset.zero & MediaQuery.sizeOf(context);
    final t = Moves.inOut.transform(animation.value);
    final box = Rect.lerp(_from, full, t)!;
    // What is written on the sheet sinks into the paper as it lifts, and the
    // page comes up out of it while it still grows.
    final blank = (animation.value / .16).clamp(0.0, 1.0);
    final show = Curves.easeOut.transform(((animation.value - .22) / .44).clamp(0, 1));
    return Stack(children: [
      Positioned.fromRect(
        rect: box,
        child: Transform.rotate(
          angle: -.09 * math.sin(math.pi * t) * (1 - t * .4),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Color.lerp(paper.of(context), context.hues.ground, show)!.withValues(alpha: blank),
              borderRadius: BorderRadius.circular(lerpDouble(6, 0, t)!),
              boxShadow: [BoxShadow(color: const Color(0xFF1C1030).withValues(alpha: .24 * blank * (1 - t)), blurRadius: 34, offset: const Offset(0, 16))],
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

  Widget _putAway(BuildContext context, double t, Widget child) {
    final fall = Curves.easeInCubic.transform(t);
    return Transform.translate(
      offset: Offset(0, MediaQuery.sizeOf(context).height * 1.08 * fall),
      child: Transform.rotate(
        angle: -.07 * fall,
        alignment: Alignment.bottomLeft,
        child: DecoratedBox(
          decoration: const BoxDecoration(boxShadow: [BoxShadow(color: Color(0x40150A1E), blurRadius: 30)]),
          child: child,
        ),
      ),
    );
  }
}

extension PaperNavigation on BuildContext {
  /// Opens [page] out of the widget this context belongs to.
  Future<R?> pushPaper<R>(Widget page, {required Paper paper}) => Navigator.of(this).push<R>(PaperRoute(builder: (_) => page, paper: paper, sheet: this));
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
                // Paper is not glass. The full slip stays solid, cut to the
                // sheet in flight, and only the small one on top of it fades.
                ClipRect(clipper: _Sheet(t), child: loose(large)),
                Opacity(opacity: (1 - t * 2.4).clamp(0, 1), child: loose(small)),
              ]);
            },
          );
        },
        child: child,
      );
}

/// Cuts off what hangs out of the sheet below. Its shadow comes back as it
/// arrives.
class _Sheet extends CustomClipper<Rect> {
  const _Sheet(this.t);
  final double t;

  @override
  Rect getClip(Size size) => Rect.fromLTRB(-40, -40, size.width + 40, size.height + 40 * t);

  @override
  bool shouldReclip(_Sheet old) => old.t != t;
}
