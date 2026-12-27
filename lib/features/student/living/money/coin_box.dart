import 'dart:math' as math;

import '../../../../core/core.dart';

/// The movement of the coins in the gullak: circles that fall, roll and knock
/// into each other. The pot is an ellipse around the origin, [rx] wide and [ry]
/// high from its middle.
class CoinBox {
  CoinBox({required this.rx, required this.ry, required this.r});
  final double rx;
  final double ry;

  /// Radius of a coin.
  final double r;

  /// Gravity, in pixels per second squared.
  static const pull = 1500.0;

  /// The middle of each coin. [turn] holds how far each has rolled, in radians.
  final List<Offset> at = [];
  final List<Offset> _was = [];
  final List<double> turn = [];
  final _dice = Dice(41);

  /// The hardest knock in the last step, in pixels a second.
  double knock = 0;

  void add([Offset? from]) {
    final p = from ?? Offset((_dice.unit() - .5) * rx * 1.1, -ry * (.2 + _dice.unit() * .5));
    at.add(p);
    _was.add(p - Offset((_dice.unit() - .5) * 2, 0));
    turn.add(_dice.unit() * 6);
  }

  void removeTop() {
    if (at.isEmpty) return;
    var top = 0;
    for (var i = 1; i < at.length; i++) {
      if (at[i].dy < at[top].dy) top = i;
    }
    at.removeAt(top);
    _was.removeAt(top);
    turn.removeAt(top);
  }

  /// Runs the movement until the coins lie still, without showing it.
  void settle() {
    for (var i = 0; i < 260; i++) {
      step(1 / 90, Offset.zero);
    }
  }

  /// Moves the coins by [dt] seconds, and returns whether any of them still moves.
  /// [push] is the acceleration of the pot, which throws the coins the other way.
  bool step(double dt, Offset push) {
    knock = 0;
    final n = at.length;
    final force = Offset(-push.dx, pull - push.dy) * (dt * dt);
    var moving = false;
    for (var i = 0; i < n; i++) {
      final v = (at[i] - _was[i]) * .994;
      _was[i] = at[i];
      at[i] += v + force;
    }
    for (var pass = 0; pass < 5; pass++) {
      for (var i = 0; i < n; i++) {
        for (var j = i + 1; j < n; j++) {
          final d = at[j] - at[i];
          final q = d.distanceSquared;
          if (q >= 4 * r * r || q == 0) continue;
          final len = math.sqrt(q);
          final nudge = d / len * ((2 * r - len) / 2);
          at[i] -= nudge;
          at[j] += nudge;
          if (pass == 0) knock = math.max(knock, nudge.distance / dt);
        }
        _keepIn(i, dt, pass);
      }
    }
    for (var i = 0; i < n; i++) {
      final d = at[i] - _was[i];
      turn[i] += d.dx / r;
      if (d.distance > 14 * dt) moving = true;
    }
    return moving;
  }

  void _keepIn(int i, double dt, int pass) {
    final w = rx - r, h = ry - r;
    final p = at[i];
    final out = math.sqrt(p.dx * p.dx / (w * w) + p.dy * p.dy / (h * h));
    if (out <= 1) return;
    final to = p / out;
    if (pass == 0) knock = math.max(knock, (p - to).distance / dt);
    at[i] = to;
    // Clay is rough, so a coin that slides along it loses speed.
    _was[i] = Offset.lerp(_was[i], to, .06)!;
  }
}
