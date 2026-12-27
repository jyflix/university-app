import 'dart:math' as math;

import 'package:flutter/scheduler.dart';

import '../../../core/core.dart';

/// A stop sign somewhere along the road.
class Milestone {
  Milestone(this.stop, this.at, {this.takes = 1.7});
  final BusStop stop;

  /// The distance at which the door of the bus is beside it.
  final double at;

  /// Seconds until everybody here has got on or off, and how far they are,
  /// 0 to 1.
  final double takes;
  double through = 0;
}

enum _Gear { still, driving, pullingIn, doorsOpen }

/// The bus as a heavy thing on springs. It is told what the trip does, and
/// works out how to get there: pull away, cruise, brake to the spot, open the
/// door. Distances are in units of the bus, which is 100 tall.
class RoadMotion extends ChangeNotifier {
  RoadMotion(TickerProvider vsync) {
    _ticker = vsync.createTicker(_tick);
  }
  late final Ticker _ticker;
  Duration _last = Duration.zero;

  /// Distance driven, and the speed now.
  double s = 0;
  double v = 0;
  double door = 0;

  /// The body on its springs.
  double sink = 0;
  double pitch = 0;
  double _sinkV = 0, _pitchV = 0;

  /// The starter shakes everything, 1 to 0.
  double shudder = 0;
  final stops = <Milestone>[];
  _Gear _gear = _Gear.still;
  bool _opens = false;
  bool _stays = false;
  double _held = 0;

  /// Where the Bus Bay is, or was, if the trip has been there.
  double? bay;
  VoidCallback? _onHome;

  /// Drives slowly while it rains.
  bool slow = false;

  /// Speed on the open road, how it pulls away and how it brakes.
  static const cruise = 165.0, _pull = 62.0, _brake = 78.0;
  double get _top => slow ? cruise * .62 : cruise;

  /// How far ahead a sign is put up, so that it is still off the screen.
  static const ahead = 330.0;

  /// Between two signs, so that there is never more than one in the picture.
  static const _apart = 390.0;

  bool get moving => v > 1;
  bool get braking => _gear == _Gear.pullingIn && v > 1;

  /// The sign the bus stands at or is heading for.
  Milestone? get sign => stops.lastOrNull;

  /// Puts the bus where the trip says it is, without driving there.
  void place(BusRoute route, Trip trip, {required bool still}) {
    stops.clear();
    v = 0;
    final at = _halt(route, trip);
    _gear = _Gear.still;
    _opens = _stays = false;
    door = trip.status == TripStatus.running ? 0 : 1;
    bay = at == route.stops.first ? s : null;
    if (at != null) {
      stops.add(Milestone(at, s)..through = 1);
    } else if (!still) {
      v = _top;
      _gear = _Gear.driving;
      _wake();
    }
    notifyListeners();
  }

  /// Where the bus should be standing, or null while it is on its way.
  static BusStop? _halt(BusRoute route, Trip trip) => switch (trip.status) {
    TripStatus.parked => route.stops.first,
    TripStatus.finished => route.stops.last,
    TripStatus.running when trip.legProgress >= 1 && trip.leg + 1 < route.stops.length =>
      route.stops[trip.leg + 1],
    TripStatus.running => null,
  };

  /// The engine has just started.
  void start() {
    shudder = 1;
    _opens = true;
    _stays = false;
    _gear = _Gear.doorsOpen;
    _held = 1.1;
    _wake();
  }

  /// Heads for [stop] and brakes beside it. With [open] the door opens there
  /// for as long as it [takes] and, unless it [stays], the bus goes on by
  /// itself.
  void pullIn(
    BusStop stop, {
    bool open = false,
    bool stays = false,
    double takes = 1.7,
    double after = ahead + 40,
  }) {
    _opens = open || _opens;
    _stays = stays;
    if (sign?.stop == stop && (_gear == _Gear.pullingIn || _gear == _Gear.still)) {
      if (_gear == _Gear.still && _opens) _open();
    } else {
      // Whoever calls the stops faster than the bus drives has passed those
      // that were not in sight yet.
      stops.removeWhere((m) => m.at > s + ahead);
      stops.add(Milestone(stop, math.max(s + after, (sign?.at ?? s) + _apart), takes: takes));
      _gear = _Gear.pullingIn;
    }
    _wake();
  }

  /// The run is over: back to [stop], where the next one begins, [after] that
  /// distance. Says so when it stands there.
  void goHome(BusStop stop, {required double after, VoidCallback? onHome}) {
    pullIn(stop, open: true, stays: true, after: after);
    // Further than asked when the bus is not even at the last stop yet.
    bay = sign!.at;
    _onHome = onHome;
  }

  void _open() {
    _held = 0;
    _gear = _Gear.doorsOpen;
  }

  void _wake() {
    if (_ticker.isActive) return;
    _last = Duration.zero;
    _ticker.start();
  }

  /// Up to the speed it likes today, or down to it.
  double _faster(double dt) =>
      v > _top ? math.max(_top, v - _pull * dt) : math.min(_top, v + _pull * dt);

  void _tick(Duration at) {
    final dt = math.min(.034, (at - _last).inMicroseconds / 1e6);
    _last = at;
    if (dt <= 0) return;
    step(dt);
  }

  /// One step of the simulation, in seconds.
  void step(double dt) {
    final before = v;
    switch (_gear) {
      case _Gear.driving || _Gear.pullingIn when door > 0:
        // Nobody drives off with an open door.
        door = math.max(0, door - dt * 2.6);
      case _Gear.driving:
        v = _faster(dt);
      case _Gear.pullingIn:
        final left = sign!.at - s;
        final top = math.sqrt(2 * _brake * math.max(0, left - .2));
        v = math.min(_faster(dt), top);
        if (left < .7) {
          s = sign!.at;
          v = 0;
          _gear = _Gear.still;
          if (_opens) _open();
          if (s == bay) {
            _onHome?.call();
            _onHome = null;
          }
        }
      case _Gear.doorsOpen:
        _held += dt;
        final shut = !_stays && _held > 2;
        door = shut ? math.max(0, door - dt * 2.6) : math.min(1, door + dt * 2.6);
        if (sign case final sign?) {
          sign.through = math.max(sign.through, math.min(1, _held / sign.takes));
        }
        if (_stays && door == 1 && (sign?.through ?? 1) == 1) _gear = _Gear.still;
        if (shut && door == 0) {
          _opens = false;
          _gear = _Gear.driving;
        }
      case _Gear.still:
        break;
    }
    s += v * dt;
    stops.removeWhere((m) => m != sign && m.at < s - 420);

    // The road pushes from below, braking and pulling away tip the nose.
    final accel = (v - before) / dt;
    final bump =
        v /
        cruise *
        (math.sin(s * .11) * 16 +
            math.sin(s * .031 + 1) * 13 +
            (math.sin(s * .007) > .97 ? 40 : 0));
    _sinkV += (-150 * sink - 7.5 * _sinkV + bump) * dt;
    sink += _sinkV * dt;
    _pitchV += (-95 * pitch - 8 * _pitchV - accel * .028) * dt;
    pitch += _pitchV * dt;
    shudder = math.max(0, shudder - dt * .9);
    final asleep =
        _gear == _Gear.still &&
        v == 0 &&
        _sinkV.abs() < .02 &&
        pitch.abs() < .0004 &&
        _pitchV.abs() < .002 &&
        shudder == 0;
    if (asleep) {
      sink = pitch = _sinkV = _pitchV = 0;
      _ticker.stop();
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }
}
