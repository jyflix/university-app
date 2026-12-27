import 'dart:math' as math;

import 'package:flutter/scheduler.dart';

import '../../../core/core.dart';
import '../../shared/applicants/plant_look.dart';

/// Where one pot stands: the top of its soil, how large it is drawn, and whether
/// it is in the back row.
typedef PotSpot = ({Offset at, double unit, bool back});

/// One pot on its way: everything about it that can move.
class MovingPot {
  MovingPot(this.look, this.at, this.unit, this.growth, this.droop);
  final PlantLook look;
  Offset at;
  double unit;
  double growth;
  double droop;

  late Offset goal = at;
  late double goalUnit = unit;
  late double goalGrowth = growth;
  late double goalDroop = droop;
  double _speed = 0, _growing = 0;

  /// Whether a finger holds the plant. Its height then follows the finger.
  bool held = false;

  /// Seconds left of shaking its head.
  double shake = 0;

  /// How high above the soil the seed still is, from 1 down to 0.
  double fall = 0;

  /// Seconds left of being watered.
  double water = 0;

  bool get grown => !held && (growth - goalGrowth).abs() < .03;

  /// Whether the plant is grown enough to walk to its new place. It does not
  /// wait until the last swing of the growth has faded.
  bool get _walks => !held && (growth - goalGrowth).abs() < _nearly;
  static const _nearly = .12;

  /// Height above the bench while it changes places.
  double get lift => math.min(1, (goal - at).distance / 46) * 26;
  bool get _still =>
      !held &&
      grown &&
      shake <= 0 &&
      fall <= 0 &&
      water <= 0 &&
      (goal - at).distance < .4 &&
      (goalUnit - unit).abs() < .004 &&
      (goalDroop - droop).abs() < .01;

  /// Turn of the top of the stem.
  double get wag => shake <= 0 ? 0 : math.sin(shake * 21) * .34 * math.min(1, shake * 1.6);

  void _snap() {
    at = goal;
    unit = goalUnit;
    growth = goalGrowth;
    droop = goalDroop;
    shake = fall = water = _speed = _growing = 0;
  }

  void _step(double dt) {
    if (!held) {
      _growing += ((goalGrowth - growth) * 46 - _growing * 9.5) * dt;
      growth = (growth + _growing * dt).clamp(0.0, 4.0);
      if ((growth - goalGrowth).abs() < .004 && _growing.abs() < .02) growth = goalGrowth;
    }
    final near = 1 - math.exp(-dt * 6);
    droop += (goalDroop - droop) * near * .6;
    unit += (goalUnit - unit) * near;
    if (_walks) {
      // Glides off, and comes to rest without a bump.
      final way = goal - at;
      if (way.distance > .4) {
        _speed = math.min(_speed + 2600 * dt, math.max(70, way.distance * 4.6));
        at += way / way.distance * math.min(way.distance, _speed * dt);
      } else {
        at = goal;
        _speed = 0;
      }
    }
    shake = math.max(0, shake - dt);
    fall = math.max(0, fall - dt * 1.1);
    water = math.max(0, water - dt);
  }
}

/// Moves every pot in the greenhouse to where it belongs, and lets a plant
/// grow where it stands before it walks on.
class PotMotion extends ChangeNotifier {
  PotMotion(TickerProvider vsync, {required this.onGrown}) {
    _ticker = vsync.createTicker(_tick);
  }

  /// Called once when a plant has grown into its new stage.
  final void Function(String id) onGrown;
  final Map<String, MovingPot> pots = {};
  final _waiting = <String>{};
  late final Ticker _ticker;
  Duration _last = Duration.zero;

  /// Nothing grows while nobody can see it.
  bool _waits = false;
  set waits(bool v) {
    if (v == _waits) return;
    _waits = v;
    v ? _ticker.stop() : wake();
  }

  void wake() {
    if (!_ticker.isActive && !_waits) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  void _tick(Duration at) {
    final dt = ((at - _last).inMicroseconds / 1e6).clamp(0.0, .032);
    _last = at;
    for (final p in pots.values) {
      p._step(dt);
    }
    notifyListeners();
    for (final id in _waiting.toList()) {
      if (pots[id] == null || pots[id]!._walks) {
        _waiting.remove(id);
        if (pots[id] != null) onGrown(id);
      }
    }
    if (pots.values.every((p) => p._still)) _ticker.stop();
  }

  /// Sends every pot to its place. With [still] they are simply there. Somebody
  /// new arrives as a seed that falls into its pot. The very first pots are there
  /// from the start, unless [fall] is true.
  void aim(
    Map<String, PotSpot> spots,
    Map<String, ({PlantLook look, double growth, double droop})> all, {
    required bool still,
    bool fall = false,
  }) {
    final first = pots.isEmpty;
    pots.removeWhere((id, _) => !all.containsKey(id));
    for (final MapEntry(key: id, value: v) in all.entries) {
      final spot = spots[id]!;
      final old = pots[id];
      if (old == null) {
        pots[id] = MovingPot(v.look, spot.at, spot.unit, v.growth, v.droop)
          ..fall = still || (first && !fall) ? 0 : 1;
        continue;
      }
      if (v.growth > old.goalGrowth && !still) _waiting.add(id);
      old
        ..goal = spot.at
        ..goalUnit = spot.unit
        ..goalGrowth = v.growth
        ..goalDroop = v.droop;
      if (still) old._snap();
    }
    if (!still && pots.values.any((p) => !p._still)) wake();
  }

  void grab(String id) => pots[id]?.held = true;

  void pull(String id, double growth) {
    pots[id]?.growth = growth;
    notifyListeners();
  }

  /// The finger lets go. The plant keeps its [speed], in stages a second.
  void letGo(String id, {double speed = 0}) {
    pots[id]
      ?..held = false
      .._growing = speed.clamp(-6.0, 9.0);
    wake();
  }

  void shakeHead(String id) {
    pots[id]?.shake = .9;
    wake();
  }

  /// A small movement, for somebody who only touches it.
  void nod(String id) {
    pots[id]?.shake = .4;
    wake();
  }

  void water(String id) {
    pots[id]?.water = 1.9;
    wake();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }
}
