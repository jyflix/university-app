import '../../../../core/core.dart';
import 'campus_life.dart';

/// What is going on at one place at this moment, in words.
typedef PlaceNow = ({
  /// One plain statement, short enough for a headline.
  String line,
  String below,

  /// More statements with their icons, for the panel on the map.
  List<(IconData, String)> facts,

  /// How full the place is, from 0 to 1, and what to call it. Null for places
  /// that do not fill up.
  (double, String)? full,
});

/// Reads from the stores what is going on at [place]. It does not listen to
/// them, so a widget that shows the result has to watch them itself.
PlaceNow placeNow(Campus c, Place place) {
  final now = c.clock.now;
  final next = c.board.upcoming.where((e) => placeOf(e.place) == place.id).firstOrNull;
  final hosts = [
    if (next != null)
      (Icons.local_activity_rounded, '${next.title}, ${Fmt.dayTimeIn(next.start, now)}'),
  ];
  final jobs = c.jobs.openJobs.where((j) => j.placeId == place.id).length;
  final repairs = [
    for (final o in c.outages.offAt(place.id))
      (o.supply.icon, '${o.supply.gone} until ${Fmt.time(o.until)}. ${o.why}'),
    if (jobs > 0) (Icons.handyman_rounded, '${Fmt.plural(jobs, 'repair')} on the list here'),
  ];
  switch (place.id) {
    case 'canteen':
      final hour = now.hour + now.minute / 60;
      final rail = c.canteen.rail.length;
      final gone = c.canteen.menu.where((d) => d.soldOut).map((d) => d.name).toList();
      final best = c.canteen.bestSellers.firstOrNull?.$1.name;
      return (
        line: 'Food in ${c.canteen.waitMinutes} min',
        below: rail == 0
            ? 'Nothing on the rail, so order now'
            : '${Fmt.plural(rail, 'token')} on the rail',
        facts: [
          if (hour < Meal.breakfast.from || hour >= Meal.dinner.to)
            (Icons.nights_stay_rounded, 'The night counter is open'),
          if (best != null)
            (Icons.restaurant_rounded, 'Most asked for today: ${listFood([best], inside: true)}'),
          if (gone.isNotEmpty)
            (Icons.remove_shopping_cart_rounded, 'Sold out: ${listFood(gone, inside: true)}'),
          ...hosts,
          ...repairs,
        ],
        full: null,
      );
    case 'library':
      final taken = c.library.seatsTaken, all = c.library.seatsTotal;
      return (
        line: taken == all ? 'Every seat is taken' : '${Fmt.plural(all - taken, 'seat')} free',
        below: 'Each lit window is someone reading',
        facts: [
          (
            Icons.menu_book_rounded,
            '${Fmt.plural(c.library.openLoans.length, 'book')} out on loan',
          ),
          ...hosts,
          ...repairs,
        ],
        full: (taken / all, '$taken of $all seats taken'),
      );
    case 'clinic':
      final q = c.health.queue.length;
      final busy = c.health.inRoom != null;
      final doctor = c.people.persona(Role.health).styled;
      return (
        line: q == 0 ? 'Nobody is waiting' : '${Fmt.plural(q, 'person', 'people')} waiting',
        below: busy
            ? '$doctor is with someone now'
            : (q == 0 ? 'Walk straight in' : '$doctor calls the next one soon'),
        facts: [
          if (c.health.seenToday > 0)
            (
              Icons.healing_rounded,
              '${Fmt.plural(c.health.seenToday, 'person', 'people')} seen today',
            ),
          (Icons.nights_stay_rounded, 'Open all night'),
          ...repairs,
        ],
        full: null,
      );
    case 'kaveri':
      final people = c.hostel.residents.length;
      final inside = c.hostel.countOf(Presence.room);
      final out = c.hostel.countOf(Presence.out) + c.hostel.countOf(Presence.late);
      return (
        line: '$inside of $people are in',
        below: 'A lit window means someone is home',
        facts: [
          (
            Icons.door_front_door_rounded,
            out == 0
                ? 'Nobody is out on a pass'
                : '${Fmt.plural(out, 'person', 'people')} out on a pass',
          ),
          (Icons.bedtime_rounded, 'Doors close at ${University.curfewHour - 12} pm'),
          ...hosts,
          ...repairs,
        ],
        full: (inside / people, '$inside of $people in their rooms'),
      );
    case 'narmada':
      final warden = c.people
          .ofRole(Role.warden)
          .where((p) => p.title.contains(place.name))
          .firstOrNull;
      return (
        line: 'Quiet over there',
        below: warden == null ? place.note : '${warden.name} is the warden',
        facts: [(Icons.meeting_room_rounded, 'Rooms 101 to 412'), ...hosts, ...repairs],
        full: null,
      );
    case 'banyan':
      final classes = [
        for (final s in const ['CS-2A', 'CS-2B', 'CS-4A']) ...c.timetable.sectionDay(s, now),
      ]..sort((a, b) => a.start.compareTo(b.start));
      final live = [
        for (final s in classes)
          if (s.phase(now) == SessionPhase.live) s,
      ];
      final then = classes.where((s) => s.start.isAfter(now) && !s.cancelled).firstOrNull;
      return (
        line: live.isNotEmpty
            ? '${Fmt.plural(live.length, 'class is', 'classes are')} on'
            : (then != null
                  ? 'Next class at ${Fmt.time(then.start)}'
                  : (classes.isEmpty ? 'No classes today' : 'Classes are over')),
        below: live.isNotEmpty
            ? '${live.first.course.name} until ${Fmt.time(live.first.end)}'
            : (then == null ? 'The rooms are free' : '${then.course.name}, ${then.room}'),
        facts: [
          for (final s in live)
            (Icons.co_present_rounded, '${s.course.name}, ${s.room}, until ${Fmt.time(s.end)}'),
          if (live.isNotEmpty && then != null)
            (Icons.schedule_rounded, 'Then ${then.course.name} at ${Fmt.time(then.start)}'),
          ...hosts,
          ...repairs,
        ],
        full: null,
      );
    case 'admin':
      final n = c.admissions.counter.length;
      final opens = countersOpen(now);
      return (
        // Some come before it opens, and nobody is sent home at five while
        // they still stand in line.
        line: n > 0 ? '$n in line' : (opens != null ? 'Counters are closed' : 'No line at all'),
        below: switch (opens) {
          final at? when n == 0 => 'They open ${Fmt.dayTimeIn(at, now)}',
          final at? when sameDay(at, now) => 'The counter opens at ${Fmt.time(at)}',
          _ => 'At the admissions counter',
        },
        facts: [
          for (final r in const [Role.admin, Role.accounts, Role.admissions])
            if (c.people.persona(r) case final p)
              (RoleLook.of(r).icon, '${p.styled}, ${p.title.toLowerCase()}'),
          ...repairs,
        ],
        full: null,
      );
    case 'bus':
      final held = [
        for (final r in TransitStore.routes)
          if (c.transit.faults(r.id).isNotEmpty) r,
      ];
      final soon = [
        for (final r in TransitStore.routes)
          if (!held.contains(r)) (r, c.transit.nextDeparture(r.id)),
      ]..sort((a, b) => a.$2.compareTo(b.$2));
      final road = TransitStore.routes
          .where((r) => c.transit.trip(r.id).status != TripStatus.parked)
          .length;
      final wait = Fmt.minutesTo(soon.first.$2, now);
      return (
        line: wait < 60
            ? '${soon.first.$1.name} bus in $wait min'
            : '${soon.first.$1.name} bus at ${Fmt.time(soon.first.$2)}',
        below:
            'The next bus out. ${road == 0 ? 'All three are in the bay' : '${Fmt.plural(road, 'bus is', 'buses are')} on the road'}',
        facts: [
          for (final (r, at) in soon)
            (Icons.directions_bus_rounded, '${r.name} leaves ${Fmt.dayTimeIn(at, now)}'),
          for (final r in held) (Icons.build_rounded, '${r.name} waits for a repair'),
        ],
        full: null,
      );
    case 'gate':
      final last = c.gate.book.firstOrNull;
      return (
        line: c.gate.inToday == 0 ? 'Nobody came in yet' : '${c.gate.inToday} came in today',
        below: last == null
            ? 'The gate book is empty'
            : 'The last person passed ${Fmt.ago(last.at, now)}',
        facts: [
          (
            Icons.logout_rounded,
            c.gate.outToday == 0 ? 'Nobody went out today' : '${c.gate.outToday} went out today',
          ),
          (
            Icons.badge_rounded,
            '${Fmt.plural(c.gate.visitorsWith(VisitorStatus.inside).length, 'visitor')} on campus',
          ),
          (
            Icons.inventory_2_rounded,
            '${Fmt.plural(c.gate.waitingParcels.length, 'parcel')} to collect',
          ),
        ],
        full: null,
      );
    default:
      final live = next != null && !next.start.isAfter(now);
      return (
        line: next == null
            ? 'Free all week'
            : (live
                  ? 'On now'
                  : '${place.kind == PlaceKind.sport ? 'Match' : 'Show'} ${Fmt.onDay(next.start, now)}'),
        below: next == null ? place.note : '${next.title}, ${Fmt.time(next.start)}',
        facts: [
          for (final e in c.board.upcoming)
            if (placeOf(e.place) == place.id)
              (Icons.local_activity_rounded, '${e.title}, ${Fmt.dayTimeIn(e.start, now)}'),
          ...repairs,
        ],
        full: null,
      );
  }
}

