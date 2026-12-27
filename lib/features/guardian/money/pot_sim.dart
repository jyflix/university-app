import 'dart:math' as math;

import 'package:flutter/scheduler.dart';

import '../../../core/core.dart';

/// The coins and notes a guardian can put into the pot, in rupees, smallest
/// first. Below a hundred it is a coin.
const purse = [10, 20, 100, 200, 500];

/// Whether a piece of [worth] rupees is made of paper. Notes flutter, coins
/// drop.
bool isNote(int worth) => worth >= 100;

/// Where everything stands in the scene of a given size.
class PotPlan {
  PotPlan(this.size, {required this.top});
  final Size size;

  /// How far up the niche may reach, measured from the top.
  final double top;

  double get noteWide => math.min(114, (size.width - 40 - 24) / 3);
  double get noteTall => noteWide * .45;
  double get coin => size.height < 400 ? 22 : 25;

  /// The front edge of the wall shelf.
  late final double shelf = size.height - noteTall - 42;
  late final Offset foot = Offset(size.width * .725, shelf + 7);

  /// Height of the pot without its knob.
  late final double pot = math.min(size.width * .35, (shelf - top) * .72);
  late final Offset slot = foot - Offset(0, pot * .79);
  late final Rect niche = Rect.fromLTRB(
    foot.dx - pot * .71,
    math.max(top, foot.dy - pot * 1.7),
    foot.dx + pot * .71,
    shelf,
  );

  Offset home(int worth) {
    final i = purse.indexOf(worth);
    if (!isNote(worth)) return Offset(20 + coin + i * (coin * 2 + 16), shelf - coin + 5);
    final room = (size.width - 40 - noteWide * 3) / 2;
    return Offset(
      20 + noteWide / 2 + (i - 2) * (noteWide + room),
      shelf + (size.height - shelf) / 2 + 5,
    );
  }

  /// The area where a finger picks up the coin or note of this [worth]. It is at
  /// least as large as a fingertip.
  Rect reach(int worth) => isNote(worth)
      ? Rect.fromCenter(
          center: home(worth),
          width: noteWide + 8,
          height: math.max(48, noteTall + 10),
        )
      : Rect.fromCenter(
          center: home(worth),
          width: coin * 2 + 12,
          height: math.max(50, coin * 2 + 8),
        );
}

/// A coin or note on its way.
class Piece {
  Piece(this.worth, this.at, {this.held = false}) : from = at;
  final int worth;
  Offset at;
  Offset from;
  bool held;

  /// Whether it is going into the pot. A piece that is neither held nor going
  /// returns to its place on the shelf.
  bool going = false;
  double t = 0;
  double turn = 0;
  double fromTurn = 0;

  /// How much a note is curved by the air.
  double bend = 0;

  /// How far the piece has gone into the slot, from 0 to 1.
  double get sunk => going ? ((t - .56) / .44).clamp(0.0, 1.0) : 0;
}

/// Moves the money. Coins are heavy and stay close to the finger; notes trail
/// behind it and curl. It runs only while something moves.
class PotSim extends ChangeNotifier {
  PotSim(TickerProvider vsync, {required this.onLand}) {
    _ticker = vsync.createTicker(_tick);
  }

  /// Called with the worth of a piece when it has fallen into the pot.
  final ValueChanged<int> onLand;
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  late PotPlan plan;

  final List<Piece> moving = [];
  Offset _finger = Offset.zero;

  /// How far the pot is squeezed, and how it rocks.
  double squash = 0, rock = 0;
  double _squashV = 0, _rockV = 0;

  Piece? get _held => moving.where((p) => p.held).firstOrNull;

  /// Whether the piece in hand would go in if it were let go here.
  bool get over => switch (_held) {
    final p? => _hits(p.at),
    null => false,
  };

  /// Whether [at] is on the pot or anywhere above it. From there a piece falls
  /// in.
  bool _hits(Offset at) =>
      (at.dx - plan.foot.dx).abs() < plan.pot * .62 + 26 && at.dy < plan.foot.dy + 26;

  void _wake() {
    if (_ticker.isActive) return;
    _last = Duration.zero;
    _ticker.start();
  }

