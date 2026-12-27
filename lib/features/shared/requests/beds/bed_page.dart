import '../../../../core/core.dart';
import '../others/item_page.dart';

/// One request for a bed: what became of it, and for the warden the beds that
/// are free.
class BedPage extends StatelessWidget {
  const BedPage(this.id, {super.key});
  final String id;

  @override
  Widget build(BuildContext context) {
    final hostel = context.watch<HostelStore>();
    final b = hostel.beds.where((b) => b.id == id).firstOrNull;
    if (b == null || b.status == BedStatus.cancelled) return const DeadEnd(LinkKind.bed);
    final people = context.campus.people, me = context.me;
    final who = people.byId(b.personId), warden = people.persona(Role.warden);
    final decides = me.role == Role.warden, mine = b.personId == me.id;
    final mate = b.status == BedStatus.given && who.room == b.room
        ? people.inRoom(b.room!).where((p) => p.id != who.id).firstOrNull
        : null;
    // With a single free bed there is nothing to choose, so the footer offers
    // it next to the refusal.
    final free = FreeBeds.of(hostel, who), only = free.length == 1 ? free.single : null;
    return CampusPage(
      title: switch (b.status) {
        BedStatus.given => 'Room ${b.room}',
        BedStatus.declined => 'Not this time',
        _ => b.from == null ? 'A bed for ${who.first}' : 'Another room',
      },
      lead: switch (b.status) {
        BedStatus.given => '${HostelStore.floorOf(b.room!)}, ${University.hostel}.',
        BedStatus.declined => 'The answer is on the slip.',
        _ => decides ? null : '${warden.first} looks for one.',
      },
      footer: !decides || !b.open
          ? null
          : Row(
              children: [
                Expanded(
                  flex: 2,
                  child: CampusButton(
                    'Not this time',
                    tone: Tone.quiet,
                    onTap: () => _refuse(context, b, who),
                  ),
                ),
                if (only != null) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 3,
                    child: CampusButton(
                      'Give it to ${who.first}',
                      onTap: () => FreeBeds.give(context, who, only),
                    ),
                  ),
                ],
              ],
            ),
      children: [
        const SizedBox(height: 14),
        SlipHero(id: '${LinkKind.bed}-${b.id}', child: BedSlip(b)),
        if (b.open && decides)
          FreeBeds(who, pick: only == null, none: 'The slip waits here until someone leaves.'),
        if (!decides || !b.open) ...[
          const SizedBox(height: 18),
          Hands([
            if (b.from != null && b.why.isNotEmpty)
              Hand(who, 'Asked', b.at)
            else if (b.why.isNotEmpty)
              Hand(people.persona(Role.admissions), 'Asked', b.at),
            Hand(
              warden,
              switch (b.status) {
                BedStatus.given => 'Gave the room',
                BedStatus.declined => 'Declined',
                _ => 'Decides',
              },
              b.decidedAt,
              stopped: b.status == BedStatus.declined,
            ),
          ]),
        ],
        if (b.open && !decides) ...[
          const SizedBox(height: 22),
          Handoff(to: Role.warden, doing: 'to find a bed', link: AppLink(LinkKind.bed, b.id)),
        ],
        if (mate != null) ...[
          SectionHead(mine ? 'In the other bed' : 'They live with'),
          CampusRow(
            leading: FaceAvatar.of(mate, size: 48),
            title: mate.name,
            sub: mate.title,
            trailing: Icon(Icons.chevron_right_rounded, color: context.hues.inkFaint),
            rule: false,
            onTap: () => context.showPerson(mate),
          ),
        ],
        if (b.open && mine) ...[
          const SizedBox(height: 18),
          CampusButton(
            'Take it back',
            tone: Tone.ghost,
            onTap: () {
              Buzz.tap(context);
              say(context, 'Request taken back', icon: Icons.undo_rounded, paper: Paper.canary);
              Navigator.of(context).pop();
              hostel.cancelBed(b.id);
            },
          ),
        ],
      ],
    );
  }

  Future<void> _refuse(BuildContext context, BedRequest b, Person who) async {
    final why = await askWhy(
      context,
      title: 'Not this time',
      lead:
          '${b.from == null ? context.campus.people.persona(Role.admissions).first : who.first} will read your reason.',
      usual: const [
        'Every bed is taken',
        'Ask again when the semester ends',
        'Come and talk to me first',
        'Narmada House has a bed',
      ],
    );
    if (why == null || !context.mounted) return;
    Buzz.thud(context);
    context.campus.hostel.refuseBed(b.id, why);
  }
}

/// Every free bed in the house, to give one to [person].
class FreeBeds extends StatelessWidget {
  const FreeBeds(this.person, {super.key, this.pick = true, required this.none, this.onGiven});
  final Person person;

  /// Whether each bed has a button that gives it away. Without, the list is only
  /// there to read.
  final bool pick;

  /// What to do while every bed is taken.
  final String none;
  final VoidCallback? onGiven;

  /// The rooms with a free bed, without the one [person] lives in already.
  static List<String> of(HostelStore hostel, Person person) => [
    for (final r in hostel.freeBeds)
      if (r != person.room) r,
  ];

  /// Moves [person] to [room] and says so at the edge of the screen.
  static void give(BuildContext context, Person person, String room) {
    Buzz.thud(context);
    context.campus.hostel.moveTo(person.id, room);
    say(
      context,
      '${person.first} lives in $room now',
      icon: Icons.bed_rounded,
      paper: Paper.canary,
    );
  }

  @override
  Widget build(BuildContext context) {
    final people = context.campus.people;
    final free = of(context.watch<HostelStore>(), person);
    if (free.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 24),
        child: EmptyState(compact: true, title: 'Every bed is taken', line: none),
      );
    }
    return GlideColumn(
      children: [
        SectionHead(free.length == 1 ? 'The free bed' : 'Free beds'),
        for (final (i, room) in free.indexed)
          CampusRow(
            key: ValueKey(room),
            leading: SizedBox(
              width: 52,
              child: Text(room, textScaler: TextScaler.noScaling, style: T.figure.size(25)),
            ),
            title: switch (people.inRoom(room).firstOrNull) {
              final mate? => 'With ${mate.name}',
              _ => 'Nobody lives here',
            },
            sub: HostelStore.floorOf(room),
            trailing: !pick
                ? null
                : CampusButton(
                    'Give it to ${person.first}',
                    small: true,
                    wide: false,
                    onTap: () {
                      give(context, person, room);
                      onGiven?.call();
                    },
                  ),
            rule: i < free.length - 1,
          ),
      ],
    );
  }
}
