import 'dart:math' as math;

import 'inbox.dart';
import 'link.dart';
import 'people.dart';
import 'store.dart';

class BusStop {
  const BusStop(this.name, this.minute);
  final String name;

  /// Minutes after departure.
  final int minute;
}

class BusRoute {
  const BusRoute({required this.id, required this.name, required this.bus, required this.driverId, required this.seats, required this.departs, required this.stops});
  final String id;
  final String name;
  final String bus;
  final String driverId;
  final int seats;

  /// Usual departures as minutes after midnight.
  final List<int> departs;
  final List<BusStop> stops;

  int get minutes => stops.last.minute;
}

enum TripStatus { parked, running, finished }

/// One run of a route. [leg] is the stop the bus last left; [legProgress] is
/// how far it is towards the next one.
class Trip {
  Trip({required this.routeId, this.status = TripStatus.parked, this.leg = 0, this.legProgress = 0, this.delay = 0, this.delayWhy = '', this.startedAt, Set<String>? onBoard, Map<String, bool>? checks})
      : onBoard = onBoard ?? {},
        checks = checks ?? {};
  final String routeId;
  TripStatus status;
  int leg;
  double legProgress;

  /// Minutes behind the timetable, and what the driver said about it.
  int delay;
  String delayWhy;
  DateTime? startedAt;
  final Set<String> onBoard;

  /// Pre-trip checklist.
  final Map<String, bool> checks;
}

class TransitStore extends CampusStore {
  @override
  String get key => 'transit';

  static const routes = [
    BusRoute(id: 'r-lake', name: 'Lake Road', bus: 'GU 07', driverId: Cast.driver, seats: 42, departs: [450, 510, 990, 1050, 1170], stops: [
      BusStop('Bus Bay', 0),
      BusStop('Banyan Gate', 3),
      BusStop('Lake Road circle', 9),
      BusStop('Civil Lines', 15),
      BusStop('Municipal market', 21),
      BusStop('Boat Club', 28),
    ]),
    BusRoute(id: 'r-town', name: 'Old Town', bus: 'GU 03', driverId: 'p-dilip', seats: 38, departs: [440, 520, 610, 710, 810, 910, 1000, 1100, 1180], stops: [
      BusStop('Bus Bay', 0),
      BusStop('Palash Gate', 4),
      BusStop('Clock market', 12),
      BusStop('Old Town square', 20),
      BusStop('Textile mill', 27),
    ]),
    BusRoute(id: 'r-station', name: 'Station', bus: 'GU 11', driverId: 'p-esther', seats: 46, departs: [420, 500, 615, 720, 825, 900, 980, 1060, 1200], stops: [
      BusStop('Bus Bay', 0),
      BusStop('Banyan Gate', 3),
      BusStop('Hospital cross', 10),
      BusStop('Vanagiri Station', 18),
    ]),
  ];

  static const checklist = ['Tyres', 'Brakes', 'Lights and horn', 'First-aid box', 'Fire extinguisher', 'Doors'];

  final Map<String, Trip> _trips = {};

  /// Litres in the tank, per route bus.
  final Map<String, double> fuel = {};

  BusRoute route(String id) => routes.firstWhere((r) => r.id == id);
  Trip trip(String routeId) => _trips[routeId]!;
  BusRoute? routeOf(String personId) {
    final id = campus.people.byId(personId).busRouteId;
    return id == null ? null : route(id);
  }

  List<Person> riders(String routeId) =>
      [for (final p in campus.people.students) if (p.busRouteId == routeId) p];

  /// Position along the whole route from 0 to 1.
  double progress(String routeId) {
    final r = route(routeId);
    final t = trip(routeId);
    if (t.status == TripStatus.parked) return 0;
    if (t.status == TripStatus.finished || t.leg >= r.stops.length - 1) return 1;
    final a = r.stops[t.leg].minute;
    final b = r.stops[t.leg + 1].minute;
    return (a + (b - a) * t.legProgress) / r.minutes;
  }

  BusStop? nextStop(String routeId) {
    final r = route(routeId);
    final t = trip(routeId);
    return t.leg + 1 < r.stops.length ? r.stops[t.leg + 1] : null;
  }

  int minutesToStop(String routeId, int stop) {
    final r = route(routeId);
    final t = trip(routeId);
    if (t.status != TripStatus.running) return r.stops[stop].minute;
    final here = progress(routeId) * r.minutes;
    return (r.stops[stop].minute - here).ceil().clamp(0, 999) + t.delay;
  }

  /// Next departure from the Bus Bay.
  DateTime nextDeparture(String routeId) {
    for (final m in route(routeId).departs) {
      final at = dayPlus(now, 0, m);
      if (at.isAfter(now)) return at;
    }
    return dayPlus(now, 1, route(routeId).departs.first);
  }

  /// Whether a bus should have left the bay just now.
  bool leaves(String routeId) => route(routeId).departs.any((m) {
        final gone = now.difference(dayPlus(now, 0, m));
        return !gone.isNegative && gone.inMinutes < 2;
      });

  @override
  void turned(Duration by) {
    for (final t in _trips.values) {
      if (t.status == TripStatus.running) t.startedAt = t.startedAt?.add(by);
    }
    notifyListeners();
  }

  void check(String routeId, String item, {required bool ok}) {
    trip(routeId).checks[item] = ok;
    commit();
  }

  bool checksDone(String routeId) => checklist.every((c) => trip(routeId).checks[c] ?? false);

