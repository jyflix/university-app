import '../../../core/core.dart';

/// Where the student is, as far as the campus knows. [out] is away with an
/// outpass or on the bus, [late] is not back in time, and [night] covers the
/// hours after half past nine as well as a missed roll call.
enum Spot { classroom, campus, library, clinic, room, out, late, night }

/// What a thing in the student's day is about.
enum MarkKind { lesson, meal, gate, library, clinic }

/// How something in the day went. [plain] is neither good nor bad, and [off] is
/// a class that was cancelled.
enum MarkState { good, plain, now, ahead, late, missed, off }

/// One thing in the day, tied to the kite's tail as a bow.
class DayMark {
  const DayMark({
    required this.id,
    required this.kind,
    required this.state,
    required this.at,
    required this.title,
    required this.line,
    this.tone,
    this.link,
  });
  final String id;
  final MarkKind kind;
  final MarkState state;
  final DateTime at;
  final String title;

  /// What happened, in a few words.
  final String line;

  /// Course colour index, for classes.
  final int? tone;
  final AppLink? link;

  /// How a class went, in a word or two. Null when the line says it all.
  String? get word => switch (state) {
    MarkState.good when kind == MarkKind.lesson => 'There',
    MarkState.late when kind == MarkKind.lesson => 'Came late',
    MarkState.missed => 'Missed',
    MarkState.now => 'On now',
    _ => null,
  };

  /// [line] with the [word] in front, for places without a label of its own.
  String get told => word == null ? line : '$word, ${line.toLowerCase()}';

  bool get happened => state != MarkState.ahead && state != MarkState.off;

  /// Colour of the bow in daylight.
  Color get color => switch (kind) {
    MarkKind.lesson => Hues.toneSolid(tone ?? 0),
    MarkKind.meal => const Color(0xFFF08FB0),
    MarkKind.gate => const Color(0xFFFFC93C),
    MarkKind.library || MarkKind.clinic => const Color(0xFF58B98A),
  };
}

/// Everything the campus can tell a guardian about one student's day.
class WardDay {
  const WardDay({
    required this.ward,
    required this.spot,
    required this.line,
    required this.below,
    required this.marks,
  });
  final Person ward;
  final Spot spot;

  /// Where the student is, as a headline: `Ira is in Data Structures`.
  final String line;
  final String below;
  final List<DayMark> marks;

  /// Today, for the student of the guardian who is signed in. Rebuilds [context]
  /// when anything about it changes.
  factory WardDay.watch(BuildContext context) {
    context
      ..watch<TimetableStore>()
      ..watch<AttendanceStore>()
      ..watch<OutpassStore>()
      ..watch<HostelStore>()
      ..watch<HealthStore>()
      ..watch<LibraryStore>()
      ..watch<CanteenStore>()
      ..watch<TransitStore>()
      ..watch<GateStore>();
    return WardDay.read(context.campus, context.ward, context.watchNow());
  }

  factory WardDay.read(Campus c, Person ward, DateTime now) {
    final classes = ward.section == null
        ? const <ClassSession>[]
        : c.timetable.sectionDay(ward.section!, now);
    final marks = _marks(c, ward, classes, now);
    final (spot, line, below) = _where(c, ward, classes, now);
    return WardDay(ward: ward, spot: spot, line: line, below: below, marks: marks);
  }
}

/// Gives the guardian's pages the student they are about.
extension WardContext on BuildContext {
  /// The student the signed-in guardian looks after.
  Person get ward => campus.people.byId(me.wardId!);
}

/// `7` on the hour, `7:30` otherwise.
String _short(DateTime d) => d.minute == 0 ? '${(d.hour + 11) % 12 + 1}' : Fmt.timeShort(d);

/// `at 5:20 pm` today, `yesterday at 5:20 pm` before.
String _at(DateTime d, DateTime now) =>
    sameDay(d, now) ? 'at ${Fmt.time(d)}' : Fmt.dayTimeIn(d, now);

