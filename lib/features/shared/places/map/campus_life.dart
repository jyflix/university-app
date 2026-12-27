import 'package:flutter/foundation.dart';

import '../../../../core/core.dart';

/// Everything the drawing of the campus shows, read from the stores at one
/// moment.
@immutable
class CampusLife {
  const CampusLife({
    required this.hour,
    required this.rooms,
    required this.seats,
    required this.classrooms,
    required this.orders,
    required this.queue,
    required this.hosting,
    required this.onNow,
    required this.running,
    required this.parked,
    required this.coming,
    required this.bustle,
  });

  /// Reads the campus as it is now. With [listen], the caller rebuilds when any
  /// of it changes.
  factory CampusLife.of(BuildContext context, {bool listen = true}) {
    S store<S>() => listen ? context.watch<S>() : context.read<S>();
    final now = store<CampusClock>().now;
    final hour = now.hour + now.minute / 60;
    final hostel = store<HostelStore>();
    final library = store<LibraryStore>();
    final canteen = store<CanteenStore>();
    final health = store<HealthStore>();
    final board = store<BoardStore>();
    final transit = store<TransitStore>();
    final gate = store<GateStore>();
    final table = store<TimetableStore>();
    final classes = [
      for (final s in const ['CS-2A', 'CS-2B', 'CS-4A']) ...table.sectionDay(s, now),
    ];
    final today = [
      for (final e in board.events)
        if (sameDay(e.start, now)) e,
    ];
    var bustle = hour > 7 && hour < 21.5 ? .45 : (hour > 5.5 && hour < 23 ? .15 : 0.0);
    for (final c in classes) {
      final to = c.start.difference(now).inMinutes;
      if (!c.cancelled && to > -5 && to < 15) bustle = 1;
    }
    return CampusLife(
      hour: hour,
      rooms: {
        for (final p in hostel.residents)
          if (hostel.presenceOf(p.id) == Presence.room) p.room!,
      },
      seats: library.seats.keys.toSet(),
      classrooms: {
        for (final c in classes)
          if (c.phase(now) == SessionPhase.live) c.room,
      },
      orders: canteen.rail.length,
      queue: health.queue.length + (health.inRoom == null ? 0 : 1),
      hosting: {for (final e in today) ?placeOf(e.place)},
      onNow: {
        for (final e in today)
          if (!e.start.isAfter(now) &&
              e.start.add(Duration(minutes: (e.hours * 60).round())).isAfter(now))
            ?placeOf(e.place),
      },
      running: [
        for (final (i, r) in TransitStore.routes.indexed)
          if (transit.trip(r.id).status == TripStatus.running) i,
      ],
      parked: [
        for (final (i, r) in TransitStore.routes.indexed)
          if (transit.trip(r.id).status != TripStatus.running) i,
      ],
      coming: gate.book.isNotEmpty && now.difference(gate.book.first.at).inSeconds < 20,
      bustle: bustle,
    );
  }

  /// The time of day in hours: 13.5 is half past one.
  final double hour;

  /// Whether sun and moon are painted. They are left out in the evening, when
  /// the rising moon would pass right behind the headline.
  bool get sunOrMoon => hour < 19 || hour > 22.8;

  /// Hostel rooms with somebody in them.
  final Set<String> rooms;

  /// Library seats taken.
  final Set<int> seats;

  /// Rooms with a class going on.
  final Set<String> classrooms;

  /// Tokens on the canteen rail.
  final int orders;

  /// People at Neem House, the clinic: those who wait and the one being seen.
  final int queue;

  /// Places with an event today.
  final Set<String> hosting;

  /// Places with an event going on.
  final Set<String> onNow;

  /// The routes whose bus is on the road, and those whose bus stands in the
  /// bay, by their position in [TransitStore.routes].
  final List<int> running;
  final List<int> parked;

  /// Whether somebody came through the gate in the last 20 seconds.
  final bool coming;

  /// How many people are about, 0 to 1. Fullest just before a class.
  final double bustle;

  /// What a place's still picture depends on. It is drawn again when this
  /// changes.
  Object lookOf(String id) => switch (id) {
    'kaveri' => Object.hashAllUnordered(rooms),
    'library' => Object.hashAllUnordered(seats),
    'banyan' => Object.hashAllUnordered(classrooms),
    'bus' => Object.hashAll(parked),
    'ground' || 'hall' => onNow.contains(id),
    _ => 0,
  };

  @override
  bool operator ==(Object other) =>
      other is CampusLife &&
      other.hour == hour &&
      setEquals(other.rooms, rooms) &&
      setEquals(other.seats, seats) &&
      setEquals(other.classrooms, classrooms) &&
      other.orders == orders &&
      other.queue == queue &&
      setEquals(other.hosting, hosting) &&
      setEquals(other.onNow, onNow) &&
      listEquals(other.running, running) &&
      other.coming == coming;

  @override
  int get hashCode =>
      Object.hash(hour, rooms.length, seats.length, orders, queue, running.length, coming);
}

/// The colour of each bus, in the order of [TransitStore.routes].
const busColors = [Color(0xFFF2B21E), Color(0xFF2F6FE0), Color(0xFFDB3515)];

/// The place on the map that a written location belongs to: `Banyan 204` is in
/// Banyan Block, `Seminar 1` in the library. Null when it is off the map.
String? placeOf(String where) {
  for (final p in University.places) {
    if (where.startsWith(p.name)) return p.id;
  }
  for (final (word, id) in const [
    ('Banyan', 'banyan'),
    ('Lab ', 'banyan'),
    ('Seminar', 'library'),
    ('Peepal', 'library'),
    ('Palash Grounds', 'ground'),
    ('Kaveri', 'kaveri'),
    ('Narmada', 'narmada'),
    ('Annapurna', 'canteen'),
    ('Ashoka', 'hall'),
    ('Clock Tower', 'admin'),
    ('GU ', 'bus'),
  ]) {
    if (where.startsWith(word)) return id;
  }
  return null;
}
