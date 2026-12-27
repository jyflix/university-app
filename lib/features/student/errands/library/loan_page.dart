import '../../../../core/core.dart';
import 'book_page.dart';

/// One sentence that says how often [l] can still be renewed, or why it cannot.
String renewLine(LibraryStore library, Loan l, DateTime now) {
  final left = LibraryStore.maxRenewals - l.renewals;
  if (l.daysLate(now) > 0) return 'A late book cannot be renewed. Bring it to the desk.';
  if (library.holds.any((h) => h.bookId == l.bookId)) {
    return 'Someone is waiting for this book, so it cannot be renewed.';
  }
  return switch (left) {
    0 => 'Renewed twice, which is as far as it goes.',
    1 => 'You can renew it once more.',
    2 => 'You can renew it twice, for two weeks each time.',
    _ => 'You can renew it $left times, for two weeks each time.',
  };
}

/// The page of one loan: the slip with its due dates, a button to renew it while
/// that is possible, and the fine when the book is or was late.
class LoanPage extends StatefulWidget {
  const LoanPage(this.id, {super.key});
  final String id;

  @override
  State<LoanPage> createState() => _LoanPageState();
}

class _LoanPageState extends State<LoanPage> {
  /// Whether the new date is just being stamped. A second tap meanwhile is a
  /// slip of the finger and must not renew the book twice.
  bool _stamping = false;

  static String _title(Loan l, DateTime now) {
    if (!l.out) return 'Back on the shelf';
    if (l.daysLate(now) > 0) return 'This one is late';
    return 'Due ${Fmt.onDay(l.dueAt, now)}';
  }

  Future<void> _renew() async {
    if (_stamping) return;
    _stamping = true;
    context.campus.library.renew(widget.id);
    await Future<void>.delayed(Moves.settle);
    _stamping = false;
  }

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final library = context.watch<LibraryStore>();
    if (!context.campus.has(AppLink(LinkKind.loan, widget.id))) {
      return const GonePage(
        title: 'Loan',
        line: 'This slip is no longer in the drawer.',
        action: 'See the library',
        link: AppLink(LinkKind.loan),
      );
    }
    final now = context.watchNow();
    final loan = library.loan(widget.id);
    final book = library.book(loan.bookId);
    final late = loan.daysLate(now);
    final renewable = library.canRenew(loan);
    final until = dayPlus(loan.dueAt, LibraryStore.loanDays);
    return CampusPage(
      title: _title(loan, now),
      footer: renewable
          ? CampusButton(
              'Renew until ${Fmt.dayMonth(until)}',
              icon: Icons.event_repeat_rounded,
              onTap: _renew,
            )
          : null,
      children: [
        const SizedBox(height: 6),
        SlipHero(id: '${LinkKind.loan}-${loan.id}', child: LoanSlip(loan)),
        const SizedBox(height: 22),
        if (loan.out) ...[
          Text(
            late > 0 ? 'The fine is ${Fmt.rupees(loan.fine(now))} so far' : 'Renewing',
            style: T.heading,
          ),
          const SizedBox(height: 5),
          Swap(
            child: Text(
              renewLine(library, loan, now),
              key: ValueKey(renewLine(library, loan, now)),
              style: T.body.size(16.5),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            late > 0
                ? 'It grows by ${Fmt.rupees(LibraryStore.finePerDay)} each day until the book is back.'
                : 'A late book costs ${Fmt.rupees(LibraryStore.finePerDay)} a day.',
            style: T.body.tint(h.inkSoft),
          ),
          const SizedBox(height: 20),
          Handoff(
            to: Role.librarian,
            doing: 'to take it back',
            link: AppLink(LinkKind.loan, loan.id),
          ),
        ] else ...[
          Text(
            'You had it for ${Fmt.plural(daysBetween(loan.issuedAt, loan.returnedAt!), 'day')}.${loan.finePaid ? ' The fine of ${Fmt.rupees(loan.fine(now))} is paid.' : ''}',
            style: T.body.size(16.5),
          ),
          Resize(child: library.owes(loan) ? _Fine(loan) : const SizedBox(width: double.infinity)),
        ],
        const SizedBox(height: 14),
        Builder(
          builder: (row) => CampusButton(
            'Look at the book',
            icon: Icons.auto_stories_rounded,
            tone: Tone.quiet,
            onTap: () => Navigator.of(row).push(BookRoute.over(row, book)),
          ),
        ),
      ],
    );
  }
}

/// The open fine of a book that came back late. It can be paid from the wallet
/// or at the desk.
class _Fine extends StatelessWidget {
  const _Fine(this.loan);
  final Loan loan;

  @override
  Widget build(BuildContext context) {
    final fine = loan.fine(context.watchNow());
    final short = context.watch<WalletStore>().refusal(loan.personId, fine);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 20),
        Text('The fine of ${Fmt.rupees(fine)} is still open', style: T.heading),
        const SizedBox(height: 5),
        Text(
          short ?? 'Pay it from your wallet, or at the desk.',
          style: T.body.tint(context.hues.inkSoft),
        ),
        const SizedBox(height: 14),
        CampusButton(
          'Pay ${Fmt.rupees(fine)} from your wallet',
          icon: Icons.account_balance_wallet_rounded,
          onTap: short != null
              ? null
              : () {
                  Buzz.thud(context);
                  context.campus.library.payFine(loan.id);
                },
        ),
        const SizedBox(height: 14),
        Handoff(
          to: Role.librarian,
          doing: 'to take the ${Fmt.rupees(fine)}',
          link: AppLink(LinkKind.loan, loan.id),
        ),
      ],
    );
  }
}
