import '../../../core/core.dart';

const _title = 'The day is closed';

/// Closes the day. The registrar gets the roll, and his copy is the record of
/// it: a day has no card of its own.
void closeDay(Campus campus, Person by) {
  final now = campus.clock.now;
  final paid = [for (final i in campus.finance.paid) if (sameDay(i.paidAt!, now)) i];
  final sum = paid.fold(0, (s, i) => s + i.amount);
  campus.inbox.sendRole(
    Role.admin,
    title: _title,
    body: '${paid.isEmpty ? 'No payments today.' : '${Fmt.rupees(sum)} from ${Fmt.plural(paid.length, 'payment')}.'} ${by.name} signed the roll.',
    glyph: InboxGlyph.money,
    link: const AppLink(LinkKind.invoice),
  );
}

/// When today's rolls were signed, the latest first.
List<DateTime> rollsOf(Campus campus, DateTime now) => [for (final i in campus.inbox.of(Cast.admin)) if (i.title == _title && sameDay(i.at, now) && !i.at.isAfter(now)) i.at];

/// When today was closed. Null as soon as more money has come in.
DateTime? closedAt(Campus campus, DateTime now) {
  final last = rollsOf(campus, now).firstOrNull;
  return last == null || campus.finance.paid.any((i) => i.paidAt!.isAfter(last)) ? null : last;
}
