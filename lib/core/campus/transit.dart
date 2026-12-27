import 'dart:math' as math;

import '../fmt.dart';
import 'inbox.dart';
import 'jobs.dart';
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
  const BusRoute({
    required this.id,
    required this.name,
    required this.bus,
    required this.driverId,
    required this.seats,
    required this.departs,
    required this.stops,
  });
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
  Trip({
    required this.routeId,
    this.status = TripStatus.parked,
    this.leg = 0,
    this.legProgress = 0,
    this.delay = 0,
    this.lost = 0,
    this.delayWhy = '',
    List<DateTime>? passed,
    Set<String>? onBoard,
    Map<String, bool>? checks,
    Map<String, String>? repairs,
  }) : passed = passed ?? [],
       onBoard = onBoard ?? {},
       checks = checks ?? {},
       repairs = repairs ?? {};
  final String routeId;
  TripStatus status;
  int leg;
  double legProgress;

  /// Minutes behind the timetable, and what the driver said about it.
  int delay;
  String delayWhy;

  /// How much of the [delay] is over by now. The rest still lies ahead.
  int lost;

  /// When it left the bay, and when it came to each stop after that.
  final List<DateTime> passed;
  final Set<String> onBoard;

  /// Pre-trip checklist.
  final Map<String, bool> checks;

  /// The job card for everything on it that was not fine.
  final Map<String, String> repairs;
}

class TransitStore extends CampusStore {
  @override
  String get key => 'transit';

  static const routes = [
    BusRoute(
      id: 'r-lake',
      name: 'Lake Road',
      bus: 'GU 07',
      driverId: Cast.driver,
      seats: 42,
      departs: [450, 510, 990, 1050, 1170],
      stops: [
        BusStop('Bus Bay', 0),
        BusStop('Banyan Gate', 3),
        BusStop('Lake Road circle', 9),
        BusStop('Civil Lines', 15),
        BusStop('Municipal market', 21),
        BusStop('Boat Club', 28),
      ],
    ),
    BusRoute(
      id: 'r-town',
      name: 'Old Town',
      bus: 'GU 03',
      driverId: 'p-dilip',
      seats: 38,
      departs: [440, 520, 610, 710, 810, 910, 1000, 1100, 1180],
      stops: [
        BusStop('Bus Bay', 0),
        BusStop('Palash Gate', 4),
        BusStop('Clock market', 12),
        BusStop('Old Town square', 20),
        BusStop('Textile mill', 27),
      ],
    ),
    BusRoute(
      id: 'r-station',
      name: 'Station',
      bus: 'GU 11',
      driverId: 'p-esther',
      seats: 46,
      departs: [420, 500, 615, 720, 825, 900, 980, 1060, 1200],
      stops: [
        BusStop('Bus Bay', 0),
        BusStop('Banyan Gate', 3),
        BusStop('Hospital cross', 10),
        BusStop('Vanagiri Station', 18),
      ],
    ),
  ];

  static const checklist = [
    'Tyres',
    'Brakes',
    'Lights and horn',
    'First-aid box',
    'Fire extinguisher',
    'Doors',
  ];

  final Map<String, Trip> _trips = {};

  /// Litres in the tank, per route bus.
  final Map<String, double> fuel = {};

  BusRoute route(String id) => routes.firstWhere((r) => r.id == id);
  Trip trip(String routeId) => _trips[routeId]!;
  BusRoute? routeOf(String personId) {
    final id = campus.people.byId(personId).busRouteId;
    return id == null ? null : route(id);
  }

  List<Person> riders(String routeId) => [
    for (final p in campus.people.students)
      if (p.busRouteId == routeId) p,
  ];

  /// Position along the whole route from 0 to 1.
  double progress(String routeId) => _driven(routeId) / route(routeId).minutes;

  /// The same in minutes of driving.
  double _driven(String routeId) {
    final r = route(routeId);
    final t = trip(routeId);
    if (t.status == TripStatus.parked) return 0;
    if (t.status == TripStatus.finished || t.leg >= r.stops.length - 1) return r.minutes.toDouble();
    final a = r.stops[t.leg].minute;
    final b = r.stops[t.leg + 1].minute;
    return a + (b - a) * t.legProgress;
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
    return math.max(0, (r.stops[stop].minute - _driven(routeId)).ceil()) +
        math.max(0, t.delay - t.lost);
  }

  /// When the bus was at a stop, or when it gets there.
  DateTime timeAt(String routeId, int stop) {
    final passed = trip(routeId).passed;
    if (stop < passed.length) return passed[stop];
    final from = trip(routeId).status == TripStatus.running ? now : nextDeparture(routeId);
    return from.add(Duration(minutes: minutesToStop(routeId, stop)));
  }

