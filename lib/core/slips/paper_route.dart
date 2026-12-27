import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart';

import '../campus/link.dart';
import '../design/theme.dart';
import '../motion/motion.dart';
import '../ui/links.dart';
import 'slip.dart';

/// Opens a page out of a sheet of paper: the sheet lifts off the page below,
/// turns a little, and grows until it is the new page. Going back puts it down
/// again. If the sheet has gone in the meantime, the page slides off the screen.
class PaperRoute<R> extends MaterialPageRoute<R> {
  PaperRoute({
    required super.builder,
    required this.paper,
    required BuildContext sheet,
    super.settings,
  }) : _sheet = sheet.findRenderObject()! as RenderBox,
       _desk = Navigator.of(sheet).context.findRenderObject()! {
    _from = _measure();
  }
  final Paper paper;

  /// The sheet on the page below, and the navigator that all pages lie on. Both
  /// are kept as render objects, because the context of the sheet may not be
  /// used when both pages leave at once.
  final RenderBox _sheet;
  final RenderObject _desk;

  /// Where the sheet lies on the screen.
  late Rect _from;

  /// Whether the sheet was missing when the page began to close. Null while the
  /// page is not closing.
  bool? _gone;

  /// Where the sheet is now, or null when it has gone.
  Rect? get _place => !_sheet.attached || !_sheet.hasSize
      ? null
      // On an iPhone, the page below is put into its own transition in the very
      // frame in which another page comes. Until that is laid out, nothing on
      // it can be measured, and the last place has to do.
      : _laidOut
      ? _measure()
      : _from;

  bool get _laidOut {
    for (var o = _sheet.parent; o != null && o != _desk; o = o.parent) {
      if (o is RenderBox && !o.hasSize) return false;
    }
    return true;
  }

  Rect _measure() => _sheet.localToGlobal(Offset.zero, ancestor: _desk) & _sheet.size;

  @override
  Duration get transitionDuration => const Duration(milliseconds: 540);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 380);

  @override
  bool canTransitionFrom(TransitionRoute<dynamic> previousRoute) => false;

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    // Once open it behaves like any other page, swipe back included. The page
    // stays at the same place in the widget tree all the while. If it moved,
    // all of it would be built again in the very frame in which it lands.
    final swiped = popGestureInProgress;
    final own = swiped ? kAlwaysCompleteAnimation : animation;
    return super.buildTransitions(
      context,
      swiped ? animation : kAlwaysCompleteAnimation,
      secondaryAnimation,
      _onPaper(context, own, child),
    );
  }

  Widget _onPaper(BuildContext context, Animation<double> animation, Widget child) {
    final full = Offset.zero & MediaQuery.sizeOf(context);
    final (box, turn, hinge, sheet, show) = _lie(context, full, animation);
    return Stack(
      children: [
        Positioned.fromRect(
          rect: box,
          child: Transform.rotate(
            angle: turn,
            alignment: hinge,
            child: DecoratedBox(
              decoration: sheet,
              child: ClipRect(
                child: OverflowBox(
                  alignment: Alignment.topCenter,
                  minWidth: full.width,
                  maxWidth: full.width,
                  minHeight: full.height,
                  maxHeight: full.height,
                  child: Transform.scale(
                    alignment: Alignment.topCenter,
                    scale: box.width / full.width,
                    child: Opacity(opacity: show, child: child),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Where the sheet lies at this moment, how far it is turned in radians and
  /// around which point, how it looks, and how much of the page shows on it, from
  /// 0 to 1.
  (Rect, double, Alignment, BoxDecoration, double) _lie(
    BuildContext context,
    Rect full,
    Animation<double> animation,
  ) {
    final at = animation.value;
    if (animation.isCompleted || context.calm) {
      return (full, 0, Alignment.center, const BoxDecoration(), at);
    }
    if (animation.status == AnimationStatus.reverse) {
      final place = _place;
      _gone ??= place == null;
      _from = place ?? _from;
    } else {
      _gone = null;
    }
    if (_gone ?? false) {
      final fall = Curves.easeInCubic.transform(1 - at);
      return (
        full.shift(Offset(0, full.height * 1.08 * fall)),
        -.07 * fall,
        Alignment.bottomLeft,
        const BoxDecoration(boxShadow: [BoxShadow(color: Color(0x40150A1E), blurRadius: 30)]),
        1,
      );
    }
    final t = Moves.inOut.transform(at);
    // What is written on the sheet sinks into the paper as it lifts, and the
    // page comes up out of it while it still grows.
    final blank = (at / .16).clamp(0.0, 1.0);
    final show = Curves.easeOut.transform(((at - .22) / .44).clamp(0, 1));
    return (
      Rect.lerp(_from, full, t)!,
      -.09 * math.sin(math.pi * t) * (1 - t * .4),
      Alignment.center,
      BoxDecoration(
        color: Color.lerp(paper.of(context), context.hues.ground, show)!.withValues(alpha: blank),
        borderRadius: BorderRadius.circular(lerpDouble(6, 0, t)!),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1C1030).withValues(alpha: .24 * blank * (1 - t)),
            blurRadius: 34,
            offset: const Offset(0, 16),
          ),
        ],
      ),
      show,
    );
  }
}

/// Opens pages with a [PaperRoute].
extension PaperNavigation on BuildContext {
  /// Opens [page] out of the widget this context belongs to. [link] is what the
  /// page shows, when it is one thing on campus.
  Future<R?> pushPaper<R>(Widget page, {required Paper paper, AppLink? link}) => Navigator.of(this)
      .push<R>(
        PaperRoute(
          builder: (_) => page,
          paper: paper,
          sheet: this,
          settings: link == null ? null : shown(link),
        ),
      );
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
    transitionOnUserGestures: context.heroesFollow,
    flightShuttleBuilder: (context, animation, direction, from, to) {
      final push = direction == HeroFlightDirection.push;
      final small = ((push ? from : to).widget as Hero).child;
      final large = ((push ? to : from).widget as Hero).child;
      Widget loose(Widget w) => OverflowBox(
        alignment: Alignment.topCenter,
        minHeight: 0,
        maxHeight: double.infinity,
        child: w,
      );
      return AnimatedBuilder(
        animation: animation,
        builder: (context, _) {
          final t = animation.value;
          return Stack(
            fit: StackFit.expand,
            children: [
              // Two half-faded slips would look like glass. So the full slip
              // stays solid, cut to the size of the sheet in flight, and only
              // the small one on top of it fades.
              ClipRect(clipper: _Sheet(t), child: loose(large)),
              Opacity(opacity: (1 - t * 2.4).clamp(0, 1), child: loose(small)),
            ],
          );
        },
      );
    },
    child: child,
  );
}

/// Cuts off the part of the full slip that hangs out below the sheet in flight.
/// The cut widens towards the end, so that the shadow comes back.
class _Sheet extends CustomClipper<Rect> {
  const _Sheet(this.t);
  final double t;

  @override
  Rect getClip(Size size) => Rect.fromLTRB(-40, -40, size.width + 40, size.height + 40 * t);

  @override
  bool shouldReclip(_Sheet old) => old.t != t;
}
