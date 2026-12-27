import 'dart:math' as math;

import 'package:flutter/scheduler.dart';

import '../../../core/core.dart';
import 'jar_plan.dart';

/// A coin on its way into the jar, or lying at the bottom of it.
class Coin {
  Coin(this.x, this.y, {this.slot = 0});
  double x, y;
  double vy = 0;
  double turn = 0;

  /// Place in the heap at the bottom.
  int slot;
  bool wet = false;
  bool lies = false;
}

/// A splash of gold in the air, or its mark on the counter.
class Drop {
  Drop(this.at, this.v, this.r);
  Offset at;
  Offset v;
  final double r;

  /// Seconds since it hit the counter. Null while it flies.
  double? spilt;
}

/// The jar and what is in it. The surface is a row of columns, each on its own
/// spring and tied to its neighbours, so it sloshes, ripples and calms down as
/// a liquid does. It runs only while something moves.
class Liquid extends ChangeNotifier {
  Liquid(TickerProvider vsync, {required double share, required this.onSplash})
    : level = share,
      _goal = share {
    _ticker = vsync.createTicker(_tick);
  }

  /// Called when a coin goes under the surface.
  final VoidCallback onSplash;
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  late JarPlan plan;

  static const columns = 40;

  /// How far each column of the surface stands above the level, in pixels.
  final heights = List<double>.filled(columns, 0);
  final _speeds = List<double>.filled(columns, 0);

  /// How full the jar looks at this moment, as a share of all that was billed.
  double level;
  double _levelV = 0;
  double _goal;

  /// How far the jar is from its place, in pixels, and how far it leans, in
  /// radians.
  double shift = 0, tilt = 0;
  double _shiftV = 0, _tiltV = 0, _push = 0;
  bool held = false;
  double _wantShift = 0, _wantTilt = 0;

  final coins = <Coin>[];
  final drops = <Drop>[];
  final _dice = math.Random(7);

  /// Coins still to be dropped, and seconds until the next one.
  int _queued = 0;
  double _wait = 0;

  /// How wild the surface is, for bubbles and the light on the counter.
  double stir = 0;

  void _wake() {
    if (_ticker.isActive) return;
    _last = Duration.zero;
    _ticker.start();
  }

  /// Puts [n] coins at the bottom at once, without a fall. No more than [most]
  /// are drawn.
  void lay(int n) {
    coins.clear();
    for (var i = 0; i < math.min(n, most); i++) {
      coins.add(_resting(i));
    }
  }

  static const most = 14;

  Coin _resting(int slot) {
    final at = _place(slot);
    return Coin(at.dx, at.dy, slot: slot)
      ..lies = true
      ..wet = true;
  }

  /// Where the coin with this [slot] lies. The heap is built in rows, five coins
  /// at the bottom and one fewer in each row above.
  Offset _place(int slot) {
    var row = 0, i = slot, n = 5;
    while (i >= n && n > 1) {
      i -= n;
      n--;
      row++;
    }
    final gap = plan.wide * .155;
    return Offset(
      (i - (n - 1) / 2) * gap + (row.isOdd ? 2 : -2),
      plan.floor - 3 - row * plan.tall * .034,
    );
  }

  /// A payment came in: a coin falls, and once it is under, the level rises to
  /// [share].
  void pay(double share, {required bool calm}) {
    _goal = share;
    if (calm) {
      level = share;
      _levelV = 0;
      if (coins.length < most) coins.add(_resting(coins.length));
      notifyListeners();
      return;
    }
    _queued++;
    _wake();
  }

  /// Moves the level to [share] without a coin, for a new bill or a concession.
  void settleAt(double share, {required bool calm}) {
    _goal = share;
    if (calm) {
      level = share;
      notifyListeners();
    } else {
      _wake();
    }
  }

  void grab() {
    held = true;
    _wantShift = shift;
    _wantTilt = tilt;
    _wake();
  }

