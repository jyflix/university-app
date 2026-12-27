import 'dart:math' as math;

import 'package:flutter/scheduler.dart';

import '../../../core/core.dart';
import '../orders.dart';
import 'kitchen_layout.dart';
import 'ticket.dart';

/// The movement in the kitchen scene. Each ticket hangs from its clip as a
/// pendulum, so whatever moves the clip (a finger, a push along the rail, a
/// neighbour) swings it. Listeners are told after every step.
class KitchenWorld extends ChangeNotifier {
  KitchenWorld(TickerProvider vsync, {required this.onLand, required this.onRest}) {
    _ticker = vsync.createTicker(_tick);
  }

  /// Called when a ticket has dropped into its pan or arrived on the counter.
  final void Function(Ticket t) onLand;

  /// Called when the rail, or everything, has come to rest.
  final VoidCallback onRest;

  late final Ticker _ticker;
  Duration _before = Duration.zero;
  final List<Ticket> tickets = [];
  KitchenLayout? _layout;
  bool _calm = false;

  /// Whether everything stands still because the scene is out of view.
  bool _waits = false;
  set waits(bool v) {
    if (v == _waits) return;
    _waits = v;
    v ? _ticker.stop() : wake();
  }

  /// The ticket under a finger, and where the finger wants it.
  Ticket? held;
  Offset _want = Offset.zero;

  /// How far the rail is pushed along, and how fast.
  double push = 0;
  double _pushSpeed = 0;
  double _pushBefore = 0;
  bool pushing = false;
  bool _glides = false;

  /// The [push] that the rail runs to by itself after a tap on one of its signs.
  double? _runsTo;
  final signs = (left: RailSign(), right: RailSign());

  /// How brightly the spot that would take the held ticket is lit. Keys are
  /// whether it is a burner, and its number.
  final _lit = <(bool, int), double>{};

  /// How far the towel hangs down, 0 to 1. It comes when there are no tickets.
  double idle = 0;

  /// Seconds since the bell was struck.
  double rang = 9;

  /// Gravity in pixels per second squared. It makes a ticket swing about once a
  /// second.
  static const _gravity = 3300.0;

  /// How much a ticket swings from its own movement along the rail. At 1 the
  /// paper would fly up whenever a neighbour leaves and the others close the gap.
  static const _eased = .5;

  List<Ticket> get _hanging => [
    for (final t in tickets)
      if (t.hangs) t,
  ]..sort((a, b) => oldestFirst(a.order, b.order));
  int _most(int Function(Ticket) of, bool Function(Ticket) here) =>
      tickets.where(here).fold(_layout?.least ?? 3, (n, t) => math.max(n, of(t) + 1));
  int get burners => _most((t) => t.burner, _usesBurner);
  int get places => _most((t) => t.place, _usesPlace);
  static bool _usesBurner(Ticket t) => t.at == OrderStatus.cooking || t.pan > .02;
  static bool _usesPlace(Ticket t) => t.at == OrderStatus.ready || t.plate > .02;

  /// The free burner, or place on the counter, nearest to [x]. One more is
  /// made when all are taken. Without an [x] they fill up from [from].
  int _free(Ticket who, {required bool stove, double? x, int from = 0}) {
    final n = stove ? burners : places, l = _layout;
    final taken = {
      for (final t in tickets)
        if (t != who && (stove ? _usesBurner(t) : _usesPlace(t))) stove ? t.burner : t.place,
    };
    final free = [
      for (var i = 0; i < n; i++)
        if (!taken.contains((from + i) % n)) (from + i) % n,
    ];
    if (free.isEmpty) return n;
    if (x == null || l == null) return free.first;
    double off(int i) => ((stove ? l.burner(i, n) : l.place(i, n)) - x).abs();
    return free.reduce((a, b) => off(b) < off(a) ? b : a);
  }

  /// The spot under the held ticket: where it goes if the finger lets go now.
  (bool, int)? get _aim {
    final t = held;
    if (t == null || !t.loose || t.goes || t.at == OrderStatus.ready) return null;
    return (t.hangs, _free(t, stove: t.hangs, x: t.p.dx));
  }

