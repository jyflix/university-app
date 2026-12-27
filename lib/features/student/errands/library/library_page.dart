import 'dart:math' as math;

import '../../../../core/core.dart';
import 'book_page.dart';
import 'reading_room.dart';
import 'shelf.dart';
import 'shelf_painter.dart';
import 'wish_form.dart';

/// The student's page of the library. On top is the [LibraryShelf]. Below it are
/// the reservations, the loans, the [ReadingRoom] and the books read before.
///
/// The search button puts a field in the place of the headline and a list of
/// books in the place of everything else.
class LibraryPage extends StatefulWidget {
  const LibraryPage({super.key});

  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<LibraryPage> {
  final _query = TextEditingController();
  final _scroll = PageScroll();
  bool _searching = false;

  @override
  void dispose() {
    _query.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// Starts or ends the search.
  void _toggle() {
    FocusScope.of(context).unfocus();
    setState(() => _searching = !_searching);
    _query.clear();
    if (_scroll.hasClients && _scroll.offset > 0) {
      _scroll.animateTo(
        0,
        duration: context.motion(Moves.brisk) + const Duration(milliseconds: 1),
        curve: Moves.ease,
      );
    }
  }

  /// Opens the form that asks the library to get the book that was searched for.
  /// Once it is sent the search ends, and the wish shows among the reservations.
  Future<void> _miss(BuildContext button) async {
    final sent = await button.pushPaper<bool>(
      WishForm(title: _query.text.trim()),
      paper: Paper.mint,
    );
    if (sent == true && mounted && _searching) _toggle();
  }

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryStore>();
    final title = _headline(context, library);
    // The headline has to end above the beam with the lamps, so a long one makes
    // the scene taller.
    final height = math.max(
      SceneHome.heightOf(context, height: 540, share: .66),
      (SceneTitle.clearOf(context, title) + 16) / ShelfFrame.reach,
    );
    final typed = _query.text.trim().isNotEmpty;
    final found = _searching && typed ? library.search(_query.text) : null;
    return PopScope(
      canPop: !_searching,
      onPopInvokedWithResult: (done, _) => done ? null : _toggle(),
      child: ScenePage(
        title: University.library,
        height: height,
        share: 1,
        picture: 0,
        spill: true,
        edge: SceneEdge.flat,
        controller: _scroll,
        actions: [
          SceneAction(
            _searching ? Icons.close_rounded : Icons.search_rounded,
            _searching ? 'Stop searching' : 'Find a book',
            _toggle,
          ),
        ],
        scene: (_, _) => LibraryShelf(
          height: height,
          found: found == null ? null : {for (final b in found) b.id},
        ),
        headline: Swap(
          child: _searching
              ? SearchField(
                  key: const ValueKey('search'),
                  hint: 'Title, author or shelf',
                  controller: _query,
                  autofocus: true,
                  onChanged: (_) => setState(() {}),
                )
              : KeyedSubtree(key: const ValueKey('line'), child: title),
        ),
        children: _searching
            ? [_Found(found, all: library.books, onMiss: _miss)]
            : const [_Holds(), _Loans(), _Room(), _Before()],
      ),
    );
  }

  static SceneTitle _headline(BuildContext context, LibraryStore library) {
    final now = context.watchNow(), me = context.me.id;
    final (line, below) = _say(
      library,
      library.openLoansOf(me)..sort((a, b) => a.dueAt.compareTo(b.dueAt)),
      me,
      now,
    );
    // On a short screen the books need the room more.
    final short = MediaQuery.sizeOf(context).height < 700;
    return SceneTitle(
      line,
      above: short ? null : University.library,
      below: below,
      ink: Colors.white,
      size: 31,
      oneLine: true,
    );
  }

  /// The first words of a long [title], enough to recognise the book.
  static String _short(String title) {
    if (title.length <= 36) return title;
    final cut = title.substring(0, 34);
    return '${cut.substring(0, cut.lastIndexOf(' '))}…';
  }

  /// The headline and the line below it. Late books come first, then a book that
  /// is kept for the student, then books due within two days, and otherwise the
  /// free seats. [mine] are the open loans, the one that is due first in front.
  static (String, String) _say(LibraryStore library, List<Loan> mine, String me, DateTime now) {
    final late = [
      for (final l in mine)
        if (l.daysLate(now) > 0) l,
    ];
    if (late.isNotEmpty) {
      return (
        late.length == 1 ? 'A book is late' : '${late.length} books are late',
        '${Fmt.rupees(late.fold(0, (s, l) => s + l.fine(now)))} so far, and ${Fmt.rupees(LibraryStore.finePerDay * late.length)} more tomorrow',
      );
    }
    final kept = library.holds.where((h) => h.personId == me && library.kept(h)).firstOrNull;
    if (kept != null) return ('A book is kept for you', _short(library.book(kept.bookId).title));
    final soon = [
      for (final l in mine)
        if (daysBetween(now, l.dueAt) <= 2) l,
    ];
    if (soon.isNotEmpty) {
      return (
        '${soon.length == 1 ? 'A book is' : '${soon.length} books'} due ${Fmt.dayIn(soon.first.dueAt, now)}',
        _short(library.book(soon.first.bookId).title),
      );
    }
    final free = library.seatsTotal - library.seatsTaken;
    return (free == 0 ? 'No seat left' : '$free seats free', 'in the reading room');
  }
}

/// The student's reservations, with the place in the queue, and the books they
/// asked the library to get. Nothing is shown when there are none.
class _Holds extends StatelessWidget {
  const _Holds();

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryStore>();
    final mine = [
      for (final h in library.holds)
        if (h.personId == context.me.id) h,
    ];
    final wishes = [
      for (final w in library.wishes)
        if (w.personId == context.me.id) w,
    ];
    if (mine.isEmpty && wishes.isEmpty) return const SizedBox.shrink();
    return GlideColumn(
      children: [
        const SectionHead('Asked for', top: 22),
        for (final h in mine)
          Padding(
            key: ValueKey(h.bookId),
            padding: const EdgeInsets.only(bottom: 12),
            child: Builder(
              builder: (row) => Press(
                onTap: () => Navigator.of(row).push(BookRoute.over(row, library.book(h.bookId))),
                give: .98,
                child: SlipNote(
                  paper: Paper.mint,
                  icon: library.kept(h) ? Icons.bookmark_rounded : Icons.hourglass_empty_rounded,
                  title: library.book(h.bookId).title,
                  line: library.kept(h)
                      ? 'Kept for you at the desk until tomorrow'
                      : 'You are number ${library.queueFor(h.bookId).indexOf(h) + 1} in the queue',
                ),
              ),
            ),
          ),
        for (final w in wishes)
          Padding(
            key: ValueKey(w.id),
            padding: const EdgeInsets.only(bottom: 12),
            child: SlipNote(
              paper: Paper.mint,
              icon: w.refused == null ? Icons.search_rounded : Icons.block_rounded,
              title: w.title,
              line:
                  w.refused ??
                  '${context.campus.people.persona(Role.librarian).first} looks for it. You hear when it is here.',
            ),
          ),
        if (wishes.any((w) => w.refused == null))
          Handoff(
            to: Role.librarian,
            doing: 'to get it',
            link: wishes.firstWhere((w) => w.refused == null).link,
          ),
      ],
    );
  }
}

