import '../fmt.dart';
import 'inbox.dart';
import 'link.dart';
import 'people.dart';
import 'store.dart';

class Book {
  Book(this.id, this.title, this.author, this.shelf, this.copies, {required this.tone, required this.height, required this.thick, this.about = ''});
  final String id;
  final String title;
  final String author;

  /// Shelf mark, for example `CS 12`.
  final String shelf;
  final String about;
  int copies;

  /// How the spine is drawn: colour index, height and thickness from 0 to 1.
  final int tone;
  final double height;
  final double thick;

  /// The letters of the shelf it stands on: `CS`.
  String get section => shelf.split(' ').first.toUpperCase();
}

/// The mint due slip.
class Loan {
  Loan({required this.id, required this.bookId, required this.personId, required this.issuedAt, required this.dueAt, this.returnedAt, this.renewals = 0, this.finePaid = false});
  final String id;
  final String bookId;
  final String personId;
  final DateTime issuedAt;
  DateTime dueAt;
  DateTime? returnedAt;
  int renewals;
  bool finePaid;

  bool get out => returnedAt == null;

  int daysLate(DateTime now) {
    final end = dateOnly(returnedAt ?? now);
    final late = end.difference(dateOnly(dueAt)).inDays;
    return late > 0 ? late : 0;
  }

  int fine(DateTime now) => daysLate(now) * LibraryStore.finePerDay;
}

class Hold {
  Hold(this.bookId, this.personId, this.at);
  final String bookId;
  final String personId;
  final DateTime at;
}

class LibraryStore extends CampusStore {
  @override
  String get key => 'library';

  static const finePerDay = 2;
  static const loanDays = 14;
  static const maxRenewals = 2;

  /// What the letters on a shelf stand for.
  static String sectionName(String code) => switch (code) {
        'CS' => 'Computer science',
        'MA' => 'Mathematics',
        'HS' => 'People and history',
        'LT' => 'Literature',
        'BG' => 'Biography',
        'DS' => 'Design',
        _ => code,
      };

  /// The reading room has six rows of eight seats.
  static const seatRows = 6;
  static const seatsPerRow = 8;

  final List<Book> books = [];
  final List<Loan> loans = [];
  final List<Hold> holds = [];

  /// Seat number to person id. An empty string is a guest.
  final Map<int, String> seats = {};

  Book book(String id) => books.firstWhere((b) => b.id == id);
  Loan loan(String id) => loans.firstWhere((l) => l.id == id);
  List<Loan> of(String personId) => [for (final l in loans) if (l.personId == personId) l];
  List<Loan> openLoansOf(String personId) => [for (final l in of(personId)) if (l.out) l];
  List<Loan> get openLoans => [for (final l in loans) if (l.out) l]..sort((a, b) => a.dueAt.compareTo(b.dueAt));
  List<Loan> get overdue => [for (final l in openLoans) if (l.daysLate(now) > 0) l];
  int available(String bookId) => book(bookId).copies - loans.where((l) => l.bookId == bookId && l.out).length;
  bool held(String bookId, String personId) => holds.any((h) => h.bookId == bookId && h.personId == personId);
  int get seatsTaken => seats.length;
  int get seatsTotal => seatRows * seatsPerRow;
  int? seatOf(String personId) {
    for (final e in seats.entries) {
      if (e.value == personId) return e.key;
    }
    return null;
  }

  List<Book> search(String q) {
    final s = q.trim().toLowerCase();
    if (s.isEmpty) return books;
    return [for (final b in books) if (b.title.toLowerCase().contains(s) || b.author.toLowerCase().contains(s) || b.shelf.toLowerCase().contains(s)) b];
  }

  Loan? issue(String bookId, String personId) {
    if (available(bookId) <= 0) return null;
    final l = Loan(id: campus.nextId('ln'), bookId: bookId, personId: personId, issuedAt: now, dueAt: dateOnly(now).add(const Duration(days: loanDays)));
    loans.insert(0, l);
    holds.removeWhere((h) => h.bookId == bookId && h.personId == personId);
    campus.inbox.send(
        to: personId,
        glyph: InboxGlyph.book,
        title: '${book(bookId).title} is yours for two weeks',
        body: 'Bring it back or renew it before the date on the slip.',
        link: AppLink(LinkKind.loan, l.id));
    commit();
    return l;
  }

  /// Takes a book back and tells the next person waiting for it. [finePaid]
  /// when a late reader settled up at the desk.
  void giveBack(String loanId, {bool finePaid = false}) {
    final l = loan(loanId)
      ..returnedAt = now
      ..finePaid = finePaid;
    Hold? next;
    for (final h in holds) {
      if (h.bookId == l.bookId) {
        next = h;
        break;
      }
    }
    if (next != null) {
      campus.inbox.send(
          to: next.personId,
          glyph: InboxGlyph.book,
          title: '${book(l.bookId).title} is back',
          body: 'It is kept for you at the desk until tomorrow.',
          link: const AppLink(LinkKind.loan));
    }
    commit();
  }