(Spot, String, String) _where(Campus c, Person ward, List<ClassSession> classes, DateTime now) {
  final name = ward.first;
  final hour = now.hour + now.minute / 60;
  final presence = c.hostel.presenceOf(ward.id);
  final home = '${University.hostel}, room ${ward.room}';

  final pass = c.outpass.activeOf(ward.id);
  final ride = c.transit.rideOf(ward.id);
  if (ride != null && !(pass != null && pass.lateAt(now))) {
    final bus = c.transit.route(ride.routeId), next = c.transit.nextStop(bus.id);
    final running = ride.status == TripStatus.running && next != null;
    return (
      running ? Spot.out : Spot.campus,
      '$name is on the bus',
      '${bus.name}, ${bus.bus}. ${running ? 'Next stop: ${next.name}' : 'It leaves ${_at(c.transit.nextDeparture(bus.id), now)}'}',
    );
  }
  if (pass != null && pass.status == PassStatus.out) {
    final place = pass.destination.split(',').first;
    if (pass.lateAt(now)) {
      return (
        Spot.late,
        '$name is ${Fmt.span(now.difference(pass.backBy))} late',
        'Due back from $place ${_at(pass.backBy, now)}',
      );
    }
    final back = sameDay(pass.backBy, now)
        ? ', back\u00A0by\u00A0${_short(pass.backBy)}'
        : ' until ${Fmt.dayIn(pass.backBy, now)}';
    return (
      Spot.out,
      'Out in $place$back',
      'Left ${University.mainGate} ${pass.outAt == null ? 'today' : _at(pass.outAt!, now)}',
    );
  }

  final visit = c.health
      .of(ward.id)
      .where((v) => v.status == VisitStatus.waiting || v.status == VisitStatus.inRoom)
      .firstOrNull;
  if (visit != null) {
    return (
      Spot.clinic,
      '$name is at ${University.clinic}',
      visit.status == VisitStatus.inRoom
          ? 'With ${c.people.persona(Role.health).styled} now'
          : 'Waiting with token ${visit.token}. ${visit.reason}',
    );
  }

  if (c.hostel.missing.any((p) => p.id == ward.id)) {
    return (
      Spot.night,
      '$name was not at roll call',
      '${c.people.persona(Role.warden).name} is looking into it',
    );
  }
  if (hour >= 21.5 || hour < 6) {
    if (presence == Presence.room || c.hostel.rollOf(ward.id) == true) {
      return (Spot.night, '$name is in for the night', home);
    }
    return (
      Spot.night,
      '$name is on campus',
      'No one has seen them leave. Roll call is still open',
    );
  }

  if (c.health.restNote(ward.id, now) case final note?) {
    return (
      Spot.room,
      '$name is resting',
      'Until ${Fmt.dayIn(note.restUntil, now)}, says ${c.people.persona(Role.health).styled}',
    );
  }

  final on = [
    for (final s in classes)
      if (!s.cancelled) s,
  ];
  final live = on.where((s) => s.phase(now) == SessionPhase.live).firstOrNull;
  if (live != null) {
    if (c.attendance.markOf(ward.id, live) == Mark.absent) {
      return (Spot.campus, '$name is not in class', 'Marked absent in ${live.course.name}');
    }
    return (
      Spot.classroom,
      '$name is in ${live.course.name}',
      '${live.room}, until ${Fmt.time(live.end)}',
    );
  }

  final seat = c.library.seatOf(ward.id);
  if (seat != null) {
    return (Spot.library, '$name is in the library', '${University.library}, seat $seat');
  }

  final spot = presence == Presence.room ? Spot.room : Spot.campus;
  final missed = on.where((s) => c.attendance.markOf(ward.id, s) == Mark.absent).length;
  final place = presence == Presence.room ? home : 'On campus';
  final next = on.where((s) => s.start.isAfter(now)).firstOrNull;
  if (next != null) {
    final then = missed > 0
        ? 'Missed ${Fmt.plural(missed, 'class', 'classes')} today'
        : '${next.course.name} next, ${next.room}';
    return (
      spot,
      next == on.first
          ? '$name’s day starts at ${_short(next.start)}'
          : '$name is free until ${_short(next.start)}',
      then,
    );
  }
  if (on.isEmpty) return (spot, '$name has the day off', place);
  return (
    spot,
    '$name’s classes are over',
    missed > 0 ? '$place. Missed ${Fmt.plural(missed, 'class', 'classes')}' : place,
  );
}

