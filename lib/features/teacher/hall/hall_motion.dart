import 'dart:math' as math;

import 'package:flutter/scheduler.dart';

import '../../../core/core.dart';

/// What one seat should look like.
class Seat {
  const Seat({this.here = true, this.lit = true, this.mark});

  /// Somebody sits there.
  final bool here;

  /// In colour. False while the register does not know about them.
  final bool lit;
  final Mark? mark;

  /// Marked as not in the room: the seat is empty.
  bool get away => mark == Mark.absent || mark == Mark.excused;
}

/// One value on a spring.
class _Spring {
  _Spring(this.x, {this.stiff = 260, this.damp = 20});
  double x;
  double v = 0;
  double goal = 0;
  final double stiff;
  final double damp;

  bool get rests => (goal - x).abs() < .002 && v.abs() < .01;

  void step(double dt) {
    v += (stiff * (goal - x) - damp * v) * dt;
    x += v * dt;
    if (rests) jump();
  }

  void jump() {
    x = goal;
    v = 0;
  }
}

/// A person in the hall and everything about them that moves.
class Sitter {
  Sitter(this.person);
  final Person person;
  final _lit = _Spring(0, stiff: 170, damp: 24);
  final _up = _Spring(0, stiff: 320, damp: 15);
  final _away = _Spring(0, stiff: 150, damp: 21);
  final _badge = _Spring(0, stiff: 380, damp: 19);
  double _walk = 0;
  double _walkGoal = 0;

  Mark? mark;

  /// Seconds since they were marked present by hand. Drives the tick.
  double since = 9;

  double get lit => _lit.x.clamp(0, 1);
  double get up => _up.x;
  double get away => _away.x.clamp(0, 1);
  double get badge => _badge.x;

  /// 0 outside the door, 1 in their seat.
  double get walk => _walk;

  void _aim(Seat s) {
    if (s.mark == Mark.present && mark != Mark.present && !s.away) since = 0;
    // The badge drops back and pops again when it changes.
    if (s.mark != mark) _badge.x = math.min(_badge.x, .3);
    mark = s.mark;
    _lit.goal = s.lit ? 1 : 0;
    _up.goal = s.lit ? 1 : 0;
    _away.goal = s.away ? 1 : 0;
    _badge.goal = s.mark == null || s.mark == Mark.present ? 0 : 1;
    _walkGoal = s.here ? 1 : 0;
  }

  void _jump() {
    for (final s in [_lit, _up, _away, _badge]) {
      s.jump();
    }
    _walk = _walkGoal;
    since = 9;
  }

  /// Returns true while something still moves.
  bool _step(double dt) {
    for (final s in [_lit, _up, _away, _badge]) {
      if (!s.rests || s.x != s.goal) s.step(dt);
    }
    if (_walk < _walkGoal) _walk = math.min(1, _walk + dt / 1.7);
    if (_walk > _walkGoal) _walk = math.max(0, _walk - dt / 1.1);
    since += dt;
    return since < 1 || _walk != _walkGoal || !_lit.rests || !_up.rests || !_away.rests || !_badge.rests;
  }
}

/// Moves everyone in the hall towards what the register says. Changes can come
/// at any time and are picked up in mid-flight.
class HallMotion extends ChangeNotifier {
  HallMotion(TickerProvider vsync) {
    _ticker = vsync.createTicker(_tick);
  }

  late final Ticker _ticker;
  Duration _before = Duration.zero;
  List<Sitter> sitters = [];

  /// Sets where everyone should be. New people are simply there.
  void aim(List<Person> people, Seat Function(int i) seat, {required bool calm}) {
    final fresh = sitters.length != people.length || (people.isNotEmpty && sitters.first.person.id != people.first.id);
    if (fresh) sitters = [for (final p in people) Sitter(p)];
    for (final (i, s) in sitters.indexed) {
      s._aim(seat(i));
      if (fresh || calm) s._jump();
    }
    if (fresh || calm) {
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
    for (final s in sitters) {
      // Two short steps keep the stiff springs steady on a slow phone.
      s._step(dt / 2);
      busy = s._step(dt / 2) || busy;
    }
    notifyListeners();
    if (!busy) _ticker.stop();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }
}
