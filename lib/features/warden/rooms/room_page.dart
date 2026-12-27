import '../../../core/core.dart';
import '../../shared/requests/beds/bed_page.dart';
import '../house/house_look.dart';
import '../round/roll_call.dart';
import 'pass_record.dart';
import 'room_scene.dart';

/// The page of one room: who lives there, where they are now, their outpasses
/// and the repairs. Push the picture sideways to go to the room next door.
class RoomPage extends StatefulWidget {
  const RoomPage(this.no, {super.key});

  /// The number of the room: the floor, then the room on it, as in `304`.
  final String no;

  /// A route that fades in, for the way through the window of the house.
  static Route<void> route(String no) => PageRouteBuilder(
    transitionDuration: const Duration(milliseconds: 260),
    reverseTransitionDuration: const Duration(milliseconds: 300),
    pageBuilder: (_, _, _) => RoomPage(no),
    transitionsBuilder: (_, a, _, child) => FadeTransition(
      opacity: a.drive(CurveTween(curve: Curves.easeOut)),
      child: child,
    ),
  );

  @override
  State<RoomPage> createState() => _RoomPageState();
}

class _RoomPageState extends State<RoomPage> {
  late int _at =
      (int.parse(widget.no[0]) - 1) * HostelStore.roomsPerFloor + int.parse(widget.no[2]) - 1;
  late final _pages = PageController(initialPage: _at);

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _go(int by) {
    Buzz.tick(context);
    final to = (_at + by).clamp(0, HostelStore.floors * HostelStore.roomsPerFloor - 1);
    context.calm
        ? _pages.jumpToPage(to)
        : _pages.animateToPage(to, duration: const Duration(milliseconds: 420), curve: Moves.inOut);
  }

  @override
  Widget build(BuildContext context) {
    context.watch<HostelStore>();
    context.watchNow();
    final c = context.campus;
    final jobs = context.watch<JobStore>();
    final passes = context.watch<OutpassStore>();
    final rooms = sightsOf(c, HouseMood.open);
    final room = rooms[_at];
    final ids = {for (final p in room.people) p.id};
    final tone = SkyTone.at(c.clock.hour, dim: context.hues.dark ? .22 : 0);
    final ink = tone.on(const Color(0xFF7FC4C0)).computeLuminance() > .2
        ? Hues.slipInk
        : const Color(0xFFFFFFFF);
    return ScenePage(
      title: 'Room ${room.no}',
      height: 500,
      share: .56,
      picture: 236,
      ink: ink,
      edge: SceneEdge.flat,
      headline: SceneTitle(
        'Room ${room.no}',
        above: HostelStore.floorName(room.floor),
        below: room.people.isEmpty
            ? 'Empty this year'
            : room.people.map((p) => p.first).join(' and '),
        ink: ink,
        size: 30,
      ),
      actions: [
        if (_at > 0) SceneAction(Icons.chevron_left_rounded, 'Room before', () => _go(-1)),
        if (_at < rooms.length - 1)
          SceneAction(Icons.chevron_right_rounded, 'Next room', () => _go(1)),
      ],
      scene: (_, clear) => RoomScene(
        rooms: rooms,
        pages: _pages,
        clear: clear,
        onRoom: (i) => setState(() => _at = i),
      ),
      children: [
        const SizedBox(height: 8),
        if (room.people.isEmpty)
          const EmptyState(compact: true, title: 'Nobody lives here', line: 'The room is free.'),
        for (final (i, p) in room.people.indexed)
          _Resident(p, key: ValueKey(p.id), rule: i < room.people.length - 1),
        if (room.people.length < HostelStore.bedsPerRoom)
          _FreeBed(room.no, whole: room.people.isEmpty),
        SlipList(LinkKind.outpass, title: 'Passes', [
          for (final p in passes.all)
            if (ids.contains(p.studentId) && p.active) (p.id, OutpassSlip(p, compact: true)),
        ]),
        SlipList(LinkKind.job, title: 'Repairs in ${room.no}', [
          for (final j in jobs.openJobs)
            if (roomOfJob(j) == room.no) (j.id, JobSlip(j, compact: true)),
        ]),
      ],
    );
  }
}

/// The free beds of a room, and the people who have asked for one.
class _FreeBed extends StatelessWidget {
  const _FreeBed(this.room, {required this.whole});
  final String room;
  final bool whole;

  @override
  Widget build(BuildContext context) {
    final hostel = context.campus.hostel, people = context.campus.people;
    final asked = [
      for (final b in hostel.toHouse)
        if (b.from != room) b,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHead(whole ? 'Two free beds' : 'A free bed'),
        if (asked.isEmpty)
          Text('Nobody has asked for one.', style: T.body.tint(context.hues.inkSoft)),
        for (final (i, b) in asked.indexed)
          if (people.byId(b.personId) case final p)
            CampusRow(
              leading: FaceAvatar.of(p, size: 48),
              title: p.name,
              sub: b.from == null ? 'Is new and needs a bed' : 'Would like to leave ${b.from}',
              trailing: Icon(Icons.chevron_right_rounded, color: context.hues.inkFaint),
              rule: i < asked.length - 1,
              onTap: () => context.openLink(AppLink(LinkKind.bed, b.id)),
            ),
      ],
    );
  }
}

class _Resident extends StatelessWidget {
  const _Resident(this.person, {super.key, required this.rule});
  final Person person;
  final bool rule;

  /// Opens the list of free beds, to move somebody who has not asked for it
  /// with a slip.
  Future<void> _move(BuildContext context) => showCampusSheet(
    context,
    title: 'Another room for ${person.first}',
    lead: FreeBeds.of(context.campus.hostel, person).isEmpty
        ? null
        : '${person.first} and their family hear it at once.',
    builder: (sheet) => FreeBeds(
      person,
      none: 'Nobody can move before someone leaves.',
      onGiven: () => Navigator.pop(sheet),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final c = context.campus, p = person;
    final h = context.hues;
    final at = c.hostel.presenceOf(p.id);
    final guardian = c.people.find(p.guardianId);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: rule ? Border(bottom: BorderSide(color: h.line)) : null,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CampusRow(
              leading: FaceAvatar.of(p, size: 48, ring: at == Presence.late ? h.warn : null),
              title: p.name,
              sub: whereIs(c, p),
              onTap: () => context.showPerson(p),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  RoundButton(
                    Icons.call_rounded,
                    label: 'Call ${p.first}',
                    onTap: () => context.call(p),
                  ),
                  const SizedBox(width: 8),
                  RoundButton(
                    Icons.chat_bubble_rounded,
                    label: 'Write to ${p.first}',
                    onTap: () => context.writeTo(p),
                  ),
                ],
              ),
              rule: false,
            ),
            Fact('Phone', p.phone),
            if (guardian != null) Fact('Guardian', '${guardian.name}, ${guardian.phone}'),
            Fact('Passes', PassRecord(c, p.id).line),
            Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 6),
              child: Resize(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (at == Presence.campus)
                      CampusButton(
                        'Mark ${p.first} as in',
                        small: true,
                        wide: false,
                        tone: Tone.quiet,
                        icon: Icons.meeting_room_rounded,
                        onTap: () {
                          Buzz.tap(context);
                          c.hostel.setPresence(p.id, Presence.room);
                        },
                      ),
                    CampusButton(
                      'Another room',
                      small: true,
                      wide: false,
                      tone: Tone.quiet,
                      icon: Icons.bed_rounded,
                      onTap: () => _move(context),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 6),
          ],
        ),
      ),
    );
  }
}
