import 'dart:math' as math;

import 'package:flutter/scheduler.dart';

import '../../../core/core.dart';

/// What one seat should look like.
class Seat {
  const Seat({this.here = true, this.lit = true, this.stands = false, this.mark});

  /// Somebody sits there.
  final bool here;

  /// Painted in colour. False, and so in pencil grey, while the register has no
  /// mark for them.
  final bool lit;

  /// Up from the bench, because it is their turn.
  final bool stands;
  final Mark? mark;

  /// Marked as not in the room: the seat is empty.
  bool get away => mark == Mark.absent || mark == Mark.excused;

  bool same(Seat o) => o.here == here && o.lit == lit && o.stands == stands && o.mark == mark;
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
  final _lit = _Spring(0, stiff: 420, damp: 38);
  final _up = _Spring(0, stiff: 320, damp: 15);
  final _away = _Spring(0, stiff: 150, damp: 21);
  final _badge = _Spring(0, stiff: 380, damp: 19);
  final _stand = _Spring(0, stiff: 210, damp: 15);
  late final _springs = [_lit, _up, _away, _badge, _stand];
  double _walk = 0;
  double _walkGoal = 0;

  Mark? mark;

  /// Seconds since they were marked present by hand. Drives the hop and the
  /// tick.
  double since = 9;

  /// What the seat was told last, and how long the news still travels.
  Seat? _told;
  double _wait = 0;

  double get lit => _lit.x.clamp(0, 1);
  double get up => _up.x;
  double get away => _away.x.clamp(0, 1);
  double get badge => _badge.x;
  double get stand => _stand.x;

  /// 0 outside the door, 1 in their seat.
  double get walk => _walk;

  /// Up from the bench as the finger passes: 0 seated, 1 at the top.
  double get hop => since < _air ? math.sin(since / _air * math.pi) : 0;

  /// The soft landing after the [hop]: from 0 to 1 and back.
  double get land =>
      since >= _air && since < _air + .2 ? math.sin((since - _air) / .2 * math.pi) : 0;
  static const _air = .32;

  /// Starts the movement towards what the seat was told last.
  void _hear() {
    final s = _told!;
    _wait = 0;
    if (s.mark == Mark.present && mark != Mark.present && !s.away) since = 0;
    // The badge drops back and pops again when it changes.
    if (s.mark != mark) _badge.x = math.min(_badge.x, .3);
    mark = s.mark;
    _lit.goal = s.lit ? 1 : 0;
    _up.goal = s.lit ? 1 : 0;
    _away.goal = s.away ? 1 : 0;
    _badge.goal = s.mark == null || s.mark == Mark.present ? 0 : 1;
    _stand.goal = s.stands ? 1 : 0;
    _walkGoal = s.here ? 1 : 0;
  }

  void _jump() {
    for (final s in _springs) {
      s.jump();
    }
    _walk = _walkGoal;
    since = 9;
  }

  /// Returns true while something still moves.
  bool _step(double dt) {
    if (_wait > 0 && (_wait -= dt) <= 0) _hear();
    for (final s in _springs) {
      if (!s.rests || s.x != s.goal) s.step(dt);
    }
    if (_walk < _walkGoal) _walk = math.min(1, _walk + dt / 1.7);
    if (_walk > _walkGoal) _walk = math.max(0, _walk - dt / 1.1);
    since += dt;
    return _wait > 0 || since < 1 || _walk != _walkGoal || _springs.any((s) => !s.rests);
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

  /// Sets where everyone should be. New people are simply there. News for half
  /// the class goes through the benches as a wave: [across] tells how far along
  /// a seat is, from 0 to 1.
  void aim(
    List<Person> people,
    Seat Function(int i) seat, {
    required bool calm,
    required double Function(int i) across,
  }) {
    final fresh =
        sitters.length != people.length ||
        (people.isNotEmpty && sitters.first.person.id != people.first.id);
    if (fresh) sitters = [for (final p in people) Sitter(p)];
    final news = [
      for (final (i, s) in sitters.indexed)
        if (!(s._told?.same(seat(i)) ?? false)) i,
    ];
    for (final i in news) {
      final s = sitters[i].._told = seat(i);
      if (fresh || calm) {
        s
          .._hear()
          .._jump();
      } else if (news.length > 4) {
        s._wait = .01 + across(i) * .6;
      } else {
        s._hear();
      }
    }
    if (fresh || calm) {
      notifyListeners();
    } else if (news.isNotEmpty && !_ticker.isActive) {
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
