import 'dart:async';

import '../../../core/core.dart';

/// Every book that should have been back, worst first. A reminder stamps the
/// slip, so nobody is told twice on one day.
class LateBooks extends StatefulWidget {
  const LateBooks({super.key});

  @override
  State<LateBooks> createState() => _LateBooksState();
}

class _LateBooksState extends State<LateBooks> {
  static const _few = 4;
  bool _all = false;
  bool _sending = false;

  /// Reminds one reader after the other, so that the stamps land down the list.
  Future<void> _remindAll(List<Loan> loans) async {
    setState(() => _sending = true);
    for (final l in loans) {
      context.campus.library.remind(l.id);
      if (!context.calm) await Future<void>.delayed(const Duration(milliseconds: 240));
      if (!mounted) return;
    }
    setState(() => _sending = false);
    say(
      context,
      'Reminded ${Fmt.plural(loans.length, 'reader')}',
      icon: Icons.notifications_active_rounded,
      paper: Paper.mint,
    );
  }

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryStore>();
    final now = context.watchNow();
    final late = library.overdue;
    if (late.isEmpty) return const SizedBox.shrink();
    final open = [
      for (final l in late)
        if (!l.remindedToday(now)) l,
    ];
    final shown = _all ? late : late.take(_few).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHead(
          '${Fmt.plural(late.length, 'book')} late',
          action: open.length > 1 && !_sending ? 'Remind all ${open.length}' : null,
          onAction: () => unawaited(_remindAll(open)),
        ),
        for (final l in shown)
          Padding(
            key: ValueKey(l.id),
            padding: const EdgeInsets.only(bottom: 12),
            child: Press(
              onTap: () => context.openLink(AppLink(LinkKind.loan, l.id)),
              give: .98,
              child: SlipHero(
                id: '${LinkKind.loan}-${l.id}',
                child: _LateSlip(l, told: l.remindedToday(now)),
              ),
            ),
          ),
        if (late.length > _few)
          CampusButton(
            _all ? 'Show the worst $_few' : 'Show all ${late.length}',
            small: true,
            tone: Tone.ghost,
            onTap: () => setState(() => _all = !_all),
          ),
      ],
    );
  }
}

class _LateSlip extends StatelessWidget {
  const _LateSlip(this.loan, {required this.told});
  final Loan loan;

  /// Whether the reader has been reminded today.
  final bool told;

  @override
  Widget build(BuildContext context) {
    final campus = context.campus;
    final now = context.watchNow();
    final who = campus.people.byId(loan.personId);
    return Stamped(
      down: told,
      at: const Alignment(.94, .1),
      stamp: const RubberStamp('REMINDED', size: 15, angle: -.12),
      child: Slip(
        paper: Paper.mint,
        lift: .7,
        padding: const EdgeInsets.fromLTRB(16, 13, 8, 14),
        child: Row(
          children: [
            SizedBox(
              width: 46,
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.1,
                child: Column(
                  children: [
                    Text(
                      '${loan.daysLate(now)}',
                      style: T.figureLarge.size(34).tint(Hues.stampRed),
                    ),
                    Text(
                      loan.daysLate(now) == 1 ? 'day' : 'days',
                      style: T.tiny.weight(620).tint(Hues.stampRed),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    campus.library.book(loan.bookId).title,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: T.lead.weight(700),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${who.name}, ${Fmt.rupees(loan.fine(now))} so far',
                    style: T.small.weight(560).tint(Hues.slipInkSoft),
                  ),
                ],
              ),
            ),
            if (told)
              const SizedBox(width: 92, height: 48)
            else
              RoundButton(
                Icons.notifications_active_outlined,
                label: 'Remind ${who.first}',
                fill: Colors.transparent,
                ink: Hues.slipInk,
                size: 48,
                onTap: () => campus.library.remind(loan.id),
              ),
          ],
        ),
      ),
    );
  }
}
