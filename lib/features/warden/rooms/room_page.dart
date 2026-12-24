import '../../../core/core.dart';
import '../house/house_look.dart';
import '../round/roll_call.dart';
import '../slips/pass_facts.dart';
import 'pass_record.dart';
import 'room_scene.dart';

/// One room: who lives there, where they are now, and what is going on with
/// them. The rooms next door are a push away.
class RoomPage extends StatefulWidget {
  const RoomPage(this.no, {super.key});

  /// `304`
  final String no;

  /// Fades in, for coming through the window.
  static Route<void> route(String no) => PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 260),
        reverseTransitionDuration: const Duration(milliseconds: 300),
        pageBuilder: (_, _, _) => RoomPage(no),
        transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
      );

  @override
  State<RoomPage> createState() => _RoomPageState();
}

class _RoomPageState extends State<RoomPage> {
  late int _at = (int.parse(widget.no[0]) - 1) * HostelStore.roomsPerFloor + int.parse(widget.no[2]) - 1;
  late final _pages = PageController(initialPage: _at);

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _go(int by) {
    Buzz.tick(context);
    final to = (_at + by).clamp(0, HostelStore.floors * HostelStore.roomsPerFloor - 1);
    context.calm ? _pages.jumpToPage(to) : _pages.animateToPage(to, duration: const Duration(milliseconds: 420), curve: Moves.inOut);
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
    final ink = tone.on(const Color(0xFF7FC4C0)).computeLuminance() > .2 ? Hues.slipInk : const Color(0xFFFFFFFF);
    return ScenePage(
      title: 'Room ${room.no}',
      height: 500,
      share: .56,
      picture: 236,
      ink: ink,
      edge: SceneEdge.flat,
      headline: IgnorePointer(child: SceneTitle('Room ${room.no}', above: floorName(room.floor), below: room.people.isEmpty ? 'Empty this year' : room.people.map((p) => p.first).join(' and '), ink: ink, size: 30)),
      actions: [
        if (_at > 0) SceneAction(Icons.chevron_left_rounded, 'Room before', () => _go(-1)),
        if (_at < rooms.length - 1) SceneAction(Icons.chevron_right_rounded, 'Next room', () => _go(1)),
      ],
      scene: (_, clear) => RoomScene(rooms: rooms, pages: _pages, clear: clear, onRoom: (i) => setState(() => _at = i)),
      children: [
        const SizedBox(height: 8),
        if (room.people.isEmpty) const EmptyState(compact: true, title: 'Nobody lives here', line: 'The room is free.'),
        for (final (i, p) in room.people.indexed) _Resident(p, key: ValueKey(p.id), rule: i < room.people.length - 1),
        SlipList(LinkKind.outpass, title: 'Passes', [for (final p in passes.all) if (ids.contains(p.studentId) && p.active) (p.id, OutpassSlip(p, compact: true))]),
        SlipList(LinkKind.job, title: 'Repairs in ${room.no}', [for (final j in jobs.openJobs) if (roomOfJob(j) == room.no) (j.id, JobSlip(j, compact: true))]),
      ],
    );
  }
}

class _Resident extends StatelessWidget {
  const _Resident(this.person, {super.key, required this.rule});
  final Person person;
  final bool rule;

  @override
  Widget build(BuildContext context) {
    final c = context.campus, p = person;
    final h = context.hues;
    final at = c.hostel.presenceOf(p.id);
    final guardian = c.people.find(p.guardianId);
    return DecoratedBox(
      decoration: BoxDecoration(border: rule ? Border(bottom: BorderSide(color: h.line)) : null),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          CampusRow(
            leading: FaceAvatar.of(p, size: 48, ring: at == Presence.late ? h.warn : null),
            title: p.name,
            sub: whereIs(c, p),
            onTap: () => context.showPerson(p),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              RoundButton(Icons.call_rounded, label: 'Call ${p.first}', onTap: () => context.call(p)),
              const SizedBox(width: 8),
              RoundButton(Icons.chat_bubble_rounded, label: 'Write to ${p.first}', onTap: () => context.writeTo(p)),
            ]),
            rule: false,
          ),
          FactLine('Phone', p.phone, rule: false),
          if (guardian != null) FactLine('Guardian', '${guardian.name}, ${guardian.phone}', rule: false),
          FactLine('Passes', PassRecord(c, p.id).line, rule: false),
          Align(
            alignment: Alignment.centerLeft,
            child: Resize(
              child: at == Presence.campus
                  ? Padding(
                      padding: const EdgeInsets.only(top: 8, bottom: 6),
                      child: CampusButton('${p.first} is in the room', small: true, wide: false, tone: Tone.quiet, icon: Icons.meeting_room_rounded, onTap: () {
                        Buzz.tap(context);
                        c.hostel.setPresence(p.id, Presence.room);
                      }),
                    )
                  : const SizedBox(width: 1),
            ),
          ),
          const SizedBox(height: 6),
        ]),
      ),
    );
  }
}
