import 'dart:math' as math;

import 'package:flutter/scheduler.dart';

import '../../../core/core.dart';

/// Somebody between the bench and the chair, or on it.
class Walker {
  Walker(this.face, this.from, {this.held});
  final Face face;

  /// Where on the veranda, as a share of the width of the scene.
  final double from;

  /// The token in their hand.
  final void Function(Canvas canvas)? held;

  /// 0 sitting on the bench, 1 on their feet.
  double up = 0;

  /// 0 at the bench, 1 at the chair.
  double way = 0;

  /// 0 standing at the chair, 1 sitting on it.
  double sit = 0;

  /// From here on they are in the room.
  static const door = .4;
}

/// The double door and the people who come through it.
///
/// The doors hang on springs. Whoever comes in gets up, waits for them, walks
/// and sits down, and the doors close behind them. Whoever leaves is let out
/// first. It runs on its own ticker, so that nothing jumps when another page
/// lies on top meanwhile.
class RoomMotion extends ChangeNotifier {
  RoomMotion(TickerProvider vsync, {required this.onShut, required this.onAway}) {
    _ticker = vsync.createTicker(_tick);
  }

  /// The doors met in the middle.
  final VoidCallback onShut;

  /// The seat on the bench is free now.
  final VoidCallback onAway;
  late final Ticker _ticker;
  Duration _last = Duration.zero;

  /// Ajar, so that the bench can be seen.
  static const rest = .55;

  /// Pulled further than this, the next person gets up.
  static const enough = .88;

  /// 0 is shut, 1 is wide open.
  double open = rest;
  double _speed = 0;
  bool _held = false;

  /// On the way in, or on the chair.
  Walker? guest;

  /// On the way out.
  Walker? leaver;

  static const _rise = .34, _walk = 2.5, _down = .42;

  /// Nobody starts or stops at full pace.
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

  /// Lets go whoever is in the room, and brings [next] in. [out] is where the
  /// first is lost from sight, as a share of the width.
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

  /// Takes the leaves in hand. While somebody walks through they cannot be.
  void grab() => _held = leaver == null && (guest == null || guest!.sit >= 1);

  /// Pulls the leaves apart by [share] of their way. With somebody in the room
  /// they only give a little.
  void pull(double share) {
    if (!_held) return;
    final taken = guest != null;
    open = (open + share * (taken ? .12 : 1)).clamp(0, taken ? .1 : 1.04);
    _speed = 0;
    notifyListeners();
  }

  /// Lets go of the leaves, with a [push] if they were pulled all the way.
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
        // The leaves meet, and knock back a little.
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

/// The heartbeat on the wall. It runs with the campus clock and quickens with
/// the queue, without a jump when the pace changes.
class Pulse extends ChangeNotifier {
  Pulse(this._time) : _last = _time.value {
    _time.addListener(_tick);
  }
  ValueNotifier<double> _time;
  double _last;

  /// [Ambient.of] hands out another clock when the page is covered.
  set time(ValueNotifier<double> to) {
    if (to == _time) return;
    _time.removeListener(_tick);
    _time = to..addListener(_tick);
  }

  /// Beats a second, now and soon.
  double _pace = .9;
  double pace = .9;

  /// Beats so far.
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
