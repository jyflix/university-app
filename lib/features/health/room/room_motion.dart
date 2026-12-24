import 'dart:math' as math;

import 'package:flutter/scheduler.dart';

import '../../../core/core.dart';

/// The double door and the person who comes through it.
///
/// The doors hang on springs. Whoever comes in waits for them, walks, sits
/// down, and the doors close behind them. It runs on its own ticker, so that
/// nothing jumps when another page lies on top meanwhile.
class RoomMotion extends ChangeNotifier {
  RoomMotion(TickerProvider vsync, {required this.onShut}) {
    _ticker = vsync.createTicker(_tick);
  }

  /// The doors met in the middle.
  final VoidCallback onShut;
  late final Ticker _ticker;
  Duration _last = Duration.zero;

  /// Ajar, so that the bench can be seen.
  static const rest = .5;

  /// Pulled further than this, the next person gets up.
  static const enough = .88;

  /// 0 is shut, 1 is wide open.
  double open = rest;
  double _speed = 0;
  bool _held = false;

  /// Who is between the bench and the chair, or on it.
  Face? face;

  /// Where they got up: a point on the veranda, as a share of the scene.
  Offset from = Offset.zero;

  /// 0 on the bench, 1 at the chair.
  double way = 0;

  /// 0 standing, 1 sitting.
  double sit = 0;
  bool _leaving = false;

  static const _walk = 2.5, _down = .42;

  double get _goal {
    if (face == null) return rest;
    if (_leaving) return way < .06 ? rest : 1;
    return way < .6 ? 1 : 0;
  }

  void seat(Face who) {
    face = who;
    way = sit = 1;
    _leaving = false;
    open = 0;
    notifyListeners();
  }

  void enter(Face who, Offset from, {required bool calm}) {
    if (calm) return seat(who);
    face = who;
    this.from = from;
    way = sit = 0;
    _leaving = false;
    _wake();
  }

  /// [to] is where they are lost from sight.
  void leave(Offset to, {required bool calm}) {
    if (face == null) return;
    from = to;
    if (calm) {
      face = null;
      open = rest;
      notifyListeners();
      return;
    }
    _leaving = true;
    _wake();
  }

  void grab() => _held = true;

  /// Pulls the leaves apart by [share] of their way. Taken doors only give a
  /// little.
  void pull(double share, {required bool taken}) {
    open = (open + share * (taken ? .12 : 1)).clamp(0, taken ? .1 : 1.04);
    _speed = 0;
    notifyListeners();
  }

  void letGo({required bool calm}) {
    _held = false;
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
    final there = face == null || (!_leaving && sit >= 1);
    if (still && there) {
      open = goal;
      _speed = 0;
      _ticker.stop();
    }
  }

  void _step(double dt) {
    if (face == null) return;
    if (_leaving) {
      if (sit > 0) {
        sit = math.max(0, sit - dt / _down);
      } else if (open > .7 || way < .5) {
        way = math.max(0, way - dt / (_walk * .82));
        if (way == 0) {
          face = null;
          _leaving = false;
        }
      }
    } else if (way < 1) {
      if (open > .7 || way > .5) way = math.min(1, way + dt / _walk);
    } else {
      sit = math.min(1, sit + dt / _down);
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
  final ValueNotifier<double> _time;
  double _last;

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
