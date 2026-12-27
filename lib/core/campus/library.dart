import '../fmt.dart';
import 'inbox.dart';
import 'link.dart';
import 'people.dart';
import 'store.dart';
import 'university.dart';

/// A title of the library, with the number of copies it owns.
class Book {
  Book(
    this.id,
    this.title,
    this.author,
    this.shelf,
    this.copies, {
    required this.tone,
    required this.height,
    required this.thick,
    this.about = '',
  });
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

  /// The letters of its shelf mark: `CS`. [LibraryStore.sectionName] has the
  /// words for them.
  String get section => shelf.split(' ').first.toUpperCase();
}

/// A book that somebody has borrowed, or had borrowed. On the screen it is a
/// mint green slip with the date it is due.
class Loan {
  Loan({
    required this.id,
    required this.bookId,
    required this.personId,
    required this.issuedAt,
    required this.dueAt,
    this.returnedAt,
    this.renewals = 0,
    this.finePaid = false,
    this.remindedAt,
  });
  final String id;
  final String bookId;
  final String personId;
  final DateTime issuedAt;
  DateTime dueAt;
  DateTime? returnedAt;
  int renewals;
  bool finePaid;

  /// When the reader was last reminded of it.
  DateTime? remindedAt;

  bool get out => returnedAt == null;
  bool remindedToday(DateTime now) => remindedAt != null && sameDay(remindedAt!, now);

  int daysLate(DateTime now) {
    final late = daysBetween(dueAt, returnedAt ?? now);
    return late > 0 ? late : 0;
  }

  /// The fine in rupees, up to the return or up to [now].
  int fine(DateTime now) => daysLate(now) * LibraryStore.finePerDay;
}

/// A reservation: somebody waits for a book.
class Hold {
  Hold(this.bookId, this.personId, this.at);
  final String bookId;
  final String personId;
  final DateTime at;

  /// The id for links. Loans, reservations and wishes share [LinkKind.loan], and
  /// [mark] at the beginning tells them apart.
  String get id => '$mark$bookId-$personId';
  static const mark = 'hold-';
  AppLink get link => AppLink(LinkKind.loan, id);
}

/// A reader's request that the library should get a book.
class BookWish {
  BookWish({
    required this.id,
    required this.title,
    required this.author,
    required this.personId,
    required this.at,
    this.why = '',
    this.refused,
  });
  final String id;
  final String title;
  final String author;
  final String personId;
  final DateTime at;

  /// What they want it for.
  final String why;

  /// Why the library does not get it. Null while the request is open.
  String? refused;

  /// The beginning of its id. Links use it to tell wishes from loans and
  /// reservations.
  static const mark = 'wish-';
  AppLink get link => AppLink(LinkKind.loan, id);
}