  void grab(int worth, Offset finger) {
    _finger = finger;
    moving.add(Piece(worth, plan.home(worth), held: true));
    _wake();
  }

  void drag(Offset finger) => _finger = finger;

  /// Lets go with [speed]. A light tap also sends the piece in.
  /// Returns whether it is going into the pot.
  bool letGo(Offset speed, {required bool tapped}) {
    final p = _held;
    if (p == null) return false;
    final fling = Offset.fromDirection(speed.direction, math.min(speed.distance * .13, 130));
    p
      ..held = false
      ..t = 0
      ..from = p.at
      ..fromTurn = p.turn
      ..going = tapped || _hits(p.at) || _hits(p.at + fling);
    _wake();
    return p.going;
  }

  void toss(int worth) {
    moving.add(Piece(worth, plan.home(worth))..going = true);
    _wake();
  }

  /// The pot rocks on its foot, as when it is picked up and put down.
  void shake() {
    _rockV = 2.6;
    _squashV = -2;
    _wake();
  }

  void clear() {
    moving.clear();
    squash = rock = _squashV = _rockV = 0;
    if (_ticker.isActive) _ticker.stop();
    notifyListeners();
  }

  void _tick(Duration now) {
    final dt = ((now - _last).inMicroseconds / 1e6).clamp(0.0, 1 / 30);
    _last = now;
    for (final p in [...moving]) {
      p.held ? _follow(p, dt) : (p.going ? _sink(p, dt) : _return(p, dt));
    }
    const step = 1 / 240;
    for (var left = dt; left > 0; left -= step) {
      _squashV += (-squash * 420 - _squashV * 15) * step;
      squash += _squashV * step;
      _rockV += (-rock * 170 - _rockV * 5) * step;
      rock += _rockV * step;
    }
    if (moving.isEmpty &&
        squash.abs() + _squashV.abs() * .02 + rock.abs() + _rockV.abs() * .02 < .002) {
      squash = rock = _squashV = _rockV = 0;
      _ticker.stop();
    }
    notifyListeners();
  }

  void _follow(Piece p, double dt) {
    final note = isNote(p.worth);
    // Held a little above the finger, so it can be seen.
    final goal = _finger - Offset(0, note ? 18 : 12);
    final before = p.at;
    p.at = Offset.lerp(p.at, goal, 1 - math.exp(-dt * (note ? 13 : 24)))!;
    final v = dt == 0 ? Offset.zero : (p.at - before) / dt;
    final ease = 1 - math.exp(-dt * 10);
    p.turn += ((v.dx * (note ? .0007 : .0011)).clamp(-.7, .7) - p.turn) * ease;
    p.bend += ((v.dy * .012 + v.dx.abs() * .004).clamp(-13, 13) - p.bend) * ease;
  }

  void _return(Piece p, double dt) {
    p.t += dt / .42;
    final e = Moves.spring.transform(p.t.clamp(0, 1));
    p
      ..at = Offset.lerp(p.from, plan.home(p.worth), e)!
      ..turn = p.fromTurn * (1 - e)
      ..bend = p.bend * (1 - e);
    if (p.t >= 1) moving.remove(p);
  }

  void _sink(Piece p, double dt) {
    final note = isNote(p.worth);
    p.t += dt / (note ? .74 : .56);
    final half = note ? plan.noteWide / 2 : plan.coin;
    final above = plan.slot - Offset(0, half + 6);
    if (p.t < .56) {
      final e = Curves.easeInOutCubic.transform(p.t / .56);
      p
        ..at = Offset.lerp(p.from, above, e)! - Offset(0, math.sin(e * math.pi) * 34)
        ..turn = p.fromTurn + ((note ? math.pi / 2 : 0) - p.fromTurn) * e
        ..bend = p.bend * (1 - e);
    } else {
      final fall = p.sunk;
      p.at =
          above + Offset(0, (half * 2 + 12) * (note ? Curves.easeIn.transform(fall) : fall * fall));
    }
    if (p.t >= 1) {
      moving.remove(p);
      _squashV += note ? 1.1 : 2.4;
      _rockV += note ? .25 : .5;
      onLand(p.worth);
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }
}