  /// A fine that was left open when the book came back.
  void settleFine(String loanId) {
    loan(loanId).finePaid = true;
    commit();
  }

  bool renew(String loanId) {
    final l = loan(loanId);
    if (l.renewals >= maxRenewals || l.daysLate(now) > 0 || holds.any((h) => h.bookId == l.bookId)) return false;
    l
      ..renewals += 1
      ..dueAt = l.dueAt.add(const Duration(days: loanDays));
    commit();
    return true;
  }

  /// Puts [personId] on the list for a book. The librarian hears about it,
  /// unless they wrote it down themselves at the desk.
  void reserve(String bookId, String personId, {bool atDesk = false}) {
    if (held(bookId, personId)) return;
    holds.add(Hold(bookId, personId, now));
    if (!atDesk) {
      campus.inbox.sendRole(Role.librarian,
          glyph: InboxGlyph.book,
          title: '${campus.people.byId(personId).name} reserved a book',
          body: book(bookId).title,
          link: const AppLink(LinkKind.loan));
    }
    commit();
  }

  void unreserve(String bookId, String personId) {
    holds.removeWhere((h) => h.bookId == bookId && h.personId == personId);
    commit();
  }

  void remind(String loanId) {
    final l = loan(loanId);
    campus.inbox.send(
        to: l.personId,
        glyph: InboxGlyph.book,
        title: '${book(l.bookId).title} is ${l.daysLate(now)} days late',
        body: 'The fine is ${Fmt.rupees(l.fine(now))} so far.',
        link: AppLink(LinkKind.loan, l.id));
    commit();
  }

  /// Puts a new book on the shelf, bound as it is asked for.
  Book addBook({required String title, required String author, required String shelf, required int copies, required int tone, required double height, required double thick}) {
    final b = Book(campus.nextId('bk'), title, author, shelf, copies, tone: tone, height: height, thick: thick);
    books.insert(0, b);
    commit();
    return b;
  }

  void sit(int seat, String personId) {
    seats
      ..removeWhere((_, who) => who == personId)
      ..[seat] = personId;
    commit();
  }

  void leaveSeat(String personId) {
    seats.removeWhere((_, who) => who == personId);
    commit();
  }

  /// Frees a seat whose reader has gone without a word.
  void freeSeat(int seat) {
    seats.remove(seat);
    commit();
  }

  static List<Book> _shelf() => [
        Book('b1', 'Introduction to Algorithms', 'Cormen, Leiserson, Rivest, Stein', 'CS 12', 6, tone: 0, height: .95, thick: .95, about: 'The thick one. Chapters 10 to 12 cover this semester.'),
        Book('b2', 'The C Programming Language', 'Kernighan and Ritchie', 'CS 04', 5, tone: 1, height: .74, thick: .32, about: 'Short, exact, and still the best place to start.'),
        Book('b3', 'Computer Organization and Design', 'Patterson and Hennessy', 'CS 21', 4, tone: 2, height: .92, thick: .74, about: 'Pipelines, caches and why your code is slow.'),
        Book('b4', 'Structure and Interpretation of Computer Programs', 'Abelson and Sussman', 'CS 02', 2, tone: 3, height: .88, thick: .56, about: 'Programs as thought. Do the exercises.'),
        Book('b5', 'A First Course in Probability', 'Sheldon Ross', 'MA 31', 4, tone: 4, height: .84, thick: .5, about: 'Worked examples for every idea in the course.'),
        Book('b6', 'Concrete Mathematics', 'Graham, Knuth, Patashnik', 'MA 08', 3, tone: 5, height: .86, thick: .58, about: 'Sums, recurrences and jokes in the margins.'),
        Book('b7', 'Poor Economics', 'Banerjee and Duflo', 'HS 17', 3, tone: 6, height: .72, thick: .42, about: 'Small experiments, large questions.'),
        Book('b8', 'The Argumentative Indian', 'Amartya Sen', 'HS 05', 2, tone: 7, height: .76, thick: .46, about: 'Essays on debate, history and identity.'),
        Book('b9', 'Malgudi Days', 'R. K. Narayan', 'LT 11', 3, tone: 0, height: .66, thick: .34, about: 'Thirty-two stories from one small town.'),
        Book('b10', 'The God of Small Things', 'Arundhati Roy', 'LT 14', 2, tone: 3, height: .7, thick: .4, about: 'A family, a river, one December.'),
        Book('b11', 'Operating System Concepts', 'Silberschatz, Galvin, Gagne', 'CS 25', 4, tone: 5, height: .94, thick: .82, about: 'Processes, memory and everything between.'),
        Book('b12', 'Wings of Fire', 'A. P. J. Abdul Kalam', 'BG 02', 5, tone: 4, height: .68, thick: .3, about: 'From Rameswaram to the launch pad.'),
        Book('b13', 'Discrete Mathematics and Its Applications', 'Kenneth Rosen', 'MA 12', 5, tone: 2, height: .93, thick: .8, about: 'Logic, graphs, counting. The course follows it closely.'),
        Book('b14', 'The Design of Everyday Things', 'Don Norman', 'DS 01', 2, tone: 1, height: .72, thick: .36, about: 'Why doors confuse people.'),
        Book('b15', 'Gitanjali', 'Rabindranath Tagore', 'LT 01', 3, tone: 7, height: .6, thick: .2, about: 'Song offerings, in the poet’s own English.'),
        Book('b16', 'India After Gandhi', 'Ramachandra Guha', 'HS 09', 2, tone: 6, height: .9, thick: .9, about: 'The history of the world’s largest democracy.'),
      ];

