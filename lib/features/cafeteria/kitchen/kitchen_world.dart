import 'dart:math' as math;

import 'package:flutter/scheduler.dart';

import '../../../core/core.dart';
import '../orders.dart';
import 'kitchen_layout.dart';

/// One order as a thing in the kitchen: a ticket on a clip, then a stub on the
/// stove, then a stub beside a plate.
class Ticket {
  Ticket(this.order) : at = order.status;
  Order order;

  /// Where the picture has it. It follows the order.
  OrderStatus at;

  /// The point it hangs from, and how fast that moves.
  Offset p = Offset.zero;
  Offset v = Offset.zero;

  /// How far it swings, clockwise in radians.
  double angle = 0;
  double spin = 0;

  /// 1 is a whole ticket, 0 the stub that is left of it on the stove.
  double whole = 1;

  /// Pulled out of its clip.
  bool loose = false;

  /// Has come to rest in the pan or on the counter.
  bool landed = true;

  /// Which burner and which place on the counter it has.
  int burner = 0;
  int place = 0;

  /// How much of each is there, 0 to 1.
  double pan = 0;
  double heat = 0;
  double plate = 0;

  /// Runs down from 1 after it drops into the pan or onto the counter.
  double knock = 0;

  /// 0 to 1 while it is torn off and carried away, or swept off the rail.
  double leaving = 0;

  bool get hangs => at == OrderStatus.placed;
  bool get goes => at == OrderStatus.collected || at == OrderStatus.cancelled;
}

/// Moves the tickets. Each hangs from its clip as a pendulum, so whatever
/// moves the clip (a finger, a push along the rail, a neighbour) swings it.
class KitchenWorld extends ChangeNotifier {
  KitchenWorld(TickerProvider vsync, {required this.onLand}) {
    _ticker = vsync.createTicker(_tick);
  }

  /// A ticket dropped into its pan or arrived on the counter.
  final void Function(Ticket t) onLand;

  late final Ticker _ticker;
  Duration _before = Duration.zero;
  final List<Ticket> tickets = [];
  KitchenLayout? _layout;
  bool _calm = false;
  bool _begun = false;

  /// The ticket under a finger, and where the finger wants it.
  Ticket? held;
  Offset _want = Offset.zero;

  /// How far the rail is pushed along, and how fast.
  double push = 0;
  double _pushSpeed = 0;
  double _pushBefore = 0;
  bool pushing = false;

  /// Seconds since the bell was struck.
  double rang = 9;

  /// Gravity in this kitchen, in pixels. A ticket swings about once a second.
  static const _gravity = 3300.0;

  List<Ticket> get _hanging => [for (final t in tickets) if (t.hangs) t]..sort((a, b) => oldestFirst(a.order, b.order));
  int _most(int Function(Ticket) of, bool Function(Ticket) here) => tickets.where(here).fold(3, (n, t) => math.max(n, of(t) + 1));
  int get burners => _most((t) => t.burner, _usesBurner);
  int get places => _most((t) => t.place, _usesPlace);
  static bool _usesBurner(Ticket t) => t.at == OrderStatus.cooking || t.pan > .02;
  static bool _usesPlace(Ticket t) => t.at == OrderStatus.ready || t.plate > .02;

  int _free(int Function(Ticket) of, bool Function(Ticket) here) {
    final taken = {for (final t in tickets) if (here(t)) of(t)};
    var i = 0;
    while (taken.contains(i)) {
      i++;
    }
    return i;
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
        return Offset(l.place(t.place, places) + l.plate(places) * .95, l.counter + l.plateDrop(places) * .7);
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
  }

  /// Brings the picture in line with the orders. New tickets run in along the
  /// rail; the ones that moved on fly to their next place from wherever they
  /// are.
  void sync(List<Order> orders, {required bool calm}) {
    _calm = calm;
    final fresh = !_begun;
    _begun = true;
    final ids = {for (final o in orders) o.id};
    tickets.removeWhere((t) => !ids.contains(t.order.id) && t.order.live);
    for (final o in orders) {
      final t = tickets.where((t) => t.order.id == o.id).firstOrNull;
      if (t != null) {
        t.order = o;
        continue;
      }
      final n = Ticket(o);
      if (o.status == OrderStatus.cooking) n.burner = _free((t) => t.burner, _usesBurner);
      if (o.status == OrderStatus.ready) n.place = _free((t) => t.place, _usesPlace);
      tickets.add(n);
      if (_layout == null || fresh || calm) {
        if (_layout != null) _settle(n);
      } else {
        final home = _home(n);
        n
          ..p = Offset(math.max(home.dx, _layout!.size.width) + _layout!.ticket.width, home.dy)
          ..landed = n.hangs;
      }
    }
    for (final t in tickets) {
      if (t.at != t.order.status) _moveOn(t);
    }
    if (calm) tickets.removeWhere((t) => t.goes);
    wake();
  }

