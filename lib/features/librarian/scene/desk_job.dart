import '../../../core/core.dart';

/// What the person at the desk is there for: a [LendJob] or a [BackJob].
@immutable
sealed class DeskJob {
  const DeskJob(this.who, this.book);
  final Person? who;
  final Book? book;

  /// Whether nothing is missing, so that it can be done now.
  bool get ready => who != null && book != null;

  @override
  bool operator ==(Object other) =>
      other is DeskJob &&
      other.runtimeType == runtimeType &&
      other.who?.id == who?.id &&
      other.book?.id == book?.id &&
      other.ready == ready;

  @override
  int get hashCode => Object.hash(runtimeType, who?.id, book?.id, ready);
}

/// They take [book] home. Either half may still be missing while it is chosen.
final class LendJob extends DeskJob {
  const LendJob(super.who, super.book, {this.allowed = true});

  /// Whether the rules let them have it. See [whyNot].
  final bool allowed;

  @override
  bool get ready => allowed && super.ready;
}

/// They bring a book back.
final class BackJob extends DeskJob {
  const BackJob(this.loan, Person super.who, Book super.book);
  final Loan loan;
}

/// Everyone at the desk: first the people whose reserved book can be handed
/// over, then those whose book is due today or tomorrow. Nobody stands there
/// twice.
List<DeskJob> deskQueue(Campus campus, DateTime now) {
  final library = campus.library;
  final seen = <String>{};
  return [
    for (final h in library.holds)
      if (library.kept(h) && seen.add(h.personId))
        LendJob(campus.people.byId(h.personId), library.book(h.bookId)),
    for (final l in library.openLoans)
      if (daysLeft(l, now) case 0 || 1 when seen.add(l.personId))
        BackJob(l, campus.people.byId(l.personId), library.book(l.bookId)),
  ];
}

/// Whole days until [l] is due. Negative once it is late.
int daysLeft(Loan l, DateTime now) => daysBetween(now, l.dueAt);

/// Why [book] cannot go to [who] now, and what to do instead. Null when it can.
String? whyNot(Campus campus, Person? who, Book book) {
  final library = campus.library;
  if (who != null && !who.active) {
    return '${who.first}’s card is paused. The registrar can open it again.';
  }
  if (who != null && library.openLoansOf(who.id).any((l) => l.bookId == book.id)) {
    return '${who.first} has a copy already.';
  }
  final free = library.available(book.id);
  if (free <= 0) {
    final back = library.openLoans.where((l) => l.bookId == book.id).firstOrNull;
    return 'Every copy is out${back == null ? '' : '. The next one is due ${Fmt.dayMonth(back.dueAt)}'}.';
  }
  final kept = [
    for (final h in library.holds)
      if (h.bookId == book.id && h.personId != who?.id) h,
  ];
  if (kept.length >= free) {
    return '${free == 1 ? 'The last copy is' : 'The last $free copies are'} kept for ${kept.take(2).map((h) => campus.people.byId(h.personId).first).join(' and ')}.';
  }
  return null;
}
