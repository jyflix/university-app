import 'dart:math' as math;

import 'package:flutter/gestures.dart';

import '../../../core/core.dart';
import '../../shared/applicants/plant_brush.dart';
import '../../shared/applicants/words.dart';

/// A finger that pulls a plant up. The tip of the plant follows it until the
/// next stage is reached. A file that cannot move on only stretches a little.
class Pull {
  Pull(this.a, this.scale, {required bool held})
    : growth = a.stage.level,
      free = !held && a.stage.next != null;
  final Applicant a;

  /// Pixels on the screen for one unit of the plant.
  final double scale;
  double growth;
  double _pulled = 0;

  /// Whether the file can move on at all.
  final bool free;

  /// Whether the pull is long enough: for the file to move on when the finger
  /// lets go, or for a plant that is not [free] to refuse.
  bool get ripe => free ? growth - a.stage.level > .6 : _pulled > 26;

  /// The finger moved [up] pixels. True when it has just become [ripe], or
  /// stopped being so.
  bool by(double up) {
    final was = ripe;
    _pulled = math.max(0, _pulled + up);
    final reach = free ? _pulled / scale : 9 * (1 - math.exp(-_pulled / 40));
    growth = growthFor(stemAt(a.stage.level) + reach).clamp(0.0, free ? a.stage.level + 1 : 4.0);
    return ripe != was;
  }

  /// Whether letting go at [speed] (pixels a second, upwards) moves the file on.
  bool doesIt(double speed) => free && (ripe || (growth - a.stage.level > .2 && speed > 500));
}

/// The gesture that pulls a plant up. Only an upward drag starts it: pushing
/// down still scrolls the page, and sideways still walks along the bench.
class PullUp extends VerticalDragGestureRecognizer {
  @override
  bool hasSufficientGlobalDistanceToAccept(
    PointerDeviceKind pointerDeviceKind,
    double? deviceTouchSlop,
  ) => globalDistanceMoved < -computeHitSlop(pointerDeviceKind, gestureSettings) * .8;
}
