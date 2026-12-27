import '../../../core/core.dart';
import 'away_strip.dart';

/// The outpass book: slips to stamp on top, then who is away when, then every
/// other slip.
class SlipsPage extends StatefulWidget {
  const SlipsPage({super.key});

  @override
  State<SlipsPage> createState() => _SlipsPageState();
}

/// The parts of the book, to show only one of them.
enum _Part {
  unsigned('Not signed yet'),
  stamped('Stamped'),
  out('Out'),
  back('Back'),
  declined('Declined');

  const _Part(this.label);
  final String label;

  static _Part? of(PassStatus s) => switch (s) {
    PassStatus.requested => unsigned,
    PassStatus.approved => stamped,
    PassStatus.out => out,
    PassStatus.returned => back,
    PassStatus.declined => declined,
    _ => null,
  };
}

class _SlipsPageState extends State<SlipsPage> {
  _Part? _part;
  bool _all = false;
  static const _few = 8;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<OutpassStore>();
    final now = context.watchNow();
    final desk = store.toStamp;
    final book =
        [
          for (final p in store.all)
            if (_Part.of(p.status) != null &&
                !desk.contains(p) &&
                (_part == null || _Part.of(p.status) == _part))
              p,
        ]..sort(
          (a, b) => _weight(a, now) != _weight(b, now)
              ? _weight(a, now) - _weight(b, now)
              : b.leaveAt.compareTo(a.leaveAt),
        );
    final parts = {for (final p in store.all) ?_Part.of(p.status)};
    return CampusPage(
      title: 'Slips',
      lead: desk.isEmpty
          ? 'Nothing waits for your stamp.'
          : '${desk.length == 1 ? 'One waits' : '${desk.length} wait'} for your stamp.',
      children: [
        if (desk.isNotEmpty)
          SlipPile(
            title: 'To stamp',
            top: 6,
            slips: [
              for (final p in desk)
                Press(
                  key: ValueKey(p.id),
                  onTap: () => context.openLink(AppLink(LinkKind.outpass, p.id)),
                  give: .98,
                  child: SlipHero(
                    id: '${LinkKind.outpass}-${p.id}',
                    child: OutpassSlip(p, compact: true),
                  ),
                ),
            ],
          ),
        const AwayStrip(),
        if (parts.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 30),
            child: EmptyState(
              title: 'An empty book',
              line: 'When someone asks to go out and a guardian has signed, the slip lands here.',
            ),
          ),
        if (parts.isNotEmpty) ...[const SectionHead('The book'), const SizedBox(height: 4)],
        if (parts.isNotEmpty)
          ChoiceWrap<_Part?>(
            scroll: true,
            options: {
              null: 'All',
              for (final p in _Part.values)
                if (parts.contains(p)) p: p.label,
            },
            isOn: (p) => p == _part,
            onTap: (p) => setState(() => (_part = p, _all = false)),
          ),
        const SizedBox(height: 6),
        for (final p in _all ? book : book.take(_few)) _BookRow(p, key: ValueKey(p.id)),
        if (!_all && book.length > _few)
          CampusButton(
            'Show all ${book.length}',
            tone: Tone.ghost,
            onTap: () => setState(() => _all = true),
          ),
      ],
    );
  }

  /// The place of a pass in the list, the lowest first: late, out, not signed
  /// yet, stamped, and then what is over.
  static int _weight(Outpass p, DateTime now) => switch (p.status) {
    PassStatus.out => p.lateAt(now) ? 0 : 1,
    PassStatus.requested => 2,
    PassStatus.approved => 3,
    _ => 4,
  };
}

class _BookRow extends StatelessWidget {
  const _BookRow(this.pass, {super.key});
  final Outpass pass;

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final who = context.campus.people.byId(pass.studentId);
    final late = pass.lateAt(now);
    return CampusRow(
      leading: FaceAvatar.of(
        who,
        size: 44,
        ring: late && pass.status == PassStatus.out ? context.hues.warn : null,
      ),
      title: '${who.name}, ${who.room ?? 'day scholar'}',
      sub: '${pass.destination}\n${_state(now)}',
      subLines: 3,
      faint: pass.status == PassStatus.declined,
      trailing: Icon(Icons.chevron_right_rounded, color: context.hues.inkFaint),
      onTap: () => context.openLink(AppLink(LinkKind.outpass, pass.id)),
    );
  }

  String _state(DateTime now) => switch (pass.status) {
    _ when pass.overAt(now) => outpassLine(pass, now),
    PassStatus.requested => 'Waiting for a guardian to sign',
    PassStatus.approved => 'Stamped, leaves ${Fmt.dayTimeIn(pass.leaveAt, now)}',
    PassStatus.out =>
      pass.lateAt(now)
          ? '${Fmt.span(now.difference(pass.backBy))} late'
          : 'Out, back ${Fmt.by(pass.backBy, now)}',
    PassStatus.returned =>
      'Back ${Fmt.dayTimeIn(pass.inAt!, now)}${pass.lateAt(now) ? ', late' : ''}',
    PassStatus.declined => 'Declined${pass.declineReason == null ? '' : '. ${pass.declineReason}'}',
    _ => '',
  };
}