  /// How far burner [i], or place [i] on the counter, is lit for the ticket
  /// that hangs over it.
  double lit(int i, {required bool stove}) =>
      _calm ? (_aim == (stove, i) ? 1 : 0) : _lit[(stove, i)] ?? 0;

  /// How many tickets hang mostly beyond the left and the right edge.
  ({int left, int right}) get beyond {
    final l = _layout;
    if (l == null) return (left: 0, right: 0);
    final all = _hanging, give = l.ticket.width * .1;
    final at = [
      for (var i = 0; i < all.length; i++)
        if (all[i] != held) l.slot(i, all.length) + push,
    ];
    return (
      left: at.where((x) => x < give).length,
      right: at.where((x) => x > l.size.width - give).length,
    );
  }

  /// Brings the signs and the towel closer to where they belong; at a [much] of
  /// 1 they are there. Returns whether they are still on their way.
  bool _show(double much) {
    double towards(double x, double to) => (to - x).abs() < .01 ? to : x + (to - x) * much;
    final now = beyond, rest = tickets.isEmpty ? 1.0 : 0.0;
    var busy = false;
    for (final (sign, n) in [(signs.left, now.left), (signs.right, now.right)]) {
      if (n > 0) sign.count = n;
      final to = n > 0 ? 1.0 : 0.0;
      sign.out = towards(sign.out, to);
      busy = busy || sign.out != to;
    }
    idle = towards(idle, rest);
    return busy || idle != rest;
  }

  /// The area where a screen reader finds [t], as if everything were at rest.
  Rect spot(Ticket t) {
    final l = _layout!;
    return switch (t.at) {
      OrderStatus.placed => _home(t) - Offset(l.ticket.width / 2, 0) & l.ticket,
      OrderStatus.cooking => Rect.fromCenter(
        center: Offset(l.burner(t.burner, burners), l.stove),
        width: 56,
        height: 56,
      ),
      _ => Rect.fromCenter(
        center: Offset(l.place(t.place, places), l.counter + 12),
        width: 56,
        height: 48,
      ),
    };
  }

  Offset _home(Ticket t) {
    final l = _layout!;
    switch (t.at) {
      case OrderStatus.placed:
        final all = _hanging;
        return Offset(l.slot(all.indexOf(t), all.length) + push, l.rail);
      case OrderStatus.cooking:
        return Offset(l.burner(t.burner, burners), l.stove + 3);
      case OrderStatus.ready || OrderStatus.collected || OrderStatus.cancelled:
        return Offset(
          l.place(t.place, places) + l.plate(places) * .95,
          l.counter + l.plateDrop(places) * .7,
        );
    }
  }

  /// Gives everything its place in a scene of this size. What has come to rest
  /// moves along with the scene when that grows or shrinks.
  void fit(KitchenLayout layout) {
    if (layout == _layout) return;
    final first = _layout == null;
    final was = first ? null : {for (final t in tickets) t: _home(t)};
    _layout = layout;
    for (final t in tickets) {
      if (first) {
        _settle(t);
      } else if (t != held) {
        t.p += _home(t) - was![t]!;
      }
    }
    _show(1);
  }

  /// Brings the picture in line with the orders. What is there before the first
  /// [fit] simply hangs in its place. Later tickets run in along the rail; the
  /// ones that moved on fly to their next place from wherever they are.
  void sync(List<Order> orders, {required bool calm}) {
    _calm = calm;
    final ids = {for (final o in orders) o.id};
    tickets.removeWhere((t) => !ids.contains(t.order.id) && t.order.live);
    for (final o in orders) {
      final t = tickets.where((t) => t.order.id == o.id).firstOrNull;
      if (t != null) {
        t.order = o;
        continue;
      }
      final n = Ticket(o);
      // One alone stands in the middle. More fill up from the left.
      final from = orders.length == 1 ? (_layout?.least ?? 3) ~/ 2 : 0;
      if (o.status == OrderStatus.cooking) n.burner = _free(n, stove: true, from: from);
      if (o.status == OrderStatus.ready) n.place = _free(n, stove: false, from: from);
      tickets.add(n);
      if (_layout case final l? when !calm) {
        final home = _home(n);
        n
          ..p = Offset(math.max(home.dx, l.size.width) + l.ticket.width, home.dy)
          ..landed = n.hangs;
      }
    }
    for (final t in tickets) {
      if (t.at != t.order.status) _moveOn(t);
    }
    if (calm) tickets.removeWhere((t) => t.goes);
    wake();
  }