  @override
  void seed() {
    final t = campus.clock.today;
    DateTime day(int d) => DateTime(t.year, t.month, t.day + d);
    books
      ..clear()
      ..addAll(_shelf());
    loans
      ..clear()
      ..addAll([
        Loan(id: 'ln-1', bookId: 'b1', personId: Cast.student, issuedAt: day(-13).add(const Duration(hours: 16)), dueAt: day(1)),
        Loan(id: 'ln-2', bookId: 'b9', personId: Cast.student, issuedAt: day(-5).add(const Duration(hours: 18)), dueAt: day(9)),
        Loan(id: 'ln-3', bookId: 'b3', personId: 's-8', issuedAt: day(-19), dueAt: day(-5)),
        Loan(id: 'ln-4', bookId: 'b11', personId: 's-23', issuedAt: day(-22), dueAt: day(-8)),
        Loan(id: 'ln-5', bookId: 'b5', personId: 's-47', issuedAt: day(-16), dueAt: day(-2)),
        Loan(id: 'ln-6', bookId: 'b16', personId: 's-81', issuedAt: day(-29), dueAt: day(-15), renewals: 1),
        Loan(id: 'ln-7', bookId: 'b13', personId: 's-12', issuedAt: day(-9), dueAt: day(5)),
        Loan(id: 'ln-8', bookId: 'b4', personId: Cast.teacher, issuedAt: day(-4), dueAt: day(10)),
        Loan(id: 'ln-9', bookId: 'b4', personId: 's-36', issuedAt: day(-3), dueAt: day(11)),
        Loan(id: 'ln-10', bookId: 'b10', personId: 's-64', issuedAt: day(-7), dueAt: day(7)),
        Loan(id: 'ln-11', bookId: 'b2', personId: Cast.student, issuedAt: day(-60), dueAt: day(-46), returnedAt: day(-48)),
        Loan(id: 'ln-12', bookId: 'b12', personId: Cast.student, issuedAt: day(-90), dueAt: day(-76), returnedAt: day(-77)),
      ]);
    holds
      ..clear()
      ..addAll([Hold('b4', 's-51', day(-1)), Hold('b16', 's-28', day(-2))]);
    seats.clear();
    final d = Dice(67);
    final people = campus.people.students.where((p) => p.id != Cast.student).toList();
    for (var i = 0; i < seatRows * seatsPerRow; i++) {
      final who = people[(i * 5 + 3) % people.length].id;
      if (d.chance(.46) && !seats.containsValue(who)) seats[i] = who;
    }
    notifyListeners();
  }

  @override
  Json toJson() => {
        'added': [
          for (final b in books)
            if (b.id.startsWith('bk')) {'id': b.id, 't': b.title, 'a': b.author, 's': b.shelf, 'c': b.copies, 'tn': b.tone, 'h': b.height, 'w': b.thick},
        ],
        'loans': [
          for (final l in loans)
            {'id': l.id, 'b': l.bookId, 'who': l.personId, 'i': toMs(l.issuedAt), 'd': toMs(l.dueAt), 'r': toMs(l.returnedAt), 'n': l.renewals, 'f': l.finePaid},
        ],
        'holds': [
          for (final h in holds) {'b': h.bookId, 'who': h.personId, 'at': toMs(h.at)},
        ],
        'seats': {for (final e in seats.entries) '${e.key}': e.value},
      };

  @override
  void fromJson(Json json) {
    books
      ..clear()
      ..addAll(listOf(
          json['added'],
          (j) => Book(j['id'] as String, j['t'] as String, j['a'] as String, j['s'] as String, j['c'] as int,
              tone: j['tn'] as int, height: (j['h'] as num).toDouble(), thick: (j['w'] as num).toDouble())))
      ..addAll(_shelf());
    loans
      ..clear()
      ..addAll(listOf(
          json['loans'],
          (j) => Loan(
              id: j['id'] as String,
              bookId: j['b'] as String,
              personId: j['who'] as String,
              issuedAt: fromMs(j['i'])!,
              dueAt: fromMs(j['d'])!,
              returnedAt: fromMs(j['r']),
              renewals: j['n'] as int,
              finePaid: j['f'] as bool)));
    holds
      ..clear()
      ..addAll(listOf(json['holds'], (j) => Hold(j['b'] as String, j['who'] as String, fromMs(j['at'])!)));
    seats
      ..clear()
      ..addAll({for (final e in (json['seats'] as Map).entries) int.parse(e.key as String): e.value as String});
    notifyListeners();
  }
}
