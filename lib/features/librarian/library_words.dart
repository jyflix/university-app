import '../../core/core.dart';
import 'scene/desk_job.dart';

/// Enough of a long title to know the book by.
String shortTitle(String title, [int room = 34]) {
  if (title.length <= room) return title;
  final cut = title.substring(0, room - 2);
  return '${cut.substring(0, cut.lastIndexOf(' '))}…';
}

/// `CS-2A`, or what somebody on the staff does.
String readerLine(Campus campus, Person p) {
  final books = campus.library.openLoansOf(p.id).length;
  final late = campus.library.openLoansOf(p.id).where((l) => l.daysLate(campus.clock.now) > 0).length;
  return '${p.section ?? p.title.split(',').first}. ${books == 0 ? 'No books at home' : '${Fmt.plural(books, 'book')} at home${late > 0 ? ', $late late' : ''}'}';
}

/// When the reader of [l] was last told that it is late. Null if never.
DateTime? remindedAt(InboxStore inbox, Loan l) {
  final link = AppLink(LinkKind.loan, l.id);
  for (final i in inbox.of(l.personId)) {
    if (i.link == link && i.at.isAfter(l.dueAt.add(const Duration(days: 1)))) return i.at;
  }
  return null;
}

/// `15 days at ₹2 a day is ₹30`
String fineLine(Loan l, DateTime now) => '${Fmt.plural(l.daysLate(now), 'day')} at ${Fmt.rupees(LibraryStore.finePerDay)} a day is ${Fmt.rupees(l.fine(now))}';

bool canRenew(LibraryStore library, Loan l, DateTime now) => l.out && l.renewals < LibraryStore.maxRenewals && l.daysLate(now) == 0 && !library.holds.any((h) => h.bookId == l.bookId);

/// Why a loan can or cannot run on, said to the librarian.
String renewLine(Campus campus, Loan l, DateTime now) {
  final waiting = [for (final h in campus.library.holds) if (h.bookId == l.bookId) campus.people.byId(h.personId)];
  if (l.daysLate(now) > 0) return 'A late book cannot be renewed. It has to come back first.';
  if (waiting.isNotEmpty) return '${waiting.first.first} is waiting for this book, so it cannot be renewed.';
  return switch (LibraryStore.maxRenewals - l.renewals) {
    0 => 'Renewed twice, which is as far as it goes.',
    1 => 'It can be renewed once more, for two weeks.',
    _ => 'It can be renewed twice, two weeks each time.',
  };
}

/// Where one reservation stands.
String holdLine(Campus campus, Hold h) {
  final library = campus.library;
  if (holdReady(library, h)) return 'Kept at the desk until tomorrow';
  final back = library.openLoans.where((l) => l.bookId == h.bookId).firstOrNull;
  if (back == null) return 'Waiting for a copy';
  final late = back.daysLate(campus.clock.now) > 0;
  return late ? 'Waits for ${campus.people.byId(back.personId).first}, who is late' : 'Next copy due ${Fmt.dayMonth(back.dueAt)}';
}