  void start(String routeId) {
    final t = trip(routeId)
      ..status = TripStatus.running
      ..leg = 0
      ..legProgress = 0
      ..delay = 0
      ..delayWhy = ''
      ..startedAt = now;
    _tellRiders(routeId, '${route(routeId).name} bus has left', 'Next stop: ${nextStop(t.routeId)!.name}.');
    commit();
  }

  /// Moves the bus along the current leg. The live campus calls this.
  void roll(String routeId, double by) {
    final t = trip(routeId);
    if (t.status != TripStatus.running) return;
    t.legProgress = (t.legProgress + by).clamp(0.0, 1.0);
    notifyListeners();
  }

  void arrive(String routeId) {
    final t = trip(routeId);
    if (t.status != TripStatus.running) return;
    t
      ..leg += 1
      ..legProgress = 0;
    if (t.leg >= route(routeId).stops.length - 1) {
      t
        ..status = TripStatus.finished
        ..onBoard.clear();
    }
    commit();
  }

  void board(String routeId, String personId, {required bool on}) {
    final t = trip(routeId);
    on ? t.onBoard.add(personId) : t.onBoard.remove(personId);
    if (on) {
      final p = campus.people.byId(personId);
      if (p.guardianId != null) {
        campus.inbox.send(
            to: p.guardianId!,
            glyph: InboxGlyph.bus,
            title: '${p.first} is on the bus',
            body: '${route(routeId).name}, ${route(routeId).bus}.',
            link: AppLink(LinkKind.trip, routeId));
      }
    }
    commit();
  }

  void reportDelay(String routeId, int minutes, String why) {
    trip(routeId)
      ..delay = minutes
      ..delayWhy = why;
    _tellRiders(routeId, '${route(routeId).name} bus is $minutes min late', why);
    commit();
  }

  /// The bus has caught up.
  void clearDelay(String routeId) {
    final t = trip(routeId);
    if (t.delay == 0) return;
    t
      ..delay = 0
      ..delayWhy = '';
    _tellRiders(routeId, '${route(routeId).name} bus is on time again', 'The times at the stops hold.');
    commit();
  }

  void park(String routeId) {
    _trips[routeId] = Trip(routeId: routeId);
    commit();
  }

  void refuel(String routeId, double litres) {
    fuel[routeId] = ((fuel[routeId] ?? 0) + litres).clamp(0, 160);
    commit();
  }

  void _tellRiders(String routeId, String title, String body) {
    final told = <String>{};
    for (final p in riders(routeId)) {
      if (p.id == Cast.student) told.addAll([p.id, p.guardianId!]);
    }
    for (final id in told) {
      campus.inbox.send(to: id, glyph: InboxGlyph.bus, title: title, body: body, link: AppLink(LinkKind.trip, routeId));
    }
  }

  @override
  void seed() {
    _trips
      ..clear()
      ..addAll({
        'r-lake': Trip(routeId: 'r-lake'),
        'r-town': _asPlanned('r-town', aboard: 9),
        'r-station': _asPlanned('r-station', aboard: 6, delay: 4, why: 'Cattle on the bypass'),
      });
    fuel
      ..clear()
      ..addAll({'r-lake': 96, 'r-town': 61, 'r-station': 118});
    notifyListeners();
  }

  /// Where the timetable has a bus at this hour: on the road while its last run
  /// is not over, else in the bay.
  Trip _asPlanned(String routeId, {required int aboard, int delay = 0, String why = ''}) {
    final r = route(routeId);
    final left = [for (final m in r.departs) if (dayPlus(now, 0, m) case final at when !at.isAfter(now)) at].lastOrNull;
    final driven = left == null ? r.minutes : math.max(0, now.difference(left).inMinutes - delay);
    if (driven >= r.minutes) return Trip(routeId: routeId);
    final leg = r.stops.lastIndexWhere((s) => s.minute <= driven);
    final from = r.stops[leg].minute, to = r.stops[leg + 1].minute;
    return Trip(routeId: routeId, status: TripStatus.running, leg: leg, legProgress: (driven - from) / (to - from), delay: delay, delayWhy: why, startedAt: left, onBoard: {for (final p in riders(routeId).take(aboard)) p.id});
  }

  @override
  Json toJson() => {
        'fuel': fuel,
        'trips': [
          for (final t in _trips.values)
            {'r': t.routeId, 's': t.status.name, 'l': t.leg, 'p': t.legProgress, 'd': t.delay, 'dw': t.delayWhy, 'at': toMs(t.startedAt), 'on': t.onBoard.toList(), 'c': t.checks},
        ],
      };

  @override
  void fromJson(Json json) {
    fuel
      ..clear()
      ..addAll({for (final e in (json['fuel'] as Map).entries) e.key as String: (e.value as num).toDouble()});
    _trips
      ..clear()
      ..addAll({
        for (final t in listOf(
            json['trips'],
            (j) => Trip(
                routeId: j['r'] as String,
                status: enumOf(TripStatus.values, j['s'], TripStatus.parked),
                leg: j['l'] as int,
                legProgress: (j['p'] as num).toDouble(),
                delay: j['d'] as int,
                delayWhy: j['dw'] as String? ?? '',
                startedAt: fromMs(j['at']),
                onBoard: (j['on'] as List).cast<String>().toSet(),
                checks: (j['c'] as Map).cast<String, bool>())))
          t.routeId: t,
      });
    notifyListeners();
  }
}
