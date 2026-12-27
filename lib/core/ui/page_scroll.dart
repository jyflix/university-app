import 'dart:async';

import 'package:flutter/physics.dart' show nearEqual;
import 'package:flutter/widgets.dart';

import '../motion/glide.dart';
import '../motion/motion.dart';

/// The scroll controller of pages and lists. While the page scrolls by itself,
/// for example to the next question of a slip, it still takes touches: a tap on
/// something that passes counts, and a drag takes over. Flutter's own controller
/// ignores taps during that time.
///
/// On the iPhone a tap on the status bar leads back to the top of the page in
/// front.
class PageScroll extends ScrollController with WidgetsBindingObserver {
  PageScroll({super.initialScrollOffset});

  @override
  ScrollPosition createScrollPosition(
    ScrollPhysics physics,
    ScrollContext context,
    ScrollPosition? oldPosition,
  ) => _PagePosition(
    physics: physics,
    context: context,
    initialPixels: initialScrollOffset,
    keepScrollOffset: keepScrollOffset,
    oldPosition: oldPosition,
  );

  @override
  void attach(ScrollPosition position) {
    if (!hasClients) WidgetsBinding.instance.addObserver(this);
    super.attach(position);
  }

  @override
  void detach(ScrollPosition position) {
    super.detach(position);
    if (!hasClients) WidgetsBinding.instance.removeObserver(this);
  }

  /// Scrolls along with a page that grows at its lower end, such as paper that
  /// comes out of a printer. Starts with the next frame and stops as soon as
  /// [comesOut] returns false.
  void follow(bool Function() comesOut) => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!comesOut() || !hasClients) return;
    final p = position;
    if (p.pixels < p.maxScrollExtent) jumpTo(p.pixels + (p.maxScrollExtent - p.pixels) * .14);
    follow(comesOut);
  });

  @override
  void handleStatusBarTap() {
    for (final page in positions) {
      final at = page.context.notificationContext;
      if (page.axisDirection != AxisDirection.down ||
          page.pixels <= page.minScrollExtent ||
          at == null) {
        continue;
      }
      if (!TickerMode.valuesOf(at).enabled || !(ModalRoute.of(at)?.isCurrent ?? true)) continue;
      at.calm
          ? page.jumpTo(page.minScrollExtent)
          : unawaited(
              page.animateTo(page.minScrollExtent, duration: Moves.settle, curve: Moves.ease),
            );
    }
  }
}

class _PagePosition extends ScrollPositionWithSingleContext {
  _PagePosition({
    required super.physics,
    required super.context,
    super.initialPixels,
    super.keepScrollOffset,
    super.oldPosition,
  });

  @override
  Future<void> animateTo(double to, {required Duration duration, required Curve curve}) {
    if (nearEqual(to, pixels, physics.toleranceFor(this).distance)) {
      jumpTo(to);
      return Future.value();
    }
    final drift = _Drift(
      this,
      from: pixels,
      to: to,
      duration: duration,
      curve: curve,
      vsync: context.vsync,
    );
    beginActivity(drift);
    return drift.done;
  }

  /// Scrolls to where [object] will be at rest, even while it is still gliding to
  /// a new place.
  @override
  Future<void> ensureVisible(
    RenderObject object, {
    double alignment = 0,
    Duration duration = Duration.zero,
    Curve curve = Curves.ease,
    ScrollPositionAlignmentPolicy alignmentPolicy = ScrollPositionAlignmentPolicy.explicit,
    RenderObject? targetRenderObject,
  }) => Glide.atRest(
    () => super.ensureVisible(
      object,
      alignment: alignment,
      duration: duration,
      curve: curve,
      alignmentPolicy: alignmentPolicy,
      targetRenderObject: targetRenderObject,
    ),
  );
}

/// A page that scrolls by itself and still lets taps through.
class _Drift extends DrivenScrollActivity {
  _Drift(
    super.delegate, {
    required super.from,
    required super.to,
    required super.duration,
    required super.curve,
    required super.vsync,
  });

  @override
  bool get shouldIgnorePointer => false;
}