  /// Sends [t] to the place for the new status of its order: the free burner, or
  /// the free place on the counter, nearest to where it is.
  void _moveOn(Ticket t) {
    if (held == t) held = null;
    t.at = t.order.status;
    t.loose = false;
    if (t.at == OrderStatus.cooking) {
      t.burner = _free(t, stove: true, x: t.p.dx);
      // The gas was lit for it already, and stays on.
      t.heat = math.max(t.heat, .7 * (_lit[(true, t.burner)] ?? 0));
    }
    if (t.at == OrderStatus.ready) t.place = _free(t, stove: false, x: t.p.dx);
    t.landed = t.goes;
    if (!_calm) return;
    _settle(t);
    if (!t.goes) onLand(t);
  }

  void _settle(Ticket t) => t
    ..p = _home(t)
    ..v = Offset.zero
    ..angle = _lean(t)
    ..spin = 0
    ..whole = t.hangs ? 1 : 0
    ..landed = true
    ..pan = t.at == OrderStatus.cooking ? 1 : 0
    ..heat = t.at == OrderStatus.cooking ? 1 : 0
    ..plate = t.at == OrderStatus.ready ? 1 : 0;

  /// Stubs are never stuck on quite straight.
  double _lean(Ticket t) => t.hangs ? 0 : (t.order.token % 5 - 2) * .035;

  void wake() {
    if (_calm) {
      // Without motion, every ticket that is not held is put in its place at
      // once.
      if (_layout != null) {
        for (final t in tickets) {
          if (t != held) _settle(t);
        }
        _show(1);
      }
      notifyListeners();
    } else if (!_ticker.isActive && !_waits) {
      _before = Duration.zero;
      _ticker.start();
    }
  }

  /// Sets everything on the rail swinging a little, as when the door opens.
  void stir() {
    for (final (i, t) in _hanging.indexed) {
      t.spin += 1.5 - i * .35;
    }
    wake();
  }

  /// The ticket nearest to a touch at [at], or null when none is close enough.
  Ticket? ticketAt(Offset at) {
    final l = _layout!;
    Ticket? best;
    var near = double.infinity;
    for (final t in tickets) {
      if (t.goes) continue;
      final (Offset middle, Size reach) = switch (t.at) {
        OrderStatus.placed => (
          t.p + Offset(0, l.ticket.height / 2),
          Size(l.pitch, l.ticket.height + 14),
        ),
        OrderStatus.cooking => (
          Offset(t.p.dx, l.stove - l.panHeight * .3),
          Size(math.max(44, l.panWidth(burners)), l.panHeight + l.stub.height + 24),
        ),
        _ => (
          Offset(l.place(t.place, places) + 8, l.counter + 10),
          Size(math.max(44, l.plate(places) * 2 + 34), 60),
        ),
      };
      final d = at - middle;
      if (d.dx.abs() > reach.width / 2 || d.dy.abs() > reach.height / 2 || d.distance >= near) {
        continue;
      }
      best = t;
      near = d.distance;
    }
    return best;
  }

  /// Moves [t] with the finger, [by] from where it was at rest. Returns whether
  /// it has come out of its clip.
  bool pull(Ticket t, Offset by) {
    held = t;
    final home = _home(t);
    if (t.loose) {
      _want = home + by;
    } else {
      final give = t.hangs ? 40.0 : 9.0;
      // The spring of the clip takes some of the way until it opens.
      _want = home + Offset(by.dx * .3, by.dy < 0 ? by.dy * .2 : by.dy * .72);
      if (by.dy > give) t.loose = true;
    }
    if (_calm) t.p = _want;
    wake();
    return t.loose;
  }

