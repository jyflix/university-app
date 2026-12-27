import 'dart:math' as math;

import 'package:flutter/scheduler.dart';

import '../../../core/core.dart';

/// One piece in a [Heap]: where it is, and where it was one step before.
class Pill {
  Pill(this.at, this.seed) : was = at;
  Offset at;
  Offset was;
  double angle = 0;
  double spin = 0;
  final int seed;
}

/// Loose pieces in a glass. They fall, knock into each other and settle.
///
/// A small physics simulation. It stores no speeds: they follow from how far a
/// piece has moved since the last step. That keeps the heap stable.
class Heap extends ChangeNotifier {
  Heap(
    TickerProvider vsync, {
    required this.box,
    required this.radius,
    required int lying,
    required this.onKnock,
  }) {
    final d = Dice(5);
    final across = (box.width / (radius * 2.06)).floor();
    for (var i = 0; i < lying; i++) {
      final row = i ~/ across;
      pills.add(
        Pill(
          Offset(
                box.left + radius + (i % across + (row.isOdd ? .4 : 0)) * radius * 2.06,
                box.bottom - radius - row * radius * 1.9,
              ) +
              Offset(d.unit(), d.unit()),
          i,
        )..angle = d.unit() * 6,
      );
    }
    for (var i = 0; i < 90; i++) {
      _step(1 / 60);
    }
    for (final p in pills) {
      p.was = p.at;
    }
    _ticker = vsync.createTicker(_tick);
  }

  /// The inside of the glass. Pieces come in from above.
  final Rect box;
  final double radius;

  /// Called when a falling piece hits the bottom of the glass.
  final VoidCallback onKnock;
  final pills = <Pill>[];
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  double _left = 0, _quiet = 0, _knocked = 0;
  final _dice = Dice(77);

  static const _gravity = 1500.0;

  /// Lets one piece fall into the glass from above, at [x].
  void drop(double x) {
    final p = Pill(Offset(x + (_dice.unit() - .5) * radius, box.top - radius * 2.8), pills.length)
      ..spin = (_dice.unit() - .5) * 12;
    p.was = p.at - Offset((_dice.unit() - .5) * 1.4, 6.5);
    pills.add(p);
    _wake();
  }

  /// Adds [n] pieces that lie still at once, for people who want less motion.
  void lay(int n) {
    for (var i = 0; i < n; i++) {
      pills.add(
        Pill(
          Offset(
            box.left + radius + _dice.unit() * (box.width - 2 * radius),
            box.top + _dice.unit() * box.height * .5,
          ),
          pills.length,
        )..angle = _dice.unit() * 6,
      );
    }
    for (var i = 0; i < 160; i++) {
      _step(1 / 60);
    }
    notifyListeners();
  }

  /// Takes out everything but the first [n] pieces.
  void keep(int n) {
    if (pills.length <= n) return;
    pills.removeRange(n, pills.length);
    _wake();
    notifyListeners();
  }

  void _wake() {
    _quiet = 0;
    if (_ticker.isActive) return;
    _last = Duration.zero;
    _ticker.start();
  }

  void _tick(Duration now) {
    _left += ((now - _last).inMicroseconds / 1e6).clamp(0.0, 1 / 30);
    _last = now;
    while (_left >= 1 / 120) {
      _left -= 1 / 120;
      _step(1 / 120);
    }
    notifyListeners();
    if (_quiet > .5) _ticker.stop();
  }

  void _step(double dt) {
    var fastest = 0.0;
    for (final p in pills) {
      final move = p.at - p.was;
      p.was = p.at;
      p.at += move * .992 + Offset(0, _gravity * dt * dt);
    }
    for (var round = 0; round < 3; round++) {
      for (var i = 0; i < pills.length; i++) {
        final a = pills[i];
        for (var j = i + 1; j < pills.length; j++) {
          final b = pills[j];
          final dx = b.at.dx - a.at.dx, dy = b.at.dy - a.at.dy;
          if (dx.abs() >= radius * 2 || dy.abs() >= radius * 2) continue;
          final far = math.sqrt(dx * dx + dy * dy);
          if (far >= radius * 2 || far == 0) continue;
          final push = Offset(dx, dy) / far * ((radius * 2 - far) * .5);
          a.at -= push;
          b.at += push;
        }
        _wall(a);
      }
    }
    _knocked += dt;
    for (final p in pills) {
      final speed = (p.at - p.was) / dt;
      // Friction: slow pieces lose half of their speed in every step.
      if (speed.distance < 26) p.was = Offset.lerp(p.was, p.at, .5)!;
      final before = p.spin;
      p
        ..spin = before * .985 + (speed.dx / radius - before) * .04
        ..angle += p.spin * dt;
      if (speed.distance > fastest) fastest = speed.distance;
    }
    _quiet = fastest < 14 ? _quiet + dt : 0;
  }

  void _wall(Pill p) {
    final low = box.bottom - radius;
    var x = p.at.dx, y = p.at.dy;
    if (y > low) {
      if (p.at.dy - p.was.dy > 1.4 && _knocked > .05) {
        _knocked = 0;
        onKnock();
      }
      y = low;
      // Friction on the bottom of the glass slows them down sideways.
      x += (p.was.dx - x) * .2;
    }
    if (y > box.top) x = x.clamp(box.left + radius, box.right - radius);
    p.at = Offset(x, y);
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }
}