  /// Next departure from the Bus Bay. Whoever says there that they are late
  /// leaves that much later.
  DateTime nextDeparture(String routeId) {
    final late = _lateInTheBay(routeId);
    for (final m in route(routeId).departs) {
      final at = dayPlus(now, 0, m + late);
      if (at.isAfter(now)) return at;
    }
    return dayPlus(now, 1, route(routeId).departs.first + late);
  }

  int _lateInTheBay(String routeId) =>
      trip(routeId).status == TripStatus.parked ? trip(routeId).delay : 0;

  /// Whether a bus should have left the bay just now.
  bool leaves(String routeId) => route(routeId).departs.any((m) {
    final gone = now.difference(dayPlus(now, 0, m + _lateInTheBay(routeId)));
    return !gone.isNegative && gone.inMinutes < 2;
  });

  @override
  void turned(Duration by) {
    for (final t in _trips.values) {
      for (final (i, at) in t.passed.indexed) {
        t.passed[i] = at.add(by);
      }
    }
    notifyListeners();
  }

  void check(String routeId, String item, {required bool ok}) {
    final checks = trip(routeId).checks;
    if (checks[item] == ok) return;
    checks[item] = ok;
    commit();
  }

  bool checksDone(String routeId) => checklist.every((c) => trip(routeId).checks[c] ?? false);

  /// What was found broken on the walk round. The bus waits for all of it.
  List<String> faults(String routeId) => [
    for (final c in checklist)
      if (trip(routeId).checks[c] == false) c,
  ];

  /// Something on the bus is not fine: a card for the workshop, and the riders
  /// hear that it waits. [title] is what the card says: `Nail in a tyre`.
  Job fault(String routeId, String item, String title, {required String by}) {
    final r = route(routeId);
    final job = campus.jobs.raise(
      kind: JobKind.bus,
      title: title,
      detail: 'Found on the walk round. The bus waits for it.',
      place: '${r.bus}, Bus Bay',
      placeId: 'bus',
      by: by,
      urgent: true,
    );
    trip(routeId)
      ..checks[item] = false
      ..repairs[item] = job.id;
    _tellRiders(
      routeId,
      '${r.name} bus waits for a repair',
      '$title. It leaves when that is fixed.',
    );
    commit();
    return job;
  }

  /// Whoever drives the bus has tried what was repaired, and it works.
  void mended(String jobId) {
    for (final t in _trips.values) {
      final item = t.repairs.entries.where((e) => e.value == jobId).firstOrNull?.key;
      if (item == null || t.checks[item] != false) continue;
      check(t.routeId, item, ok: true);
      if (faults(t.routeId).isEmpty) {
        _tellRiders(
          t.routeId,
          '${route(t.routeId).name} bus is repaired',
          'It leaves ${Fmt.at(nextDeparture(t.routeId), now)}.',
        );
      }
    }
  }

  /// Not with something broken on it. What it waited for in the bay is over
  /// when it leaves.
  void start(String routeId) {
    final t = trip(routeId);
    if (t.status != TripStatus.parked || faults(routeId).isNotEmpty) return;
    t
      ..status = TripStatus.running
      ..leg = 0
      ..legProgress = 0
      ..lost = t.delay
      ..passed.add(now);
    // Whoever sits in it knows that it has left, their family does not.
    final r = route(routeId),
        p = campus.people.byId(Cast.student),
        next = 'Next stop: ${nextStop(routeId)!.name}.';
    if (t.onBoard.contains(p.id)) {
      _tell(p.guardianId!, routeId, '${p.first}’s bus has left', '${r.name}, ${r.bus}. $next');
    } else if (p.busRouteId == routeId) {
      _tell(p.id, routeId, '${r.name} bus has left', next);
    }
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
    final t = trip(routeId), r = route(routeId);
    if (t.status != TripStatus.running) return;
    fuel[routeId] = math.max(
      0,
      (fuel[routeId] ?? 0) - (r.stops[t.leg + 1].minute - r.stops[t.leg].minute) * .15,
    );
    t
      ..leg += 1
      ..legProgress = 0
      ..lost = t.delay
      ..passed.add(now);
    if (t.leg >= r.stops.length - 1) {
      t.status = TripStatus.finished;
      for (final id in [...t.onBoard]) {
        board(routeId, id, on: false);
      }
    }
    commit();
  }

  /// Somebody gets on or off. Their family hears where.
  void board(String routeId, String personId, {required bool on}) {
    final t = trip(routeId), r = route(routeId);
    if (t.onBoard.contains(personId) == on || on && t.status == TripStatus.finished) return;
    // Nobody sits in two buses.
    if (on) _otherBus(routeId, personId)?.onBoard.remove(personId);
    on ? t.onBoard.add(personId) : t.onBoard.remove(personId);
    final p = campus.people.byId(personId);
    if (p.guardianId case final family?) {
      final stop = r.stops[t.leg].name;
      final where = switch (t.status) {
        TripStatus.parked => 'It has not left ${r.stops.first.name} yet.',
        TripStatus.finished => 'At $stop, the last stop.',
        TripStatus.running => '${t.legProgress < .02 ? 'At' : 'After'} $stop.',
      };
      _tell(
        family,
        routeId,
        '${p.first} ${on ? 'is on' : 'got off'} the bus',
        on ? '${r.name}, ${r.bus}.' : where,
      );
    }
    commit();
  }