  /// Lets go of whatever is held, with the speed of the finger. With [through]
  /// it stays where it is until its order has moved on, which happens next.
  void drop(Offset speed, {required bool through}) {
    final t = held;
    held = null;
    if (t == null) return;
    t
      ..loose = false
      ..v = Offset(speed.dx.clamp(-1400, 1400), speed.dy.clamp(-1400, 1400));
    if (!_calm || !through) wake();
  }

  /// Runs the rail on by one screen of tickets, or to its end if that is nearer.
  void turn({required bool right}) {
    final l = _layout!;
    final screen = math.max(1, (l.size.width - 28) ~/ l.pitch) * l.pitch;
    final to = (push + (right ? -screen : screen)).clamp(-l.overhang(_hanging.length), 0.0);
    _calm ? push = to : _runsTo = to;
    wake();
  }

  /// Slides the rail by [dx]. The ticket under the finger is brushed along and
  /// swings.
  void slide(double dx, Offset finger) {
    final l = _layout!;
    _runsTo = null;
    final over = l.overhang(_hanging.length);
    push += push > 0 || push < -over ? dx * .35 : dx;
    for (final t in _hanging) {
      if ((t.p.dx - finger.dx).abs() < l.ticket.width / 2 && finger.dy > l.rail + 12) {
        t.spin -= dx * .045;
      }
    }
    wake();
  }

  void fling(double speed) {
    pushing = false;
    _pushSpeed = speed.clamp(-2600, 2600);
    if (_calm) push = push.clamp(-_layout!.overhang(_hanging.length), 0);
    wake();
  }

  /// Strikes the bell on the counter.
  void ring() {
    rang = _calm ? 9 : 0;
    wake();
  }

  void _tick(Duration now) {
    final whole = math.min(.032, (now - _before).inMicroseconds / 1e6);
    _before = now;
    if (whole <= 0 || _layout == null) return;
    // Two short steps keep the stiff springs steady on a slow phone.
    var busy = false;
    for (var i = 0; i < 2; i++) {
      busy = _step(whole / 2);
    }
    notifyListeners();
    // The tickets swing on for a while after the rail has arrived.
    final glides = pushing || _runsTo != null || _pushSpeed.abs() > 8, arrived = _glides && !glides;
    _glides = glides;
    if (!busy) _ticker.stop();
    if (!busy || arrived) onRest();
  }

