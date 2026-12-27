import 'package:flutter/foundation.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../campus/session.dart';

/// Timing for the whole app. Three speeds and three springs are enough.
abstract final class Moves {
  /// Feedback under a finger.
  static const quick = Duration(milliseconds: 160);

  /// Something changes place or size.
  static const brisk = Duration(milliseconds: 320);

  /// Something arrives.
  static const settle = Duration(milliseconds: 620);

  static const ease = Curves.easeOutCubic;
  static const inOut = Curves.easeInOutCubicEmphasized;

  /// Arrives with no overshoot.
  static const calm = SpringCurve(bounce: 0);

  /// The default for things that arrive.
  static const spring = SpringCurve(bounce: .22);

  /// For small, happy things.
  static const bouncy = SpringCurve(bounce: .42);
}

/// The movement of a real spring as a [Curve]. It may pass 1 before it settles.
class SpringCurve extends Curve {
  const SpringCurve({required this.bounce});

  /// 0 settles without overshoot, .5 is very lively.
  final double bounce;

  static final Map<double, (SpringSimulation, double)> _cache = {};

  @override
  double transformInternal(double t) {
    final (sim, end) = _cache.putIfAbsent(bounce, () {
      final s = SpringSimulation(
        SpringDescription.withDurationAndBounce(
          duration: const Duration(milliseconds: 500),
          bounce: bounce,
        ),
        0,
        1,
        0,
      );
      return (s, .5 * (1 + bounce * 1.6));
    });
    // Blend to exactly 1 at the end so nothing jumps on the last frame.
    final x = sim.x(t * end);
    return x + (1 - sim.x(end)) * t;
  }
}

/// How much motion this person and this device want.
extension MotionContext on BuildContext {
  /// True when animations should be still: the system asks for it, or the
  /// person turned motion down in settings.
  bool get calm => MediaQuery.disableAnimationsOf(this);

  /// [d], or nothing when motion is turned down.
  Duration motion(Duration d) => calm ? Duration.zero : d;

  /// Whether a [Hero] may follow a finger that pulls its page back. On Android the
  /// page change starts again from the beginning when the finger lets go, so the
  /// hero would fly twice.
  bool get heroesFollow => defaultTargetPlatform == TargetPlatform.iOS;
}

/// Runs [then] after this frame, if [state] is still mounted. For callbacks that
/// report the end of an animation when motion is turned down and there was none.
void afterFrame(State state, VoidCallback? then) {
  if (then == null) return;
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (state.mounted) then();
  });
}

/// Taps you can feel. Silent when haptics are off in settings.
abstract final class Buzz {
  static bool _on(BuildContext c) => Provider.of<Session?>(c, listen: false)?.haptics ?? false;

  /// A key press or a selection.
  static void tick(BuildContext c) {
    if (_on(c)) HapticFeedback.selectionClick();
  }

  /// A switch, a drop, a ticket clipped to the rail.
  static void tap(BuildContext c) {
    if (_on(c)) HapticFeedback.lightImpact();
  }

  /// A rubber stamp, a punch, a boom barrier.
  static void thud(BuildContext c) {
    if (_on(c)) HapticFeedback.heavyImpact();
  }
}