/// When the counters in the Clock Tower open again: from nine to five, not on
/// Sundays. Null while they are open.
DateTime? countersOpen(DateTime now) {
  if (now.weekday != DateTime.sunday && now.hour >= 9 && now.hour < 17) return null;
  var next = dayPlus(now, now.hour < 9 ? 0 : 1, 9 * 60);
  if (next.weekday == DateTime.sunday) next = dayPlus(next, 1, 9 * 60);
  return next;
}

/// What the whole campus is doing, for the headline while no place is chosen.
({String line, String below}) campusNow(Campus c, CampusLife life) {
  final h = life.hour;
  final event = c.board.upcoming.where((e) => sameDay(e.start, c.clock.now)).firstOrNull;
  final tonight = event == null
      ? null
      : '${event.title.split(': ').first} ${event.start.isAfter(c.clock.now) ? 'at ${Fmt.time(event.start)}' : 'is on'}, ${event.place}';
  final meal = Meal.around(h);
  final eating = h >= meal.from && h < meal.to;
  final classes = life.classrooms.length;
  final line = switch (h) {
    < 5.5 || >= 23 => 'The campus is asleep',
    < 7.5 => 'The campus wakes up',
    _ when life.bustle == 1 => 'Classes are changing',
    _ when eating => '${meal.label} is on',
    _ when classes > 0 => '${Fmt.plural(classes, 'class is', 'classes are')} on',
    >= 18.6 => 'The lamps are on',
    _ => 'A quiet hour',
  };
  return (
    line: line,
    below:
        tonight ?? '${Fmt.plural(life.rooms.length, 'light is', 'lights are')} on in Kaveri House',
  );
}
