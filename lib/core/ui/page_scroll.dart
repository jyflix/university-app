import 'dart:async';

import 'package:flutter/physics.dart' show nearEqual;
import 'package:flutter/widgets.dart';

import '../motion/glide.dart';
import '../motion/motion.dart';

/// Moves a page or a list. While it moves by itself, to the next question of a
/// slip for one, it stays in the hand: a tap on what is passing counts, and a
/// drag takes over. The controller of Flutter is deaf for that long.
///
/// On the iPhone a tap on the clock leads back to the top of the page in front.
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

  /// Keeps the lower end in sight from the next frame on, as long as [comesOut]
  /// says that more paper is coming out there.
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

  /// Something that is on its way to a new place is met there.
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