/// The library: books, loans, reservations, requests for new books, and the
/// seats of the reading room.
///
/// The librarian lends books, takes them back and adds new ones. Readers search,
/// reserve, renew, ask for books and take a seat. A fine can be paid from the
/// wallet ([Campus.wallet]). When a copy is free, the next one in the queue of
/// that book hears about it.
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

  /// The size of the reading room.
  static const seatRows = 6;
  static const seatsPerRow = 8;

  final List<Book> books = [];
  final List<Loan> loans = [];
  final List<Hold> holds = [];

  /// Requests for new books, newest first. A fulfilled one is removed: it has
  /// become a book and a reservation.
  final List<BookWish> wishes = [];

  /// Seat number to person id. An empty string is a guest.
  final Map<int, String> seats = {};

  Book book(String id) => books.firstWhere((b) => b.id == id);
  Loan loan(String id) => loans.firstWhere((l) => l.id == id);
  List<Loan> of(String personId) => [
    for (final l in loans)
      if (l.personId == personId) l,
  ];
  List<Loan> openLoansOf(String personId) => [
    for (final l in of(personId))
      if (l.out) l,
  ];
  List<Loan> get openLoans => [
    for (final l in loans)
      if (l.out) l,
  ]..sort((a, b) => a.dueAt.compareTo(b.dueAt));
  List<Loan> get overdue => [
    for (final l in openLoans)
      if (l.daysLate(now) > 0) l,
  ];
  int available(String bookId) =>
      book(bookId).copies - loans.where((l) => l.bookId == bookId && l.out).length;
  bool held(String bookId, String personId) =>
      holds.any((h) => h.bookId == bookId && h.personId == personId);

  bool has(String bookId, String personId) => openLoansOf(personId).any((l) => l.bookId == bookId);

  Hold? hold(String id) => holds.where((h) => h.id == id).firstOrNull;

  /// Everyone who waits for a book, first come first served.
  List<Hold> queueFor(String bookId) => [
    for (final h in holds)
      if (h.bookId == bookId) h,
  ];

  /// Whether a copy is kept at the desk for this reservation. Those who reserved
  /// earlier come first.
  bool kept(Hold h) => queueFor(h.bookId).indexOf(h) < available(h.bookId);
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
    return [
      for (final b in books)
        if (b.title.toLowerCase().contains(s) ||
            b.author.toLowerCase().contains(s) ||
            b.shelf.toLowerCase().contains(s))
          b,
    ];
  }

  /// Lends a book, and ends the reader's reservation for it. Returns null when no
  /// copy is free or the reader has one already. It does not check whether the
  /// free copy is kept for somebody else.
  Loan? issue(String bookId, String personId) {
    if (available(bookId) <= 0 || has(bookId, personId)) return null;
    final l = Loan(
      id: campus.nextId('ln'),
      bookId: bookId,
      personId: personId,
      issuedAt: now,
      dueAt: dayPlus(now, loanDays),
    );
    loans.insert(0, l);
    _drop(bookId, personId);
    campus.inbox.send(
      to: personId,
      glyph: InboxGlyph.book,
      title: '${book(bookId).title} is yours for two weeks',
      body: 'Bring it back or renew it before the date on the slip.',
      link: AppLink(LinkKind.loan, l.id),
    );
    commit();
    return l;
  }

  void _tell(Loan l, String title, String body) => campus.inbox.send(
    to: l.personId,
    glyph: InboxGlyph.book,
    title: title,
    body: body,
    link: AppLink(LinkKind.loan, l.id),
  );

  /// Makes a [change] that may free a copy, and tells everybody for whom a copy is
  /// kept only since then.
  void _serve(String bookId, void Function() change) {
    final before = {
      for (final h in queueFor(bookId))
        if (kept(h)) h,
    };
    change();
    for (final h in queueFor(bookId)) {
      if (kept(h) && !before.contains(h)) {
        campus.inbox.send(
          to: h.personId,
          glyph: InboxGlyph.book,
          title: '${book(bookId).title} is kept for you',
          body: 'At the desk until tomorrow. Bring your card.',
          link: h.link,
        );
      }
    }
  }

  /// Takes a book back. [finePaid] when a late reader settled up at the desk.
  void giveBack(String loanId, {bool finePaid = false}) {
    final l = loan(loanId);
    if (!l.out) return;
    _serve(l.bookId, () => l.returnedAt = now);
    final fine = l.fine(now);
    l.finePaid = finePaid && fine > 0;
    _tell(
      l,
      'You gave back ${book(l.bookId).title}',
      fine == 0
          ? 'On time, so there is nothing to pay.'
          : 'The fine of ${Fmt.rupees(fine)} is ${l.finePaid ? 'paid' : 'still open'}.',
    );
    commit();
  }

  /// Whether a book came back late and nobody has paid for it.
  bool owes(Loan l) => !l.out && !l.finePaid && l.fine(now) > 0;

  /// Notes that a fine for a book that is back was paid at the desk.
  void settleFine(String loanId) {
    final l = loan(loanId);
    if (!owes(l)) return;
    l.finePaid = true;
    _tell(l, 'The fine of ${Fmt.rupees(l.fine(now))} is paid', 'For ${book(l.bookId).title}.');
    commit();
  }

  /// The reader pays such a fine from their wallet. Returns false when the wallet
  /// refuses.
  bool payFine(String loanId) {
    final l = loan(loanId), fine = l.fine(now);
    if (!owes(l) || !campus.wallet.pay(l.personId, fine, 'Late book, ${University.library}')) {
      return false;
    }
    l.finePaid = true;
    campus.inbox.sendRole(
      Role.librarian,
      glyph: InboxGlyph.book,
      title: '${campus.people.byId(l.personId).name} paid the fine of ${Fmt.rupees(fine)}',
      body: 'For ${book(l.bookId).title}.',
      link: AppLink(LinkKind.loan, l.id),
    );
    commit();
    return true;
  }

  /// Whether a loan can be renewed: nobody else waits for the book, it is not
  /// late, and it was renewed fewer than [maxRenewals] times.
  bool canRenew(Loan l) =>
      l.out &&
      l.renewals < maxRenewals &&
      l.daysLate(now) == 0 &&
      !holds.any((h) => h.bookId == l.bookId);

  /// Lends a book for two more weeks, if [canRenew] allows it. The reader hears
  /// about it when the librarian did it [atDesk].
  bool renew(String loanId, {bool atDesk = false}) {
    final l = loan(loanId);
    if (!canRenew(l)) return false;
    l
      ..renewals += 1
      ..dueAt = dayPlus(l.dueAt, loanDays);
    if (atDesk) {
      _tell(l, '${book(l.bookId).title} is renewed', 'It is due ${Fmt.onDay(l.dueAt, now)} now.');
    }
    commit();
    return true;
  }

  /// Puts [personId] into the queue for a book. The librarian hears about it,
  /// unless they did it themselves [atDesk].
  void reserve(String bookId, String personId, {bool atDesk = false}) {
    if (held(bookId, personId) || has(bookId, personId)) return;
    final hold = Hold(bookId, personId, now);
    holds.add(hold);
    if (!atDesk) {
      campus.inbox.sendRole(
        Role.librarian,
        glyph: InboxGlyph.book,
        title: '${campus.people.byId(personId).name} reserved a book',
        body: book(bookId).title,
        link: hold.link,
      );
    }
    commit();
  }

  /// Removes a reservation, and the messages about it that nobody has read yet.
  void _drop(String bookId, String personId) {
    for (final h in queueFor(bookId).where((h) => h.personId == personId)) {
      holds.remove(h);
      campus.inbox.forget(h.link);
    }
  }

  /// Cancels a reservation. A copy that was kept for it is now kept for the next
  /// one in the queue.
  void unreserve(String bookId, String personId) {
    if (!held(bookId, personId)) return;
    _serve(bookId, () => _drop(bookId, personId));
    commit();
  }

  /// Reminds a reader to bring a book back. Does nothing when a reminder went out
  /// today already, or when the book is back.
  void remind(String loanId) {
    final l = loan(loanId);
    if (!l.out || l.remindedToday(now)) return;
    l.remindedAt = now;
    campus.inbox.send(
      to: l.personId,
      glyph: InboxGlyph.book,
      title: '${book(l.bookId).title} is ${Fmt.plural(l.daysLate(now), 'day')} late',
      body: 'The fine is ${Fmt.rupees(l.fine(now))} so far.',
      link: AppLink(LinkKind.loan, l.id),
    );
    commit();
  }

  /// Adds a new book to the library.
  Book addBook({
    required String title,
    required String author,
    required String shelf,
    required int copies,
    required int tone,
    required double height,
    required double thick,
  }) {
    final b = Book(
      campus.nextId('bk'),
      title,
      author,
      shelf,
      copies,
      tone: tone,
      height: height,
      thick: thick,
    );
    books.insert(0, b);
    commit();
    return b;
  }

  BookWish? wish(String id) => wishes.where((w) => w.id == id).firstOrNull;

  /// Asks for a book that is not on the shelves.
  BookWish miss({
    required String title,
    required String author,
    required String personId,
    String why = '',
  }) {
    final w = BookWish(
      id: campus.nextId('wish'),
      title: title,
      author: author,
      personId: personId,
      at: now,
      why: why,
    );
    wishes.insert(0, w);
    campus.inbox.sendRole(
      Role.librarian,
      glyph: InboxGlyph.book,
      title: '${campus.people.byId(personId).first} asks for a book',
      body: '$title by $author.',
      link: w.link,
    );
    commit();
    return w;
  }

  /// Ends a request because the library now has the [book]. It is reserved for
  /// whoever asked for it, and they hear about it.
  void fulfil(String wishId, Book book) {
    final w = wish(wishId);
    if (w == null || w.refused != null) return;
    wishes.remove(w);
    campus.inbox.forget(w.link);
    final hold = Hold(book.id, w.personId, now);
    holds.add(hold);
    campus.inbox.send(
      to: w.personId,
      glyph: InboxGlyph.book,
      title: '${book.title} is here',
      body: 'You asked for it, so the first copy is kept for you at the desk until tomorrow.',
      link: hold.link,
    );
    commit();
  }

  /// Declines a request for a book. The reader hears [why].
  void turnDown(String wishId, String why) {
    final w = wish(wishId);
    if (w == null || w.refused != null) return;
    w.refused = why;
    campus.inbox.forget(w.link);
    campus.inbox.send(
      to: w.personId,
      glyph: InboxGlyph.book,
      title: 'The library does not get ${w.title}',
      body: why,
      link: const AppLink(LinkKind.loan),
    );
    commit();
  }

  /// Takes a free seat in the reading room, and gives up the one they had.
  void sit(int seat, String personId) {
    if (seats.containsKey(seat)) return;
    seats
      ..removeWhere((_, who) => who == personId)
      ..[seat] = personId;
    commit();
  }

  void leaveSeat(String personId) {
    seats.removeWhere((_, who) => who == personId);
    commit();
  }

  /// Frees a seat whose reader has left without giving it up. The librarian does
  /// this.
  void freeSeat(int seat) {
    seats.remove(seat);
    commit();
  }

  static List<Book> _shelf() => [
    Book(
      'b1',
      'Introduction to Algorithms',
      'Cormen, Leiserson, Rivest, Stein',
      'CS 12',
      6,
      tone: 0,
      height: .95,
      thick: .95,
      about: 'The thick one. Chapters 10 to 12 cover this semester.',
    ),
    Book(
      'b2',
      'The C Programming Language',
      'Kernighan and Ritchie',
      'CS 04',
      5,
      tone: 1,
      height: .74,
      thick: .32,
      about: 'Short, exact, and still the best place to start.',
    ),
    Book(
      'b3',
      'Computer Organization and Design',
      'Patterson and Hennessy',
      'CS 21',
      4,
      tone: 2,
      height: .92,
      thick: .74,
      about: 'Pipelines, caches and why your code is slow.',
    ),
    Book(
      'b4',
      'Structure and Interpretation of Computer Programs',
      'Abelson and Sussman',
      'CS 02',
      2,
      tone: 3,
      height: .88,
      thick: .56,
      about: 'Programs as thought. Do the exercises.',
    ),
    Book(
      'b5',
      'A First Course in Probability',
      'Sheldon Ross',
      'MA 31',
      4,
      tone: 4,
      height: .84,
      thick: .5,
      about: 'Worked examples for every idea in the course.',
    ),
    Book(
      'b6',
      'Concrete Mathematics',
      'Graham, Knuth, Patashnik',
      'MA 08',
      3,
      tone: 5,
      height: .86,
      thick: .58,
      about: 'Sums, recurrences and jokes in the margins.',
    ),
    Book(
      'b7',
      'Poor Economics',
      'Banerjee and Duflo',
      'HS 17',
      3,
      tone: 6,
      height: .72,
      thick: .42,
      about: 'Small experiments, large questions.',
    ),
    Book(
      'b8',
      'The Argumentative Indian',
      'Amartya Sen',
      'HS 05',
      2,
      tone: 7,
      height: .76,
      thick: .46,
      about: 'Essays on debate, history and identity.',
    ),
    Book(
      'b9',
      'Malgudi Days',
      'R. K. Narayan',
      'LT 11',
      3,
      tone: 0,
      height: .66,
      thick: .34,
      about: 'Thirty-two stories from one small town.',
    ),
    Book(
      'b10',
      'The God of Small Things',
      'Arundhati Roy',
      'LT 14',
      2,
      tone: 3,
      height: .7,
      thick: .4,
      about: 'A family, a river, one December.',
    ),
    Book(
      'b11',
      'Operating System Concepts',
      'Silberschatz, Galvin, Gagne',
      'CS 25',
      4,
      tone: 5,
      height: .94,
      thick: .82,
      about: 'Processes, memory and everything between.',
    ),
    Book(
      'b12',
      'Madame Curie',
      'Ève Curie',
      'BG 02',
      5,
      tone: 4,
      height: .68,
      thick: .3,
      about: 'From a cold room in Paris to two Nobel Prizes.',
    ),
    Book(
      'b13',
      'Discrete Mathematics and Its Applications',
      'Kenneth Rosen',
      'MA 12',
      5,
      tone: 2,
      height: .93,
      thick: .8,
      about: 'Logic, graphs, counting. The course follows it closely.',
    ),
    Book(
      'b14',
      'The Design of Everyday Things',
      'Don Norman',
      'DS 01',
      2,
      tone: 1,
      height: .72,
      thick: .36,
      about: 'Why doors confuse people.',
    ),
    Book(
      'b15',
      'Gitanjali',
      'Rabindranath Tagore',
      'LT 01',
      3,
      tone: 7,
      height: .6,
      thick: .2,
      about: 'Song offerings, in the poet’s own English.',
    ),
    Book(
      'b16',
      'India After Gandhi',
      'Ramachandra Guha',
      'HS 09',
      2,
      tone: 6,
      height: .9,
      thick: .9,
      about: 'The history of the world’s largest democracy.',
    ),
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
        Loan(
          id: 'ln-1',
          bookId: 'b1',
          personId: Cast.student,
          issuedAt: day(-13).add(const Duration(hours: 16)),
          dueAt: day(1),
        ),
        Loan(
          id: 'ln-2',
          bookId: 'b9',
          personId: Cast.student,
          issuedAt: day(-5).add(const Duration(hours: 18)),
          dueAt: day(9),
        ),
        Loan(id: 'ln-3', bookId: 'b3', personId: 's-8', issuedAt: day(-19), dueAt: day(-5)),
        Loan(id: 'ln-4', bookId: 'b11', personId: 's-23', issuedAt: day(-22), dueAt: day(-8)),
        Loan(id: 'ln-5', bookId: 'b5', personId: 's-47', issuedAt: day(-16), dueAt: day(-2)),
        Loan(
          id: 'ln-6',
          bookId: 'b16',
          personId: 's-81',
          issuedAt: day(-29),
          dueAt: day(-15),
          renewals: 1,
        ),
        Loan(id: 'ln-7', bookId: 'b13', personId: 's-12', issuedAt: day(-9), dueAt: day(5)),
        Loan(id: 'ln-8', bookId: 'b4', personId: Cast.teacher, issuedAt: day(-4), dueAt: day(10)),
        Loan(id: 'ln-9', bookId: 'b4', personId: 's-36', issuedAt: day(-3), dueAt: day(11)),
        Loan(id: 'ln-10', bookId: 'b10', personId: 's-64', issuedAt: day(-7), dueAt: day(7)),
        Loan(
          id: 'ln-11',
          bookId: 'b2',
          personId: Cast.student,
          issuedAt: day(-60),
          dueAt: day(-46),
          returnedAt: day(-48),
        ),
        Loan(
          id: 'ln-12',
          bookId: 'b12',
          personId: Cast.student,
          issuedAt: day(-90),
          dueAt: day(-76),
          returnedAt: day(-77),
        ),
      ]);
    holds
      ..clear()
      ..addAll([Hold('b4', 's-51', day(-1)), Hold('b16', 's-28', day(-2))]);
    wishes
      ..clear()
      ..add(
        BookWish(
          id: 'wish-1',
          title: 'The Palace of Illusions',
          author: 'Chitra Banerjee Divakaruni',
          personId: 's-19',
          at: ago(300),
          why: 'Our book club reads it in August',
        ),
      );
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
        if (b.id.startsWith('bk'))
          {
            'id': b.id,
            't': b.title,
            'a': b.author,
            's': b.shelf,
            'c': b.copies,
            'tn': b.tone,
            'h': b.height,
            'w': b.thick,
          },
    ],
    'loans': [
      for (final l in loans)
        {
          'id': l.id,
          'b': l.bookId,
          'who': l.personId,
          'i': toMs(l.issuedAt),
          'd': toMs(l.dueAt),
          'r': toMs(l.returnedAt),
          'n': l.renewals,
          'f': l.finePaid,
          'rm': toMs(l.remindedAt),
        },
    ],
    'holds': [
      for (final h in holds) {'b': h.bookId, 'who': h.personId, 'at': toMs(h.at)},
    ],
    'wishes': [
      for (final w in wishes)
        {
          'id': w.id,
          't': w.title,
          'a': w.author,
          'who': w.personId,
          'at': toMs(w.at),
          'w': w.why,
          'no': w.refused,
        },
    ],
    'seats': {for (final e in seats.entries) '${e.key}': e.value},
  };

  @override
  void fromJson(Json json) {
    books
      ..clear()
      ..addAll(
        listOf(
          json['added'],
          (j) => Book(
            j['id'] as String,
            j['t'] as String,
            j['a'] as String,
            j['s'] as String,
            j['c'] as int,
            tone: j['tn'] as int,
            height: (j['h'] as num).toDouble(),
            thick: (j['w'] as num).toDouble(),
          ),
        ),
      )
      ..addAll(_shelf());
    loans
      ..clear()
      ..addAll(
        listOf(
          json['loans'],
          (j) => Loan(
            id: j['id'] as String,
            bookId: j['b'] as String,
            personId: j['who'] as String,
            issuedAt: fromMs(j['i'])!,
            dueAt: fromMs(j['d'])!,
            returnedAt: fromMs(j['r']),
            renewals: j['n'] as int,
            finePaid: j['f'] as bool,
            remindedAt: fromMs(j['rm']),
          ),
        ),
      );
    holds
      ..clear()
      ..addAll(
        listOf(json['holds'], (j) => Hold(j['b'] as String, j['who'] as String, fromMs(j['at'])!)),
      );
    wishes
      ..clear()
      ..addAll(
        listOf(
          json['wishes'],
          (j) => BookWish(
            id: j['id'] as String,
            title: j['t'] as String,
            author: j['a'] as String,
            personId: j['who'] as String,
            at: fromMs(j['at'])!,
            why: j['w'] as String,
            refused: j['no'] as String?,
          ),
        ),
      );
    seats
      ..clear()
      ..addAll({
        for (final e in (json['seats'] as Map).entries)
          int.parse(e.key as String): e.value as String,
      });
    notifyListeners();
  }
}
