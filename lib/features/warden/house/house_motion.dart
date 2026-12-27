import 'dart:math' as math;

import 'package:flutter/scheduler.dart';

import '../../../core/core.dart';
import 'house_look.dart';

/// One value on a spring.
class _Spring {
  _Spring(this.stiff, this.damp);
  final double stiff;
  final double damp;
  double x = 0;
  double v = 0;
  double goal = 0;

  bool get rests => (goal - x).abs() < .002 && v.abs() < .01;

  void step(double dt) {
    if (x == goal && v == 0) return;
    v += (stiff * (goal - x) - damp * v) * dt;
    x += v * dt;
    if (rests) jump();
  }

  void jump() {
    x = goal;
    v = 0;
  }
}

/// The moving parts of one room: shutters, lamps, slips and the people at the
/// window. Each follows its goal on a spring, so a value can go a little past
/// its end.
class RoomMotion {
  RoomMotion(int people) : _up = [for (var i = 0; i < people; i++) _Spring(210, 17)];

  final _open = _Spring(150, 15);
  final _lit = _Spring(90, 17);
  final _lamp = _Spring(120, 16);
  final _slip = _Spring(260, 19);
  final List<_Spring> _up;
  double _wait = 0;
  double _wave = -1;

  /// How far the shutters are open, from 0 to 1.
  double get open => _open.x;

  /// How bright the lamp in the room is, from 0 to 1.
  double get lit => _lit.x.clamp(0.0, 1.0);

  /// How bright the amber lamp outside is, from 0 to 1. It is for somebody who
  /// should be here and is not.
  double get lamp => _lamp.x.clamp(0.0, 1.0);

  /// How far the slips on the shutter have appeared, from 0 to 1.
  double get slip => _slip.x;

  /// How far person [i] of the room has come up at the window, from 0, out of
  /// sight, to 1.
  double up(int i) => _up[i].x;

  /// How high people are in their hop, from 0 to 1. See [HouseMotion.wave].
  double get hop => _wave < 0 ? 0 : math.sin((_wave / .5).clamp(0.0, 1.0) * math.pi);

  Iterable<_Spring> get _all => [_open, _lit, _lamp, _slip, ..._up];

  void _aim(RoomSight s) {
    _open.goal = s.open ? 1 : 0;
    _lit.goal = s.lit ? 1 : 0;
    _lamp.goal = s.late ? 1 : 0;
    _slip.goal = s.slips > 0 ? 1 : 0;
    for (final (i, u) in _up.indexed) {
      u.goal = s.seen[i] ? 1 : 0;
    }
  }

  void _jump() {
    for (final s in _all) {
      s.jump();
    }
    _wait = 0;
  }

  bool _step(double dt) {
    if (_wave >= 0) {
      _wave += dt;
      if (_wave > .5) _wave = -1;
    } else if (_wave < -1) {
      _wave = math.min(-1, _wave + dt) == -1 ? 0 : _wave + dt;
    }
    if (_wait > 0) {
      _wait -= dt;
      return true;
    }
    for (final s in _all) {
      s.step(dt);
    }
    return _wave != -1 || _all.any((s) => !s.rests);
  }
}

/// Moves every room of the house towards the look set with [aim], and the
/// warden up and down the stairs. A new goal can come at any time: everything
/// goes on from where it is at that moment.
class HouseMotion extends ChangeNotifier {
  HouseMotion(TickerProvider vsync) {
    _ticker = vsync.createTicker(_tick);
  }

  late final Ticker _ticker;
  Duration _before = Duration.zero;
  List<RoomSight> sights = const [];
  List<RoomMotion> rooms = const [];

  /// The floor the warden is on, with a fraction while on the stairs, and how
  /// fast they climb.
  final _climb = _Spring(26, 9.5);
  double get climb => _climb.x;
  double get climbing => _climb.v;

  /// Sets what every room should look like. [wait] gives the seconds before a
  /// room reacts, so that lights can go out floor by floor. With [calm] the
  /// change is made at once, without motion.
  void aim(List<RoomSight> next, {required bool calm, double Function(RoomSight s)? wait}) {
    final fresh =
        rooms.length != next.length ||
        [for (final (i, r) in rooms.indexed) r._up.length == next[i].people.length].contains(false);
    if (fresh) rooms = [for (final s in next) RoomMotion(s.people.length)];
    final many =
        !fresh &&
        wait == null &&
        [
              for (final (i, r) in rooms.indexed)
                if ((next[i].open ? 1 : 0) != r._open.goal || (next[i].lit ? 1 : 0) != r._lit.goal)
                  i,
            ].length >
            5;
    sights = next;
    for (final (i, r) in rooms.indexed) {
      r._aim(next[i]);
      if (wait != null) r._wait = wait(next[i]);
      // When many rooms change at once, the change runs up the house.
      if (many) r._wait = (next[i].floor - 1) * .11 + next[i].index * .04;
      if (fresh || calm) r._jump();
    }
    _go(fresh || calm);
  }

  /// Sends the warden up or down the stairs.
  void walkTo(int floor, {required bool calm}) {
    _climb.goal = floor.toDouble();
    if (calm) _climb.jump();
    _go(calm);
  }

  /// Lets everyone at a window hop once, from the ground up. It shows that a
  /// word to the house has gone out.
  void wave() {
    for (final (i, r) in rooms.indexed) {
      r._wave = -1 - sights[i].floor * .13 - sights[i].index * .035;
    }
    _go(false);
  }

  void _go(bool still) {
    if (still) {
      notifyListeners();
    } else if (!_ticker.isActive) {
      _before = Duration.zero;
      _ticker.start();
    }
  }

  void _tick(Duration at) {
    final dt = math.min(.032, (at - _before).inMicroseconds / 1e6);
    _before = at;
    var busy = false;
    for (final r in rooms) {
      // Two short steps keep the springs steady on a slow phone.
      r._step(dt / 2);
      busy = r._step(dt / 2) || busy;
    }
    _climb.step(dt);
    notifyListeners();
    if (!busy && _climb.rests) _ticker.stop();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }
}