/// The slips of the books the student has borrowed, the one that is due first on
/// top.
class _Loans extends StatelessWidget {
  const _Loans();

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryStore>();
    final loans = library.openLoansOf(context.me.id)..sort((a, b) => a.dueAt.compareTo(b.dueAt));
    return GlideColumn(
      children: [
        const SectionHead('With you', top: 22),
        if (loans.isEmpty)
          const EmptyState(
            compact: true,
            title: 'No books at home',
            line: 'Pull one off the shelf and keep it. The slip lands here.',
          )
        else ...[
          for (final (i, l) in loans.indexed)
            Appear(
              key: ValueKey(l.id),
              index: i,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Press(
                  onTap: () => context.openLink(AppLink(LinkKind.loan, l.id)),
                  give: .98,
                  hint: 'Renew it or look at the book',
                  child: SlipHero(id: '${LinkKind.loan}-${l.id}', child: LoanSlip(l)),
                ),
              ),
            ),
          Text(
            'Tap a slip to renew it. A late book costs ${Fmt.rupees(LibraryStore.finePerDay)} a day.',
            style: T.small.tint(context.hues.inkSoft),
          ),
        ],
      ],
    );
  }
}

/// The [ReadingRoom] with its heading.
class _Room extends StatelessWidget {
  const _Room();