  Trip? _otherBus(String routeId, String personId) =>
      _trips.values.where((t) => t.routeId != routeId && t.onBoard.contains(personId)).firstOrNull;

  /// The run somebody is on right now.
  Trip? rideOf(String personId) =>
      _trips.values.where((t) => t.onBoard.contains(personId)).firstOrNull;

  void reportDelay(String routeId, int minutes, String why) {
    final t = trip(routeId);
    if (t.status == TripStatus.finished || t.delay == minutes && t.delayWhy == why) return;
    t
      ..delay = minutes
      ..delayWhy = why;
    _tellRiders(
      routeId,
      '${route(routeId).name} bus is $minutes min late',
      t.status == TripStatus.parked
          ? '$why. It leaves ${Fmt.at(nextDeparture(routeId), now)}.'
          : '$why.',
    );
    commit();
  }

  /// The bus has caught up.
  void clearDelay(String routeId) {
    final t = trip(routeId);
    if (t.delay == 0) return;
    t
      ..delay = 0
      ..lost = 0
      ..delayWhy = '';
    _tellRiders(
      routeId,
      '${route(routeId).name} bus is on time again',
      'The times at the stops hold.',
    );
    commit();
  }

  /// Back in the bay after a run. The next one starts with a new walk round.
  void park(String routeId) {
    if (trip(routeId).status != TripStatus.finished) return;
    _trips[routeId] = Trip(routeId: routeId);
    commit();
  }

  void refuel(String routeId, double litres) {
    fuel[routeId] = ((fuel[routeId] ?? 0) + litres).clamp(0, 160);
    commit();
  }

  /// Whoever usually rides hears it, and the families of those on board. Of
  /// all riders only one has a phone here.
  void _tellRiders(String routeId, String title, String body) {
    final p = campus.people.byId(Cast.student);
    final on = trip(routeId).onBoard.contains(p.id);
    for (final id in [if (on || p.busRouteId == routeId) p.id, if (on) p.guardianId!]) {
      _tell(id, routeId, title, body);
    }
  }

  void _tell(String to, String routeId, String title, String body) => campus.inbox.send(
    to: to,
    glyph: InboxGlyph.bus,
    title: title,
    body: body,
    link: AppLink(LinkKind.trip, routeId),
  );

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
    final left = [
      for (final m in r.departs)
        if (dayPlus(now, 0, m) case final at when !at.isAfter(now)) at,
    ].lastOrNull;
    final driven = left == null ? r.minutes : math.max(0, now.difference(left).inMinutes - delay);
    if (driven >= r.minutes) return Trip(routeId: routeId);
    final leg = r.stops.lastIndexWhere((s) => s.minute <= driven);
    final from = r.stops[leg].minute, to = r.stops[leg + 1].minute;
    return Trip(
      routeId: routeId,
      status: TripStatus.running,
      leg: leg,
      legProgress: (driven - from) / (to - from),
      delay: delay,
      lost: delay,
      delayWhy: why,
      passed: [
        for (var i = 0; i <= leg; i++)
          left!.add(Duration(minutes: r.stops[i].minute + (i == 0 ? 0 : delay))),
      ],
      onBoard: {for (final p in riders(routeId).take(aboard)) p.id},
    );
  }

  @override
  Json toJson() => {
    'fuel': fuel,
    'trips': [
      for (final t in _trips.values)
        {
          'r': t.routeId,
          's': t.status.name,
          'l': t.leg,
          'p': t.legProgress,
          'd': t.delay,
          'lo': t.lost,
          'dw': t.delayWhy,
          'at': [for (final d in t.passed) toMs(d)],
          'on': t.onBoard.toList(),
          'c': t.checks,
          'rp': t.repairs,
        },
    ],
  };

  @override
  void fromJson(Json json) {
    fuel
      ..clear()
      ..addAll({
        for (final e in (json['fuel'] as Map).entries) e.key as String: (e.value as num).toDouble(),
      });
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
            lost: j['lo'] as int,
            delayWhy: j['dw'] as String,
            passed: [for (final ms in j['at'] as List) fromMs(ms)!],
            onBoard: (j['on'] as List).cast<String>().toSet(),
            checks: (j['c'] as Map).cast<String, bool>(),
            repairs: (j['rp'] as Map).cast<String, String>(),
          ),
        ))
          t.routeId: t,
      });
    notifyListeners();
  }
}