  /// The finger is [dx] from where it took hold. Past the end of its slide the
  /// jar tips over the finger.
  void drag(double dx, {required bool calm}) {
    final room = plan.slide;
    _wantShift = dx.clamp(-room, room);
    final over = dx - _wantShift;
    _wantTilt = (over / plan.tall * .8).clamp(-.34, .34);
    if (calm) {
      shift = _wantShift;
      tilt = _wantTilt;
      _level();
      notifyListeners();
    } else {
      _wake();
    }
  }

  void letGo({required bool calm}) {
    held = false;
    if (calm) {
      shift = tilt = 0;
      _level();
      notifyListeners();
    } else {
      _wake();
    }
  }

  /// A nudge, for a tap and for people who do not drag.
  void rock() {
    _shiftV += 520;
    _tiltV += 1.6;
    _wake();
  }

  /// Pushes the surface down around [x], measured from the middle of the jar.
  void poke(double x, double power) {
    final half = plan.wide / 2;
    final at = ((x + half) / (half * 2) * (columns - 1)).clamp(0.0, columns - 1.0);
    for (var i = 0; i < columns; i++) {
      final d = (i - at).abs();
      if (d < 5) _speeds[i] -= power * math.cos(d / 5 * math.pi / 2);
    }
    _wake();
  }

  double _x(int i) => (i / (columns - 1) * 2 - 1) * plan.wide / 2;

  /// Makes the surface flat at once, even in a jar that leans.
  void _level() {
    for (var i = 0; i < columns; i++) {
      heights[i] = _x(i) * math.tan(tilt);
      _speeds[i] = 0;
    }
  }

  void _tick(Duration now) {
    final dt = ((now - _last).inMicroseconds / 1e6).clamp(0.0, 1 / 30);
    _last = now;
    const step = 1 / 240;
    for (var left = dt; left > 1e-6; left -= step) {
      _step(math.min(step, left));
    }
    _coins(dt);
    _drops(dt);
    if (_atRest) {
      _ticker.stop();
      shift = tilt = _shiftV = _tiltV = _push = 0;
      level = _goal;
      heights.fillRange(0, columns, 0);
      _speeds.fillRange(0, columns, 0);
    }
    notifyListeners();
  }

  bool get _atRest {
    if (held || _queued > 0 || drops.isNotEmpty || coins.any((c) => !c.lies)) return false;
    if (shift.abs() > .2 ||
        tilt.abs() > .002 ||
        _shiftV.abs() > 2 ||
        _tiltV.abs() > .01 ||
        (level - _goal).abs() > .0005) {
      return false;
    }
    for (var i = 0; i < columns; i++) {
      if (heights[i].abs() > .25 || _speeds[i].abs() > 2) return false;
    }
    return true;
  }

  void _step(double dt) {
    final before = _shiftV;
    if (held) {
      final was = shift;
      shift += (_wantShift - shift) * (1 - math.exp(-dt * 55));
      _shiftV = (shift - was) / dt;
      _tiltV += ((_wantTilt - tilt) * 620 - _tiltV * 34) * dt;
    } else {
      _shiftV += (-shift * 130 - _shiftV * 13) * dt;
      shift += _shiftV * dt;
      _tiltV += (-tilt * 210 - _tiltV * 11) * dt;
    }
    tilt += _tiltV * dt;
    // When the jar speeds up or slows down, the liquid piles up on one side.
    final pull = (_shiftV - before) / dt;
    _push += (pull.clamp(-9000, 9000) - _push) * (1 - math.exp(-dt * 26));
    final slope = (math.tan(tilt) - _push / 5200).clamp(-.62, .62);

    const tie = 3600.0, spring = 92.0, drag = 1.9;
    var sum = 0.0, wild = 0.0;
    for (var i = 0; i < columns; i++) {
      final left = heights[i == 0 ? 0 : i - 1], right = heights[i == columns - 1 ? i : i + 1];
      _speeds[i] +=
          (tie * (left + right - 2 * heights[i]) +
              spring * (slope * _x(i) - heights[i]) -
              drag * _speeds[i]) *
          dt;
    }
    for (var i = 0; i < columns; i++) {
      heights[i] = (heights[i] + _speeds[i] * dt).clamp(-plan.tall * .24, plan.tall * .24);
      sum += heights[i];
      wild += _speeds[i].abs();
    }
    for (var i = 0; i < columns; i++) {
      heights[i] -= sum / columns;
    }
    stir += ((wild / columns / 90).clamp(0, 1) - stir) * (1 - math.exp(-dt * 5));
    _levelV += ((_shown - level) * 46 - _levelV * 9) * dt;
    level += _levelV * dt;
    _spill(dt);
  }

