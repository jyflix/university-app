import 'package:material_ui/material_ui.dart';

import '../campus/library.dart';
import '../campus/store.dart';
import '../campus/university.dart';
import '../design/hues.dart';
import '../design/theme.dart';
import '../design/type.dart';
import '../fmt.dart';
import 'slip.dart';
import 'stamps.dart';

/// The mint slip pasted inside a library book, with every due date stamped on
/// it.
class LoanSlip extends StatelessWidget {
  const LoanSlip(this.loan, {super.key, this.showName = false, this.lift = 1});
  final Loan loan;
  final bool showName;
  final double lift;

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final book = context.campus.library.book(loan.bookId);
    final who = context.campus.people.byId(loan.personId);
    final late = loan.daysLate(now);
    return Slip(
      paper: Paper.mint,
      lift: lift,
      lines: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SlipHead(title: 'Date due', number: book.shelf, issuer: University.library),
          const SizedBox(height: 12),
          Text(book.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: T.lead.weight(700)),
          Text(
            showName ? (loan.out ? 'With ${who.name}' : '${who.name} had it') : book.author,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: T.small.tint(Hues.slipInkSoft),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 14,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              // The dates from before each renewal, pale and small.
              for (var i = loan.renewals; i > 0; i--)
                Opacity(
                  opacity: .5,
                  child: RubberStamp(
                    Fmt.dayMonth(dayPlus(loan.dueAt, -LibraryStore.loanDays * i)).toUpperCase(),
                    size: 15,
                    angle: i.isEven ? .04 : -.05,
                  ),
                ),
              Stamped(
                key: const ValueKey('due'),
                down: true,
                says: loan.renewals,
                newest: loan.out,
                at: Alignment.centerLeft,
                stamp: RubberStamp(
                  Fmt.dayMonth(loan.dueAt).toUpperCase(),
                  size: 20,
                  angle: -.05,
                  color: late > 0 && loan.out ? Hues.stampRed : Hues.stampInk,
                ),
                child: const SizedBox(width: 92, height: 38),
              ),
              Stamped(
                key: const ValueKey('back'),
                down: !loan.out,
                at: Alignment.centerLeft,
                stamp: const RubberStamp('RETURNED', size: 20, angle: .04),
                child: SizedBox(width: loan.out ? 0 : 124, height: 38),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            loanLine(loan, now),
            style: T.small
                .weight(600)
                .tint(late > 0 && loan.out ? Hues.stampRed : Hues.slipInkSoft),
          ),
        ],
      ),
    );
  }
}

/// One line on where a loan stands.
String loanLine(Loan l, DateTime now) {
  if (!l.out) {
    return 'Back on the shelf since ${Fmt.dayMonth(l.returnedAt!)}${l.fine(now) == 0 ? '' : ', fine of ${Fmt.rupees(l.fine(now))} ${l.finePaid ? 'paid' : 'open'}'}';
  }
  final late = l.daysLate(now);
  if (late > 0) return '${Fmt.plural(late, 'day')} late, fine so far ${Fmt.rupees(l.fine(now))}';
  final left = daysBetween(now, l.dueAt);
  return 'Due back ${left < 2 ? Fmt.dayIn(l.dueAt, now) : 'in $left days'}';
}
