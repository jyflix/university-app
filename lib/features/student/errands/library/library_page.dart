import 'dart:math' as math;

import '../../../../core/core.dart';
import '../scene_page.dart';
import 'book_art.dart';
import 'book_page.dart';
import 'loan_page.dart';
import 'reading_room.dart';
import 'shelf.dart';

/// Peepal Library: the shelf, the books you have, and a seat to read them in.
class LibraryPage extends StatefulWidget {
  const LibraryPage({super.key});

  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<LibraryPage> {
  final _query = TextEditingController();
  final _scroll = ScrollController();
  bool _searching = false;

  @override
  void dispose() {
    _query.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _toggle() {
    FocusScope.of(context).unfocus();
    setState(() => _searching = !_searching);
    _query.clear();
    if (_scroll.hasClients && _scroll.offset > 0) _scroll.animateTo(0, duration: context.motion(Moves.brisk) + const Duration(milliseconds: 1), curve: Moves.ease);
  }

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryStore>();
    final screen = MediaQuery.sizeOf(context);
    final height = math.min(540.0, math.max(screen.height * .62, 460.0));
    final typed = _query.text.trim().isNotEmpty;
    final found = _searching && typed ? library.search(_query.text) : null;
    return PopScope(
      canPop: !_searching,
      onPopInvokedWithResult: (done, _) => done ? null : _toggle(),
      child: ScenePage(
        title: University.library,
        height: height,
        controller: _scroll,
        actions: [SceneAction(_searching ? Icons.close_rounded : Icons.search_rounded, _searching ? 'Stop searching' : 'Find a book', _toggle)],
        scene: LibraryShelf(height: height, found: found == null ? null : {for (final b in found) b.id}),
        headline: Swap(
          child: _searching ? SearchField(key: const ValueKey('search'), hint: 'Title, author or shelf mark', controller: _query, autofocus: true, onChanged: (_) => setState(() {})) : const IgnorePointer(key: ValueKey('line'), child: _Headline()),
        ),
        children: _searching ? [_Found(found, all: library.books)] : const [_Loans(), _Room(), _Before()],
      ),
    );
  }
}

class _Headline extends StatelessWidget {
  const _Headline();

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final library = context.watch<LibraryStore>();
    final me = context.me.id;
    final (line, below) = _say(library, library.openLoansOf(me)..sort((a, b) => a.dueAt.compareTo(b.dueAt)), me, now);
    // One line, whatever the phone: the window starts right under it.
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.15);
    return SceneTitle(line, above: University.library, below: below, ink: Colors.white, size: math.min(31, (MediaQuery.sizeOf(context).width - Gap.page * 2) / 11.3 / scale));
  }

  /// Enough of a long title to know the book by.
  static String _short(String title) {
    if (title.length <= 36) return title;
    final cut = title.substring(0, 34);
    return '${cut.substring(0, cut.lastIndexOf(' '))}…';
  }

  static (String, String) _say(LibraryStore library, List<Loan> mine, String me, DateTime now) {
    final late = [for (final l in mine) if (l.daysLate(now) > 0) l];
    if (late.isNotEmpty) return (late.length == 1 ? 'A book is late' : '${late.length} books are late', '${Fmt.rupees(late.fold(0, (s, l) => s + l.fine(now)))} so far, and ${Fmt.rupees(LibraryStore.finePerDay * late.length)} more tomorrow');
    for (final h in library.holds) {
      if (h.personId != me) continue;
      final before = library.holds.where((o) => o.bookId == h.bookId && o.at.isBefore(h.at)).length;
      if (library.available(h.bookId) > before) return ('A book is kept for you', _short(library.book(h.bookId).title));
    }
    final soon = [for (final l in mine) if (dateOnly(l.dueAt).difference(dateOnly(now)).inDays <= 2) l];
    if (soon.isNotEmpty) return ('${soon.length == 1 ? 'A book is' : '${soon.length} books'} due ${Fmt.dayIn(soon.first.dueAt, now)}', _short(library.book(soon.first.bookId).title));
    final free = library.seatsTotal - library.seatsTaken;
    return (free == 0 ? 'No seat left' : '$free seats free', 'in the reading room');
  }
}

/// The slips of the books at home.
class _Loans extends StatelessWidget {
  const _Loans();

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryStore>();
    final loans = library.openLoansOf(context.me.id)..sort((a, b) => a.dueAt.compareTo(b.dueAt));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SectionHead('With you', top: 22),
      if (loans.isEmpty)
        const EmptyState(compact: true, title: 'No books at home', line: 'Pull one off the shelf and keep it. The slip lands here.')
      else ...[
        for (final (i, l) in loans.indexed)
          Appear(
            index: i,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Press(
                onTap: () => context.push<void>(LoanPage(l.id)),
                give: .98,
                hint: 'Renew it or look at the book',
                child: SlipHero(id: '${LinkKind.loan}-${l.id}', child: LoanSlip(l)),
              ),
            ),
          ),
        Text('Tap a slip to renew it. A late book costs ${Fmt.rupees(LibraryStore.finePerDay)} a day.', style: T.small.tint(context.hues.inkSoft)),
      ],
    ]);
  }
}

class _Room extends StatelessWidget {
  const _Room();

  @override
  Widget build(BuildContext context) => const Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [SectionHead('Reading room'), ReadingRoom()]);
}

/// Books that went back.
class _Before extends StatelessWidget {
  const _Before();

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryStore>();
    final past = [for (final l in library.of(context.me.id)) if (!l.out) l]..sort((a, b) => b.returnedAt!.compareTo(a.returnedAt!));
    if (past.isEmpty) return const SizedBox.shrink();
    return Column(children: [
      const SectionHead('Read before'),
      for (final (i, l) in past.indexed)
        Builder(
          builder: (row) => CampusRow(
            leading: BookThumb(library.book(l.bookId)),
            title: library.book(l.bookId).title,
            sub: 'Back on ${Fmt.dayMonth(l.returnedAt!)}, after ${Fmt.plural(l.returnedAt!.difference(l.issuedAt).inDays, 'day')}',
            rule: i < past.length - 1,
            onTap: () => context.push<void>(LoanPage(l.id)),
          ),
        ),
    ]);
  }
}

/// What a search came up with. Before anything is typed, the whole catalogue.
class _Found extends StatelessWidget {
  const _Found(this.found, {required this.all});
  final List<Book>? found;
  final List<Book> all;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final library = context.watch<LibraryStore>();
    final list = found ?? ([...all]..sort((a, b) => a.title.compareTo(b.title)));
    if (list.isEmpty) return const Padding(padding: EdgeInsets.only(top: 20), child: EmptyState(compact: true, title: 'Not on this shelf', line: 'Try one word of the title, or the author’s last name.'));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SectionHead(found == null ? 'Every book' : '${Fmt.plural(list.length, 'book')} found', top: 22),
      for (final (i, b) in list.indexed)
        Builder(
          key: ValueKey(b.id),
          builder: (context) => CampusRow(
            leading: Builder(builder: (thumb) => BookThumb(b)),
            title: b.title,
            sub: b.author,
            trailing: Text(library.available(b.id) > 0 ? '${library.available(b.id)} in' : 'All out', style: T.label.tint(library.available(b.id) > 0 ? h.good : h.inkFaint)),
            rule: i < list.length - 1,
            onTap: () {
              FocusScope.of(context).unfocus();
              Navigator.of(context).push(BookRoute.over(context, b));
            },
          ),
        ),
    ]);
  }
}