  /// The level to move towards. It stays where it is until every coin that is
  /// on its way has gone under.
  double get _shown => _queued > 0 || coins.any((c) => !c.wet) ? level : _goal;

  /// Throws drops out of the mouth when a wave runs up the glass.
  void _spill(double dt) {
    for (final (i, side) in const [(1, -1.0), (columns - 2, 1.0)]) {
      if (_speeds[i] < 150 ||
          heights[i] < plan.tall * .045 ||
          _dice.nextDouble() > dt * 34 ||
          drops.length > 26) {
        continue;
      }
      final from = plan.foot + Offset(shift + side * plan.neck * .5, plan.mouth + 3);
      drops.add(
        Drop(
          from,
          Offset(
            side * (20 + _dice.nextDouble() * 120) + _shiftV * .1,
            -110 - _dice.nextDouble() * 150,
          ),
          1.8 + _dice.nextDouble() * 2.6,
        ),
      );
    }
  }

  double get surface => plan.floor - plan.full * level;

  void _coins(double dt) {
    if (_queued > 0) {
      _wait -= dt;
      if (_wait <= 0) {
        _queued--;
        _wait = .42;
        if (coins.length >= most) coins.removeAt(0);
        coins.add(
          Coin(
            (_dice.nextDouble() - .5) * plan.neck * .7,
            plan.mouth - plan.tall * .95,
            slot: coins.length,
          ),
        );
      }
    }
    for (final c in coins) {
      if (c.lies) continue;
      if (!c.wet) {
        c
          ..vy += 1500 * dt
          ..y += c.vy * dt
          ..turn += dt * 9;
        if (c.y >= surface) {
          c
            ..wet = true
            ..vy = 120;
          poke(c.x, 330);
          for (var i = 0; i < 9; i++) {
            final a = (i / 8 - .5) * 1.5;
            drops.add(
              Drop(
                plan.foot + Offset(shift + c.x + a * 14, surface - 4),
                Offset(a * 120, -230 - _dice.nextDouble() * 130),
                1.6 + _dice.nextDouble() * 2.4,
              ),
            );
          }
          onSplash();
        }
      } else {
        final to = _place(c.slot);
        c
          ..vy += (78 - c.vy) * (1 - math.exp(-dt * 3))
          ..y += c.vy * dt
          ..turn += dt * 3.4
          ..x += (to.dx + math.sin(c.y * .07) * 9 - c.x) * (1 - math.exp(-dt * 2.4));
        if (c.y >= to.dy) {
          c
            ..x = to.dx
            ..y = to.dy
            ..turn = 0
            ..lies = true;
        }
      }
    }
  }

  void _drops(double dt) {
    final table = plan.foot.dy + 6;
    for (final d in drops) {
      if (d.spilt case final since?) {
        d.spilt = since + dt;
        continue;
      }
      d
        ..v += Offset(0, 1250 * dt)
        ..at += d.v * dt;
      final x = d.at.dx - plan.foot.dx - shift;
      if (d.v.dy > 0 && x.abs() < plan.wide / 2 - 4 && d.at.dy - plan.foot.dy > surface) {
        d.spilt = 9;
        poke(x, 26);
      } else if (d.at.dy > table + d.r * 2) {
        d.spilt = 0;
      }
    }
    drops.removeWhere((d) => (d.spilt ?? 0) > 1.5);
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }
}