  @override
  Widget build(BuildContext context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [SectionHead('Reading room'), ReadingRoom()],
  );
}

/// The books the student has given back, the latest first.
class _Before extends StatelessWidget {
  const _Before();

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryStore>();
    final past = [
      for (final l in library.of(context.me.id))
        if (!l.out) l,
    ]..sort((a, b) => b.returnedAt!.compareTo(a.returnedAt!));
    if (past.isEmpty) return const SizedBox.shrink();
    return GlideColumn(
      children: [
        const SectionHead('Read before'),
        for (final (i, l) in past.indexed)
          CampusRow(
            key: ValueKey(l.id),
            leading: BookThumb(library.book(l.bookId)),
            title: library.book(l.bookId).title,
            sub:
                'Back on ${Fmt.dayMonth(l.returnedAt!)}, after ${Fmt.plural(daysBetween(l.issuedAt, l.returnedAt!), 'day')}',
            rule: i < past.length - 1,
            onTap: () => context.openLink(AppLink(LinkKind.loan, l.id)),
          ),
      ],
    );
  }
}

/// The books that a search has found, and a button to ask for one that the
/// library does not have. While nothing is typed, [found] is null and [all]
/// books are listed by title.
class _Found extends StatelessWidget {
  const _Found(this.found, {required this.all, required this.onMiss});
  final List<Book>? found;
  final List<Book> all;

  /// Called with the context of the button, so that the form can open out of it.
  final ValueChanged<BuildContext> onMiss;

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryStore>();
    final list = found ?? ([...all]..sort((a, b) => a.title.compareTo(b.title)));
    final ask = Builder(
      builder: (button) => CampusButton(
        'Ask the library to get it',
        icon: Icons.library_add_rounded,
        tone: Tone.quiet,
        onTap: () => onMiss(button),
      ),
    );
    return GlideColumn(
      children: [
        if (list.isEmpty) ...[
          const SizedBox(height: 20),
          const EmptyState(
            compact: true,
            title: 'Not on these shelves',
            line: 'Try one word of the title, or the author’s last name.',
          ),
          const SizedBox(height: 16),
        ] else ...[
          SectionHead(
            found == null ? 'Every book' : '${Fmt.plural(list.length, 'book')} found',
            top: 22,
          ),
          for (final (i, b) in list.indexed)
            _FoundRow(
              b,
              free: library.available(b.id),
              rule: i < list.length - 1,
              key: ValueKey(b.id),
            ),
          const SectionHead('Not the one you want?'),
        ],
        ask,
      ],
    );
  }
}

/// One book in the list of the search. Its page opens out of the small cover.
class _FoundRow extends StatelessWidget {
  const _FoundRow(this.book, {required this.free, required this.rule, super.key});
  final Book book;
  final int free;
  final bool rule;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    late BuildContext cover;
    return CampusRow(
      leading: Builder(
        builder: (context) {
          cover = context;
          return BookThumb(book);
        },
      ),
      title: book.title,
      sub: book.author,
      trailing: Text(
        free > 0 ? '$free free' : 'All out',
        style: T.label.tint(free > 0 ? h.good : h.inkFaint),
      ),
      rule: rule,
      onTap: () {
        FocusScope.of(context).unfocus();
        Navigator.of(context).push(BookRoute.over(cover, book, cover: true));
      },
    );
  }
}
