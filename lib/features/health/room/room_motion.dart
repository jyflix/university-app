import 'dart:math' as math;

import 'package:flutter/scheduler.dart';

import '../../../core/core.dart';

/// Somebody on the way between the bench and the chair, or on the chair.
class Walker {
  Walker(this.face, this.from, {this.held});
  final Face face;

  /// Where on the veranda they start, or go to when they leave, as a share of the
  /// width of the scene.
  final double from;

  /// Paints the token in their hand. Null for empty hands.
  final void Function(Canvas canvas)? held;

  /// 0 is sitting on the bench, 1 is standing.
  double up = 0;

  /// 0 is at the bench, 1 is at the chair.
  double way = 0;

  /// 0 is standing at the chair, 1 is sitting on it.
  double sit = 0;

  /// The value of [way] at which they pass the door. Above it they are in the
  /// room.
  static const door = .4;
}

/// Moves the double door and the people who come through it.
///
/// The leaves of the door move on springs. Whoever is called in gets up, waits
/// until the door is open, walks in and sits down, and the door closes behind
/// them. Whoever leaves goes out first. It runs on its own ticker, so that
/// nothing jumps when another page lies on top meanwhile.
class RoomMotion extends ChangeNotifier {
  RoomMotion(TickerProvider vsync, {required this.onShut, required this.onAway}) {
    _ticker = vsync.createTicker(_tick);
  }

  /// Called when the two leaves meet in the middle.
  final VoidCallback onShut;

  /// Called when the guest has walked away from the bench, so that the others can
  /// move up.
  final VoidCallback onAway;
  late final Ticker _ticker;
  Duration _last = Duration.zero;

  /// How far the door stands open while the room is empty, so that the bench can
  /// be seen.
  static const rest = .55;

  /// How far the door has to be pulled open to call the next person in.
  static const enough = .88;

  /// How far the door is open: 0 is shut, 1 is wide open.
  double open = rest;
  double _speed = 0;
  bool _held = false;

  /// Whoever is on the way in, or on the chair.
  Walker? guest;

  /// Whoever is on the way out.
  Walker? leaver;

  static const _rise = .34, _walk = 2.5, _down = .42;

  /// The walking pace at this point of the way: slower at both ends.
  static double _pace(double way) =>
      1.28 * math.min(1, .3 + way * 5) * math.min(1, .35 + (1 - way) * 4);

  double get _goal {
    if ((leaver?.way ?? 0) > .06 || (guest?.way ?? 1) < .6) return 1;
    return guest == null ? rest : 0;
  }

  /// Puts [who] on the chair at once. Null leaves the room empty.
  void seat(Walker? who) {
    guest = who
      ?..up = 1
      ..way = 1
      ..sit = 1;
    leaver = null;
    open = who == null ? rest : 0;
    notifyListeners();
  }

  /// Sends whoever is in the room out, and brings [next] in. Null brings nobody.
  /// [out] is where the one who leaves goes out of sight, as a share of the width.
  /// With [calm] both happen at once, without walking.
  void change(Walker? next, {required double out, required bool calm}) {
    if (calm) return seat(next);
    if (guest case final was?) {
      leaver = Walker(was.face, out)
        ..up = 1
        ..way = was.way
        ..sit = was.sit;
    }
    guest = next;
    _wake();
  }

  /// A finger takes hold of the door. This does nothing while somebody is walking.
  void grab() => _held = leaver == null && (guest == null || guest!.sit >= 1);

  /// Pulls the leaves apart by [share] of their full way. While somebody is in the
  /// room they only give a little.
  void pull(double share) {
    if (!_held) return;
    final taken = guest != null;
    open = (open + share * (taken ? .12 : 1)).clamp(0, taken ? .1 : 1.04);
    _speed = 0;
    notifyListeners();
  }

  /// The finger lets go of the door. With [push] it runs on open by itself.
  void letGo({required bool calm, bool push = false}) {
    if (!_held) return;
    _held = false;
    if (push) _speed = 1.6;
    if (calm) {
      open = _goal;
      notifyListeners();
    } else {
      _wake();
    }
  }

  void _wake() {
    if (_ticker.isActive) return;
    _last = Duration.zero;
    _ticker.start();
  }

  void _tick(Duration now) {
    final dt = ((now - _last).inMicroseconds / 1e6).clamp(0.0, 1 / 30);
    _last = now;
    final goal = _goal;
    if (!_held) {
      final was = open;
      _speed += ((goal - open) * 62 - _speed * 12.5) * dt;
      open += _speed * dt;
      if (open <= 0) {
        // The leaves meet, and bounce back a little.
        if (was > 0) onShut();
        open = 0;
        _speed = _speed.abs() * .18;
      }
    }
    _step(dt);
    notifyListeners();
    final still = !_held && (goal - open).abs() < .002 && _speed.abs() < .01;
    if (still && leaver == null && (guest?.sit ?? 1) >= 1) {
      open = goal;
      _speed = 0;
      _ticker.stop();
    }
  }

  void _step(double dt) {
    if (leaver case final l?) {
      if (l.sit > 0) {
        l.sit = math.max(0, l.sit - dt / _down);
      } else if (open > .7 || l.way < .5) {
        l.way = math.max(0, l.way - dt / _walk * 1.2 * _pace(l.way));
        if (l.way == 0) leaver = null;
      }
    }
    if (guest case final g?) {
      if (g.up < 1) {
        g.up = math.min(1, g.up + dt / _rise);
      } else if (g.way < 1) {
        final clear = (open > .7 || g.way > .5) && (leaver?.way ?? 0) < .3;
        if (!clear) return;
        final was = g.way;
        g.way = math.min(1, was + dt / _walk * _pace(was));
        if (was < .2 && g.way >= .2) onAway();
      } else {
        g.sit = math.min(1, g.sit + dt / _down);
      }
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }
}

/// Counts the heartbeats of the line on the wall. When [pace] changes, the beat
/// gets there gradually, without a jump.
class Pulse extends ChangeNotifier {
  Pulse(this._time) : _last = _time.value {
    _time.addListener(_tick);
  }
  ValueNotifier<double> _time;
  double _last;

  /// The clock it runs by. It has to be set again when dependencies change,
  /// because [Ambient.of] returns another clock while the page is covered.
  set time(ValueNotifier<double> to) {
    if (to == _time) return;
    _time.removeListener(_tick);
    _time = to..addListener(_tick);
  }

  /// Beats per second at this moment. It moves gradually towards [pace].
  double _pace = .9;

  /// The beats per second to reach.
  double pace = .9;

  /// How many beats there have been, with the part of the current one as fraction.
  double beats = 11.36;

  void _tick() {
    final dt = (_time.value - _last).clamp(0.0, .1);
    _last = _time.value;
    _pace += (pace - _pace) * math.min(1, dt * 1.4);
    beats += _pace * dt;
    notifyListeners();
  }

  @override
  void dispose() {
    _time.removeListener(_tick);
    super.dispose();
  }
}
