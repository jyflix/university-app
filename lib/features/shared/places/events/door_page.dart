import '../../../../core/core.dart';
import '../../requests/others/held_slip.dart';

/// The door of an event, for whoever checks the tickets. People hold theirs up
/// one after the other. The stub comes off, and they are in.
class DoorPage extends StatefulWidget {
  const DoorPage(this.id, {super.key});
  final String id;

  @override
  State<DoorPage> createState() => _DoorPageState();
}

class _DoorPageState extends State<DoorPage> {
  /// Whose stub is coming off right now.
  String? _tearing;

  void _torn(CampusEvent e, Person who) {
    if (!mounted) return;
    context.campus.board.admit(e.id, who.id);
    setState(() => _tearing = null);
    say(context, '${who.first} is in', icon: Icons.confirmation_number_rounded, paper: Paper.lilac);
  }

  @override
  Widget build(BuildContext context) {
    final e = context.watch<BoardStore>().events.where((e) => e.id == widget.id).firstOrNull;
    if (e == null) {
      return const GonePage(
        title: 'At the door',
        line: 'This event is no longer planned.',
        action: 'See what is on',
        link: AppLink(LinkKind.event),
      );
    }
    final h = context.hues;
    final now = context.watchNow();
    final people = context.campus.people;
    final next = [
      for (final id in e.going)
        if (!e.inside.contains(id)) ?people.find(id),
    ].firstOrNull;
    final inside = [for (final id in e.inside) ?people.find(id)];
    return CampusPage(
      title: 'At the door',
      lead:
          '${e.title}, ${e.place}. ${e.start.isAfter(now) ? 'Starts ${Fmt.at(e.start, now)}.' : 'It has begun.'}',
      footer: next == null
          ? null
          : CampusButton(
              'Tear off the stub',
              icon: Icons.content_cut_rounded,
              onTap: _tearing != null
                  ? null
                  : () {
                      Buzz.thud(context);
                      setState(() => _tearing = next.id);
                    },
            ),
      children: [
        const SizedBox(height: 6),
        // From the bottom up, so that the stub falls in front of what is below.
        Column(
          verticalDirection: VerticalDirection.up,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, p) in inside.indexed.toList().reversed)
              CampusRow(
                leading: FaceAvatar.of(p),
                title: p.name,
                sub: p.title,
                rule: i < inside.length - 1,
                onTap: () => context.showPerson(p),
              ),
            if (inside.isNotEmpty) const SectionHead('Inside'),
            Row(
              children: [
                RollingNumber(e.inside.length, style: T.figureLarge),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'of ${e.going.length} ${e.going.length == 1 ? 'is' : 'are'} in.${e.others == 0 ? '' : ' The other ${e.others} have paper tickets.'}',
                    style: T.body.tint(h.inkSoft),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 26),
            Swap(
              alignment: Alignment.topCenter,
              child: next == null
                  ? EmptyState(
                      key: const ValueKey('none'),
                      compact: true,
                      title: e.inside.isEmpty ? 'Nobody with a ticket yet' : 'Everyone is in',
                      line: 'Whoever takes a ticket on their phone turns up here.',
                    )
                  : HeldSlip(
                      key: ValueKey(next.id),
                      face: next.face,
                      name: next.name,
                      wall: const Color(0xFFD9EBCB),
                      child: _Ticket(
                        e,
                        next,
                        torn: _tearing == next.id,
                        onTorn: () => _torn(e, next),
                      ),
                    ),
            ),
          ],
        ),
      ],
    );
  }
}

/// The ticket as it is held up: what it is for, and the stub with the code.
class _Ticket extends StatelessWidget {
  const _Ticket(this.event, this.who, {required this.torn, required this.onTorn});
  final CampusEvent event;
  final Person who;
  final bool torn;
  final VoidCallback onTorn;

  @override
  Widget build(BuildContext context) => TearSlip(
    paper: Paper.lilac,
    top: SlipEdge.cut,
    torn: torn,
    onTorn: onTorn,
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(event.title, style: T.title.tint(Hues.slipInk)),
        const SizedBox(height: 10),
        SlipField('Admit', who.name, strong: true),
      ],
    ),
    stub: Row(
      children: [
        CodeSquare('GU-EV-${event.id}-${who.id}', size: 76),
        const SizedBox(width: 16),
        Expanded(
          child: Text(
            Fmt.dayTime(event.start, context.watchNow()),
            style: T.printed.tint(Hues.slipInk),
          ),
        ),
      ],
    ),
  );
}
