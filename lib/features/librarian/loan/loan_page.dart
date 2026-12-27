import 'dart:async';

import '../../../core/core.dart';
import '../back/take_back_page.dart';
import '../library_words.dart';
import '../shelves/book_page.dart';

/// One loan from the librarian's side: the mint slip, who has the book, and
/// every stamp it has had.
class LoanPage extends StatelessWidget {
  const LoanPage(this.id, {super.key});
  final String id;

  static String _title(Loan l, DateTime now) {
    if (!l.out) return 'Back on the shelf';
    final late = l.daysLate(now);
    return late > 0 ? '${Fmt.plural(late, 'day')} late' : 'Due ${Fmt.onDay(l.dueAt, now)}';
  }

  void _renew(BuildContext context) {
    final library = context.campus.library;
    if (!library.renew(id, atDesk: true)) return;
    Buzz.thud(context);
    say(
      context,
      'Renewed until ${Fmt.dayMonth(library.loan(id).dueAt)}',
      icon: Icons.event_repeat_rounded,
      paper: Paper.mint,
    );
  }

  /// Marks the fine as paid, when it was left open as the book came back.
  void _settle(BuildContext context, Loan l) {
    context.campus.library.settleFine(l.id);
    Buzz.tap(context);
  }

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final campus = context.campus;
    final library = context.watch<LibraryStore>();
    final now = context.watchNow();
    if (!campus.has(AppLink(LinkKind.loan, id))) {
      return const GonePage(
        title: 'Loan',
        line: 'This slip is no longer in the drawer.',
        action: 'Go to the desk',
        link: AppLink(LinkKind.loan),
      );
    }
    final l = library.loan(id);
    final who = campus.people.byId(l.personId);
    final book = library.book(l.bookId);
    final late = l.daysLate(now) > 0;
    final today = l.remindedToday(now);
    final renewable = library.canRenew(l);
    final open = library.owes(l);
    return CampusPage(
      title: _title(l, now),
      footer: l.out
          ? CampusButton(
              'Take it back',
              icon: Icons.move_to_inbox_rounded,
              onTap: () => unawaited(context.push(TakeBackPage(loan: l))),
            )
          : null,
      children: [
        const SizedBox(height: 6),
        SlipHero(id: '${LinkKind.loan}-$id', child: LoanSlip(l, showName: true)),
        const SizedBox(height: 14),
        CampusRow(
          leading: FaceAvatar.of(who),
          title: who.name,
          sub: readerLine(campus, who),
          rule: false,
          onTap: () => context.showPerson(who),
          trailing: RoundButton(
            Icons.chat_bubble_outline_rounded,
            label: 'Write to ${who.first}',
            onTap: () => context.writeTo(who),
          ),
        ),
        if (l.out) ...[
          const SizedBox(height: 10),
          Text(
            late
                ? '${fineLine(l, now)}, and it grows until the book is back.'
                : renewLine(campus, l, now),
            style: T.body.size(16.5),
          ),
          const SizedBox(height: 14),
          if (late)
            CampusButton(
              today ? 'Reminded today' : 'Remind ${who.first}',
              icon: today ? Icons.check_rounded : Icons.notifications_active_rounded,
              tone: Tone.quiet,
              onTap: today ? null : () => library.remind(id),
            )
          else if (renewable)
            CampusButton(
              'Renew for ${who.first}',
              icon: Icons.event_repeat_rounded,
              tone: Tone.quiet,
              onTap: () => _renew(context),
            ),
        ] else if (open) ...[
          const SizedBox(height: 10),
          Text('The fine of ${Fmt.rupees(l.fine(now))} is still open.', style: T.body.size(16.5)),
          const SizedBox(height: 14),
          CampusButton(
            'Take ${Fmt.rupees(l.fine(now))}',
            icon: Icons.payments_rounded,
            onTap: () => _settle(context, l),
          ),
        ],
        const SectionHead('On this slip'),
        Trail([
          TrailStep('Lent', sub: Fmt.date(l.issuedAt), done: true, icon: Icons.approval_rounded),
          for (var i = 1; i <= l.renewals; i++)
            TrailStep(
              i == 1 ? 'Renewed' : 'Renewed again',
              sub: 'Until ${Fmt.date(dayPlus(l.dueAt, -LibraryStore.loanDays * (l.renewals - i)))}',
              done: true,
              icon: Icons.event_repeat_rounded,
            ),
          if (l.remindedAt case final at?)
            TrailStep(
              'Reminded',
              sub: Fmt.dayTime(at, now),
              done: true,
              icon: Icons.notifications_active_rounded,
            ),
          TrailStep(
            l.out ? 'Comes back' : 'Came back',
            sub: l.out
                ? (late ? 'Was due ${Fmt.date(l.dueAt)}' : 'Due ${Fmt.date(l.dueAt)}')
                : Fmt.date(l.returnedAt!),
            done: !l.out,
            icon: Icons.move_to_inbox_rounded,
          ),
          if (!l.out && l.fine(now) > 0)
            TrailStep(
              'Fine',
              sub: l.finePaid
                  ? '${Fmt.rupees(l.fine(now))}, paid'
                  : '${Fmt.rupees(l.fine(now))}, not paid yet',
              done: l.finePaid,
              icon: Icons.payments_rounded,
            ),
        ]),
        const SizedBox(height: 18),
        CampusRow(
          leading: BookThumb(book, height: 54),
          title: book.title,
          sub: '${book.shelf}, ${library.available(book.id)} of ${book.copies} in',
          onTap: () => unawaited(context.push(BookPage(book.id))),
          rule: false,
        ),
        if ((l.out || open) && Cast.byRole.containsValue(who.id)) ...[
          const SizedBox(height: 14),
          Handoff(
            to: who.role,
            doing: open ? 'to pay it' : (late ? 'to bring it back' : 'to see it'),
            link: AppLink(LinkKind.loan, id),
          ),
        ],
        const SizedBox(height: 6),
        if (!l.out && !open)
          Text(
            '${who.first} had it for ${Fmt.plural(daysBetween(l.issuedAt, l.returnedAt!), 'day')}.',
            style: T.small.tint(h.inkSoft),
          ),
      ],
    );
  }
}