List<DayMark> _marks(Campus c, Person ward, List<ClassSession> classes, DateTime now) {
  final out = <DayMark>[];
  for (final s in classes) {
    final mark = c.attendance.markOf(ward.id, s);
    final from = Fmt.timeShort(s.start), to = Fmt.time(s.end);
    final (state, line) = switch (s.phase(now)) {
      SessionPhase.cancelled => (MarkState.off, 'Cancelled'),
      SessionPhase.before => (MarkState.ahead, 'At ${Fmt.time(s.start)}, ${s.room}'),
      _ when mark == Mark.absent => (MarkState.missed, '$from to $to'),
      _ when mark == Mark.late => (MarkState.late, '$from to $to'),
      _ when mark == Mark.present => (MarkState.good, '$from to $to'),
      _ when mark == Mark.excused => (MarkState.plain, 'Excused, $from to $to'),
      SessionPhase.live => (MarkState.now, 'Until $to'),
      _ => (MarkState.plain, '$from to $to. Not marked yet'),
    };
    out.add(
      DayMark(
        id: s.id,
        kind: MarkKind.lesson,
        state: state,
        at: s.start,
        title: s.course.name,
        line: line,
        tone: s.course.tone,
        link: AppLink(LinkKind.register, s.id),
      ),
    );
  }
  for (final o in c.canteen.of(ward.id)) {
    if (!sameDay(o.placedAt, now) || o.status == OrderStatus.cancelled) continue;
    final dishes = [for (final e in o.lines.entries) c.canteen.dish(e.key).name].join(', ');
    out.add(
      DayMark(
        id: o.id,
        kind: MarkKind.meal,
        state: MarkState.good,
        at: o.collectedAt ?? o.placedAt,
        title: 'Ate at the canteen',
        line: '$dishes, ${Fmt.time(o.collectedAt ?? o.placedAt)}',
      ),
    );
  }
  final hour = now.hour + now.minute / 60;
  for (final m in Meal.values) {
    final said = c.canteen.coming(m, ward.id);
    if (said != true) continue;
    final at = dayPlus(now, 0, (m.from * 60).round());
    out.add(
      DayMark(
        id: 'meal-${m.name}',
        kind: MarkKind.meal,
        state: hour < m.from ? MarkState.ahead : MarkState.plain,
        at: at,
        title: '${m.label} at the mess',
        line: hour < m.from ? 'Said yes to it, from ${Fmt.time(at)}' : 'Was on the list',
      ),
    );
  }
  for (final e in c.gate.of(ward.id)) {
    if (!sameDay(e.at, now)) continue;
    out.add(
      DayMark(
        id: e.id,
        kind: MarkKind.gate,
        state: MarkState.good,
        at: e.at,
        title: e.into ? 'Back on campus' : 'Left campus',
        line: '${e.gate}, ${Fmt.time(e.at)}',
        link: const AppLink(LinkKind.outpass),
      ),
    );
  }
  for (final l in c.library.of(ward.id)) {
    final book = c.library.book(l.bookId).title;
    if (sameDay(l.issuedAt, now)) {
      out.add(
        DayMark(
          id: '${l.id}-out',
          kind: MarkKind.library,
          state: MarkState.good,
          at: l.issuedAt,
          title: 'Borrowed a book',
          line: book,
        ),
      );
    }
    if (l.returnedAt != null && sameDay(l.returnedAt!, now)) {
      out.add(
        DayMark(
          id: '${l.id}-in',
          kind: MarkKind.library,
          state: MarkState.good,
          at: l.returnedAt!,
          title: 'Returned a book',
          line: book,
        ),
      );
    }
  }
  for (final v in c.health.of(ward.id)) {
    if (v.seenAt == null || !sameDay(v.seenAt!, now)) continue;
    out.add(
      DayMark(
        id: v.id,
        kind: MarkKind.clinic,
        state: v.restDays > 0 ? MarkState.late : MarkState.plain,
        at: v.seenAt!,
        title: 'Saw the doctor',
        line: v.restDays > 0 ? 'Rest for ${Fmt.plural(v.restDays, 'day')}' : v.reason,
        link: AppLink(LinkKind.visit, v.id),
      ),
    );
  }
  return out..sort((a, b) => a.at.compareTo(b.at));
}
