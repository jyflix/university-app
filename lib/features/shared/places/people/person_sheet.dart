import '../../../../core/core.dart';
import '../map/place_now.dart';

/// Whether [me] may see the phone numbers of students and guardians. Only
/// people who work here may.
bool mayReachStudents(Person me) => me.role != Role.student && me.role != Role.guardian;

/// Whom [me] can look up. Guardians are private people, so only staff find
/// them, and a guardian finds no students but their own.
bool mayFind(Person me, Person p) =>
    p.active &&
    p.id != me.id &&
    (p.role != Role.guardian || mayReachStudents(me)) &&
    (p.role != Role.student || me.role != Role.guardian || p.id == me.wardId);

/// Slides up everything there is to know about somebody.
Future<void> showPersonSheet(BuildContext context, Person person) => showCampusSheet(
  context,
  title: person.styled,
  lead: person.title,
  builder: (_) => _PersonSheet(person),
);

/// Where somebody can be found at this hour, in words, and the id of the place
/// on the map. The place is null when there is none to show.
({String line, String? place}) whereabouts(Campus c, Person p) {
  final now = c.clock.now;
  String from(String place, DateTime? opens) =>
      opens == null ? place : '$place, ${Fmt.dayTimeIn(opens, now)}';
  switch (p.role) {
    case Role.teacher:
      if (c.leave.away(p.id, now)) return (line: 'On leave today', place: null);
      final s = c.timetable.teacherNowOrNext(p.id, now);
      if (s == null) return (line: 'No classes this week', place: 'banyan');
      if (s.phase(now) == SessionPhase.live) {
        return (line: 'Teaching in ${s.room} until ${Fmt.time(s.end)}', place: 'banyan');
      }
      return (line: 'Next class ${Fmt.dayTimeIn(s.start, now)}, ${s.room}', place: 'banyan');
    case Role.student:
      if (c.transit.rideOf(p.id) case final ride?) {
        return (line: 'On the ${c.transit.route(ride.routeId).name} bus', place: 'bus');
      }
      if (c.outpass.activeOf(p.id)?.status == PassStatus.out) {
        return (line: 'Off campus, on a pass', place: null);
      }
      final s = c.timetable.nowOrNext(p.section ?? '', now);
      if (s == null || s.phase(now) != SessionPhase.live) {
        return (line: 'No class now', place: null);
      }
      return (line: 'In class until ${Fmt.time(s.end)}', place: null);
    case Role.guardian:
      return (line: 'Not on campus', place: null);
    case Role.cafeteria:
      return (line: University.canteen, place: 'canteen');
    case Role.security:
      return p.title.contains(University.sideGate)
          ? (line: University.sideGate, place: null)
          : (line: University.mainGate, place: 'gate');
    case Role.warden:
      return p.title.contains('Narmada')
          ? (line: 'Narmada House', place: 'narmada')
          : (line: University.hostel, place: 'kaveri');
    case Role.librarian:
      return (line: University.library, place: 'library');
    case Role.transport:
      final bus = TransitStore.routes.where((r) => r.driverId == p.id).firstOrNull;
      final next = bus != null && c.transit.trip(bus.id).status == TripStatus.running
          ? c.transit.nextStop(bus.id)
          : null;
      return (line: next == null ? 'Bus Bay' : 'On the road, ${next.name} next', place: 'bus');
    case Role.health:
      return (line: University.clinic, place: 'clinic');
    case Role.facilities:
      return (line: 'Wherever something is broken', place: null);
    case Role.admin || Role.admissions || Role.accounts:
      return (line: from('Clock Tower', countersOpen(now)), place: 'admin');
  }
}

class _PersonSheet extends StatelessWidget {
  const _PersonSheet(this.person);
  final Person person;

  /// Puts the sheet away and goes on from the page under it.
  void _leave(BuildContext context, void Function(BuildContext page) go) {
    final page = Navigator.of(context).context;
    Navigator.of(context).pop();
    go(page);
  }

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final p = person;
    context.watchNow();
    final at = whereabouts(context.campus, p);
    final number =
        (p.role != Role.student && p.role != Role.guardian) || mayReachStudents(context.me);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 172,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Blossom(RoleLook.of(p.role).flower, size: 136, bloomIn: true, sway: true),
              FaceAvatar.of(p, size: 86, ring: h.paper),
            ],
          ),
        ),
        const SizedBox(height: 12),
        CampusRow(
          leading: SizedBox(width: 30, child: Icon(Icons.place_rounded, color: h.bloomText)),
          title: at.line,
          sub: at.place == null ? null : 'Show it on the map',
          trailing: at.place == null ? null : Icon(Icons.chevron_right_rounded, color: h.inkFaint),
          onTap: at.place == null
              ? null
              : () => _leave(context, (page) => page.openLink(AppLink(LinkKind.map, at.place))),
        ),
        CampusRow(
          leading: SizedBox(
            width: 30,
            child: Icon(number ? Icons.call_rounded : Icons.lock_rounded, color: h.bloomText),
          ),
          title: number ? p.phone : 'Number not shown',
          sub: number ? null : 'Students’ numbers are only for staff. Write instead.',
          rule: false,
        ),
        if (p.id != context.me.id) ...[
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: CampusButton(
                  'Write',
                  icon: Icons.chat_rounded,
                  onTap: () => _leave(context, (page) => page.writeTo(p)),
                ),
              ),
              if (number) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: CampusButton(
                    'Call',
                    icon: Icons.call_rounded,
                    tone: Tone.quiet,
                    onTap: () => _leave(context, (page) => page.call(p)),
                  ),
                ),
              ],
            ],
          ),
        ],
      ],
    );
  }
}