  void _moveOn(Ticket t) {
    if (held == t) held = null;
    t.at = t.order.status;
    t.loose = false;
    if (t.at == OrderStatus.cooking) t.burner = _free((o) => o.burner, (o) => o != t && _usesBurner(o));
    if (t.at == OrderStatus.ready) t.place = _free((o) => o.place, (o) => o != t && _usesPlace(o));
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
      notifyListeners();
    } else if (!_ticker.isActive) {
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

  Ticket? ticketAt(Offset at) {
    final l = _layout!;
    Ticket? best;
    var near = double.infinity;
    for (final t in tickets) {
      if (t.goes) continue;
      final (Offset middle, Size reach) = switch (t.at) {
        OrderStatus.placed => (t.p + Offset(0, l.ticket.height / 2), Size(l.pitch, l.ticket.height + 14)),
        OrderStatus.cooking => (Offset(t.p.dx, l.stove - l.panHeight * .3), Size(math.max(44, l.panWidth(burners)), l.panHeight + l.stub.height + 24)),
        _ => (Offset(l.place(t.place, places) + 8, l.counter + 10), Size(math.max(44, l.plate(places) * 2 + 34), 60)),
      };
      final d = at - middle;
      if (d.dx.abs() > reach.width / 2 || d.dy.abs() > reach.height / 2 || d.distance >= near) continue;
      best = t;
      near = d.distance;
    }
    return best;
  }

  /// Pulls a clip along by [by], from where the ticket hung at rest. Returns
  /// true when it lets go.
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

  /// Lets go of whatever is held, with the speed of the finger.
  void drop(Offset speed) {
    final t = held;
    held = null;
    if (t == null) return;
    t
      ..loose = false
      ..v = Offset(speed.dx.clamp(-1400, 1400), speed.dy.clamp(-1400, 1400));
    if (_calm) _settle(t);
    wake();
  }

  /// Slides the rail under the finger. What it passes is brushed along.
  void slide(double dx, Offset finger) {
    final l = _layout!;
    final over = l.overhang(_hanging.length);
    push += push > 0 || push < -over ? dx * .35 : dx;
    for (final t in _hanging) {
      if ((t.p.dx - finger.dx).abs() < l.ticket.width / 2 && finger.dy > l.rail + 12) t.spin -= dx * .045;
    }
    wake();
  }

  void fling(double speed) {
    pushing = false;
    _pushSpeed = speed.clamp(-2600, 2600);
    if (_calm) push = push.clamp(-_layout!.overhang(_hanging.length), 0);
    wake();
  }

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
    if (!busy) _ticker.stop();
  }

  bool _step(double dt) {
    final l = _layout!;
    final hanging = _hanging;
    var busy = held != null || rang < 1.6 || pushing;
    rang += dt;

    // The rail glides on and comes back from beyond its ends.
    if (pushing) {
      _pushSpeed += ((push - _pushBefore) / dt - _pushSpeed) * .25;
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
        t.leaving = math.min(1, t.leaving + dt / .95);
        t.plate = t.at == OrderStatus.collected ? t.plate : 0;
        busy = true;
        continue;
      }
      final before = t.v;
      if (t.hangs && t != held) t.p += Offset(carried, 0);
      final goal = t == held ? _want : _home(t);
      final (stiff, damp) = t == held ? (2500.0, 100.0) : (t.hangs ? (150.0, 15.0) : (120.0, 17.0));
      t
        ..v += ((goal - t.p) * stiff - t.v * damp) * dt
        ..p += t.v * dt;
      final off = (goal - t.p).distance;

      final swings = t.hangs || t == held || !t.landed;
      if (swings) {
        // The clip gives the paper what it gets: its own speed-up and the rail's.
        final pull = ((t.v.dx - before.dx) / dt).clamp(-6500.0, 6500.0) + (t.hangs ? (_pushSpeed - _lastPush) / dt : 0).clamp(-6500.0, 6500.0);
        t.spin += (-_gravity / long * math.sin(t.angle) + pull / long * math.cos(t.angle) - 2.3 * t.spin) * dt;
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
        ..heat = towards(t.heat, cooking && t.landed ? 1 : 0, 4)
        ..plate = towards(t.plate, t.at == OrderStatus.ready && t.landed ? 1 : 0, 9)
        ..knock = math.max(0, t.knock - dt * 1.8);
      if (!t.landed && off < 16) {
        t
          ..landed = true
          ..knock = 1;
        onLand(t);
      }
      busy = busy || !t.landed || off > .4 || t.v.distance > 3 || (swings ? t.angle.abs() > .004 || t.spin.abs() > .02 : (t.angle - _lean(t)).abs() > .004) || t.knock > 0 || (t.whole - (t.hangs ? 1 : 0)).abs() > .01 || (t.heat - (cooking ? 1 : 0)).abs() > .01;
    }
    _lastPush = _pushSpeed;
    tickets.removeWhere((t) => t.leaving >= 1);

    // Neighbours knock into each other.
    for (var i = 0; i + 1 < hanging.length; i++) {
      final a = hanging[i], b = hanging[i + 1];
      if (a == held || b == held) continue;
      final gap = b.p.dx - a.p.dx - l.ticket.width - (math.sin(b.angle) - math.sin(a.angle)) * l.ticket.height;
      if (gap >= 0) continue;
      final shove = math.min(12.0, -gap) * 26 * dt;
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
