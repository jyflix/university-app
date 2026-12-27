import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'motion.dart';

/// One clock for everything that sways, drifts or flickers in the background.
///
/// Painters take [Ambient.of] as their `repaint` listenable and read its value
/// in seconds. The clock runs only while somebody listens. On tabs and pages
/// that are covered it can be read but never ticks, and when motion is turned
/// down it stands still, so every scene freezes on a good-looking frame.
class Ambient extends StatefulWidget {
  const Ambient({super.key, required this.child});
  final Widget child;

  static ValueNotifier<double> of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<_AmbientScope>();
    if (scope == null) return _still;
    return TickerMode.valuesOf(context).enabled ? scope.time : scope.covered;
  }

  static final _still = ValueNotifier<double>(restingTime);

  /// The moment shown when nothing moves.
  static const restingTime = 11.0;

  @override
  State<Ambient> createState() => _AmbientState();
}

class _AmbientState extends State<Ambient> with SingleTickerProviderStateMixin {
  late final _time = _Clock(Ambient.restingTime, onHeard: _wind);
  late final _covered = _CoveredClock(_time);
  late final Ticker _ticker = createTicker(_tick);
  double _before = Ambient.restingTime;
  bool _calm = false;

  /// Moves the clock on, or stops it when nobody listens. That is decided here
  /// and not when a listener leaves, because another often follows in the same
  /// frame.
  void _tick(Duration d) => _time.heard ? _time.value = _before + d.inMicroseconds / 1e6 : _stop();

  void _wind() {
    if (!_calm && !_ticker.isActive) _ticker.start();
  }

  void _stop() {
    _ticker.stop();
    _before = _time.value;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _calm = context.calm;
    if (_calm && _ticker.isActive) _stop();
    if (_time.heard) _wind();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    _covered.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _AmbientScope(time: _time, covered: _covered, child: widget.child);
}

/// Stops the [Ambient] clock for everything below it while [resting], for tabs
/// and pages that nobody can see. Unlike with a [TickerMode], animations that a
/// tap has started there still run to their end.
class AmbientRest extends StatelessWidget {
  const AmbientRest({super.key, required this.resting, required this.child});
  final bool resting;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<_AmbientScope>();
    final covered = scope?.covered ?? Ambient._still;
    return _AmbientScope(
      time: resting ? covered : scope?.time ?? covered,
      covered: covered,
      child: child,
    );
  }
}

class _AmbientScope extends InheritedWidget {
  const _AmbientScope({required this.time, required this.covered, required super.child});
  final ValueNotifier<double> time;
  final ValueNotifier<double> covered;

  @override
  bool updateShouldNotify(_AmbientScope old) => old.time != time;
}

/// The time in seconds. Calls [onHeard] whenever a listener is added.
class _Clock extends ValueNotifier<double> {
  _Clock(super.value, {required this.onHeard});
  final VoidCallback onHeard;

  bool get heard => hasListeners;

  @override
  void addListener(VoidCallback listener) {
    super.addListener(listener);
    onHeard();
  }
}

/// Shows the time of [clock] and never ticks.
class _CoveredClock extends ValueNotifier<double> {
  _CoveredClock(this.clock) : super(clock.value);
  final ValueNotifier<double> clock;

  @override
  double get value => clock.value;
}
