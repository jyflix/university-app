import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'motion.dart';

/// One clock for everything that sways, drifts or flickers in the background.
///
/// Painters take [Ambient.of] as their `repaint` listenable and read its value
/// in seconds. When motion is turned down the clock stands still, so every
/// scene freezes on a good-looking frame.
class Ambient extends StatefulWidget {
  const Ambient({super.key, required this.child});
  final Widget child;

  static ValueNotifier<double> of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_AmbientScope>()?.time ?? _still;

  static final _still = ValueNotifier<double>(restingTime);

  /// The moment shown when nothing moves.
  static const restingTime = 11.0;

  @override
  State<Ambient> createState() => _AmbientState();
}

class _AmbientState extends State<Ambient> with SingleTickerProviderStateMixin {
  final _time = ValueNotifier<double>(Ambient.restingTime);
  late final Ticker _ticker;
  double _before = Ambient.restingTime;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((d) => _time.value = _before + d.inMicroseconds / 1e6);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = context.calm;
    if (still && _ticker.isActive) {
      _ticker.stop();
      _before = _time.value;
    } else if (!still && !_ticker.isActive) {
      _ticker.start();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _AmbientScope(time: _time, child: widget.child);
}

class _AmbientScope extends InheritedWidget {
  const _AmbientScope({required this.time, required super.child});
  final ValueNotifier<double> time;

  @override
  bool updateShouldNotify(_AmbientScope old) => old.time != time;
}
