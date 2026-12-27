import 'package:flutter/scheduler.dart';

import '../../../../core/core.dart';

/// Makes places hop when touched and raises a flag on the chosen one. Each
/// place hangs on its own spring, so a finger can run across the campus like
/// across piano keys.
class PlaceSprings extends ChangeNotifier {
  PlaceSprings(TickerProvider vsync) {
    _ticker = vsync.createTicker(_tick);
  }
  late final Ticker _ticker;
  final Map<String, ({double x, double v})> _lift = {};
  final Map<String, ({double x, double v})> _flag = {};
  Duration _last = Duration.zero;
  String? _chosen;

  /// The place with its flag up.
  String? get chosen => _chosen;

  /// How far a place is off the ground. Below zero it is squashed.
  double liftOf(String id) => _lift[id]?.x ?? 0;

  /// 0 with the flag folded away, 1 with it up.
  double flagOf(String id) => _flag[id]?.x ?? 0;
  Iterable<String> get flags => _flag.keys;

  void choose(String? id, {required bool calm}) {
    _chosen = id;
    if (id != null) _flag.putIfAbsent(id, () => (x: 0, v: 0));
    if (calm) {
      _flag
        ..clear()
        ..addAll({?id: (x: 1, v: 0)});
      notifyListeners();
      return;
    }
    if (id != null) {
      nudge(id, 1);
    } else {
      _wake();
    }
  }

  /// Makes a place hop without choosing it.
  void nudge(String id, double strength) {
    _lift[id] = (x: _lift[id]?.x ?? 0, v: 125 * strength);
    _wake();
  }

  void _wake() {
    if (_ticker.isActive) return;
    _last = Duration.zero;
    _ticker.start();
  }

  void _tick(Duration at) {
    var left = ((at - _last).inMicroseconds / 1e6).clamp(0.0, .05);
    _last = at;
    while (left > 0) {
      final dt = left < .008 ? left : .008;
      left -= dt;
      _step(_lift, dt, 230, 9.5, (_) => 0);
      _step(_flag, dt, 250, 19, (id) => id == _chosen ? 1 : 0);
    }
    _lift.removeWhere((_, s) => s.x.abs() < .05 && s.v.abs() < .6);
    _flag.removeWhere((id, s) => id != _chosen && s.x < .01 && s.v.abs() < .4);
    final settled =
        _lift.isEmpty && _flag.values.every((s) => (s.x - 1).abs() < .002 && s.v.abs() < .02);
    if (settled) _ticker.stop();
    notifyListeners();
  }

  static void _step(
    Map<String, ({double x, double v})> springs,
    double dt,
    double pull,
    double drag,
    double Function(String id) rest,
  ) {
    for (final id in springs.keys.toList()) {
      final s = springs[id]!;
      final v = s.v + ((rest(id) - s.x) * pull - s.v * drag) * dt;
      springs[id] = (x: s.x + v * dt, v: v);
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }
}