  bool _step(double dt) {
    final l = _layout!;
    final hanging = _hanging;
    var busy = held != null || rang < 1.6 || pushing;
    rang += dt;

    // The rail glides on and comes back from beyond its ends.
    if (pushing) {
      _pushSpeed += ((push - _pushBefore) / dt - _pushSpeed) * .25;
    } else if (_runsTo case final to?) {
      // Speeds up gently and slows down before it arrives.
      _pushSpeed += ((to - push) * 5.5 - _pushSpeed).clamp(-2200 * dt, 2200 * dt);
      push += _pushSpeed * dt;
      if ((to - push).abs() < .5) {
        push = to;
        _pushSpeed = 0;
        _runsTo = null;
      }
      busy = true;
    } else {
      final over = l.overhang(hanging.length);
      final beyond = push > 0 ? push : (push < -over ? push + over : 0.0);
      _pushSpeed += (beyond == 0 ? -2.6 * _pushSpeed : -190 * beyond - 24 * _pushSpeed) * dt;
      push += _pushSpeed * dt;
      if (beyond.abs() < .3 && _pushSpeed.abs() < 3) {
        _pushSpeed = 0;
        push -= beyond;
      } else {
        busy = true;
      }
    }
    final carried = push - _pushBefore;
    _pushBefore = push;

    final long = l.ticket.height * .62;
    for (final t in tickets) {
      if (t.goes) {
        t.leaving = math.min(1, t.leaving + dt / 1.15);
        t.plate = t.at == OrderStatus.collected ? t.plate : 0;
        busy = true;
        continue;
      }
      final before = t.v;
      if (t.hangs && t != held) t.p += Offset(carried, 0);
      final goal = t == held ? _want : _home(t);
      final (stiff, damp) = t == held ? (2500.0, 100.0) : (t.hangs ? (150.0, 15.0) : (120.0, 17.0));
      final (stiffX, dampX) = t.hangs && t != held ? (76.0, 16.0) : (stiff, damp);
      t
        ..v +=
            Offset(
              (goal.dx - t.p.dx) * stiffX - t.v.dx * dampX,
              (goal.dy - t.p.dy) * stiff - t.v.dy * damp,
            ) *
            dt
        ..p += t.v * dt;
      final off = (goal - t.p).distance;

      final swings = t.hangs || t == held || !t.landed;
      if (swings) {
        // The paper swings from the acceleration of its clip and of the rail.
        final own = (t.v.dx - before.dx) / dt * (t == held ? 1 : _eased);
        final pull =
            own.clamp(-6500.0, 6500.0) +
            (t.hangs ? (_pushSpeed - _lastPush) / dt : 0).clamp(-6500.0, 6500.0);
        t.spin +=
            (-_gravity / long * math.sin(t.angle) +
                pull / long * math.cos(t.angle) -
                2.7 * t.spin) *
            dt;
      } else {
        t.spin += (260 * (_lean(t) - t.angle) - 20 * t.spin) * dt;
      }
      t.spin = t.spin.clamp(-14, 14);
      t.angle = (t.angle + t.spin * dt).clamp(-1.25, 1.25);

      double towards(double x, double to, double rate) => x + (to - x) * math.min(1, rate * dt);
      final cooking = t.at == OrderStatus.cooking;
      t
        ..whole = towards(t.whole, t.hangs || t == held ? 1 : 0, t == held ? 12 : 6)
        ..pan = towards(t.pan, cooking ? 1 : 0, 9)
        ..heat = towards(t.heat, cooking ? (t.landed ? 1 : .6) : 0, 4)
        ..plate = towards(t.plate, t.at == OrderStatus.ready && t.landed ? 1 : 0, 9)
        ..knock = math.max(0, t.knock - dt * 1.8);
      if (!t.landed && off < 16) {
        t
          ..landed = true
          ..knock = 1;
        onLand(t);
      }
      busy =
          busy ||
          !t.landed ||
          off > .4 ||
          t.v.distance > 3 ||
          (swings
              ? t.angle.abs() > .004 || t.spin.abs() > .02
              : (t.angle - _lean(t)).abs() > .004) ||
          t.knock > 0 ||
          (t.whole - (t.hangs ? 1 : 0)).abs() > .01 ||
          (t.heat - (cooking ? 1 : 0)).abs() > .01;
    }
    _lastPush = _pushSpeed;
    tickets.removeWhere((t) => t.leaving >= 1);

    // The spot under the held ticket lights up, and the one before goes out.
    final aim = _aim;
    for (final spot in {..._lit.keys, ?aim}) {
      final v =
          (_lit[spot] ?? 0) + ((spot == aim ? 1 : 0) - (_lit[spot] ?? 0)) * math.min(1, 13 * dt);
      _lit[spot] = v;
    }
    _lit.removeWhere((spot, v) => spot != aim && v < .02);
    busy = _show(math.min(1, 9 * dt)) || _lit.isNotEmpty || busy;

    // Neighbours knock into each other.
    for (var i = 0; i + 1 < hanging.length; i++) {
      final a = hanging[i], b = hanging[i + 1];
      if (a == held || b == held) continue;
      final gap =
          b.p.dx -
          a.p.dx -
          l.ticket.width -
          (math.sin(b.angle) - math.sin(a.angle)) * l.ticket.height;
      if (gap >= 0) continue;
      // Paper is soft: it gives way and takes the speed out of the knock.
      final shove = (math.min(12.0, -gap) * 12 - (a.spin - b.spin) * 14) * dt;
      a.spin += shove;
      b.spin -= shove;
    }
    return busy;
  }

  double _lastPush = 0;

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }
}
