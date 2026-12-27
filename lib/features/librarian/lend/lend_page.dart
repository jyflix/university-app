import 'dart:async';

import '../../../core/core.dart';
import '../library_words.dart';
import '../scene/desk_job.dart';
import '../scene/issue_desk.dart';
import 'find_book.dart';
import 'find_reader.dart';

/// Lends any book to anyone: who it is, which book, and then the stamp.
class LendPage extends StatefulWidget {
  const LendPage({super.key, this.who, this.book});

  /// The reader and the book, as far as they are known when the page opens.
  final Person? who;
  final Book? book;

  @override
  State<LendPage> createState() => _LendPageState();
}

class _LendPageState extends State<LendPage> {
  final _desk = GlobalKey<IssueDeskState>();
  final _scroll = PageScroll();
  late Person? _who = widget.who;
  late Book? _book = widget.book;

  /// The loan that was just made.
  Loan? _done;
  bool _clear = true;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Makes a choice with [set]. Once reader and book are both known, the page
  /// scrolls back up to the desk.
  void _pick(VoidCallback set) {
    Buzz.tap(context);
    FocusScope.of(context).unfocus();
    setState(set);
    if (_who != null && _book != null && _scroll.hasClients) {
      context.calm
          ? _scroll.jumpTo(0)
          : unawaited(_scroll.animateTo(0, duration: Moves.brisk, curve: Moves.ease));
    }
  }

  void _lend(LendJob job) {
    final loan = context.campus.library.issue(job.book!.id, job.who!.id);
    setState(() {
      _done = loan;
      _clear = false;
      _who = _book = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final campus = context.campus;
    context
      ..watch<LibraryStore>()
      ..watch<PeopleStore>();
    final now = context.watchNow();
    final who = _who, book = _book, done = _done;
    final why = book == null && (who?.active ?? true)
        ? null
        : whyNot(campus, who, book ?? campus.library.books.first);
    final due = Fmt.dayMonth(dayPlus(now, LibraryStore.loanDays));
    final (line, below) = switch ((done, who, book)) {
      (final Loan l, _, _) => (
        'Due back ${Fmt.dayMonth(l.dueAt)}',
        '${campus.people.byId(l.personId).first} has ${shortTitle(campus.library.book(l.bookId).title, 28)}',
      ),
      (_, null, null) => ('Lend a book', 'Find the reader and the book'),
      (_, final Person p, null) => ('For ${p.first}', 'Now find the book'),
      (_, null, final Book b) => ('Who takes it', shortTitle(b.title)),
      (_, final Person p, final Book b) => ('For ${p.first}', shortTitle(b.title)),
    };
    final title = SceneTitle(
      line,
      above: University.library,
      below: below,
      ink: Colors.white,
      oneLine: true,
    );
    return ScenePage(
      title: 'Lend a book',
      height: 470,
      edge: SceneEdge.flat,
      controller: _scroll,
      headline: title,
      scene: (context, clear) => IssueDesk(
        key: _desk,
        height: SceneHome.heightOf(context, height: 470, headline: title),
        clear: clear,
        queue: [if (who != null || book != null) LendJob(who, book, allowed: why == null)],
        onLend: _lend,
        onBack: (_) {},
        onDone: (_) => setState(() => _clear = true),
      ),
      footer: done == null
          ? CampusButton(
              'Stamp $due',
              icon: Icons.approval_rounded,
              onTap: who != null && book != null && why == null
                  ? () => unawaited(_desk.currentState?.act())
                  : null,
            )
          : CampusButton(
              'Lend another',
              icon: Icons.menu_book_rounded,
              onTap: _clear ? () => setState(() => _done = null) : null,
            ),
      children: done != null
          ? [
              const SizedBox(height: 20),
              Appear(
                child: SlipHero(
                  id: '${LinkKind.loan}-${done.id}',
                  child: LoanSlip(done, showName: true),
                ),
              ),
              const SizedBox(height: 14),
              CampusButton(
                'Open the slip',
                tone: Tone.quiet,
                onTap: () => context.openLink(AppLink(LinkKind.loan, done.id)),
              ),
            ]
          : [
              if (why != null)
                Padding(
                  padding: const EdgeInsets.only(top: 18),
                  child: _Why(why, waits: _canWait(campus, who, book), onWait: _keep),
                ),
              SectionHead(
                'Reader',
                top: 22,
                action: who == null ? null : 'Change',
                onAction: () => setState(() => _who = null),
              ),
              if (who == null)
                FindReader(onPick: (p) => _pick(() => _who = p))
              else
                CampusRow(
                  leading: FaceAvatar.of(who),
                  title: who.name,
                  sub: readerLine(campus, who),
                  rule: false,
                  onTap: () => context.showPerson(who),
                ),
              SectionHead(
                'Book',
                action: book == null ? null : 'Change',
                onAction: () => setState(() => _book = null),
              ),
              if (book == null)
                FindBook(onPick: (b) => _pick(() => _book = b))
              else
                CampusRow(
                  leading: BookThumb(book, height: 58),
                  title: book.title,
                  sub:
                      '${book.author}. ${book.shelf}, ${campus.library.available(book.id)} of ${book.copies} in',
                  rule: false,
                ),
            ],
    );
  }

  /// Whether [who] may join the queue for [book]: their card is active, they
  /// are not in the queue yet, and they have no copy at home.
  bool _canWait(Campus campus, Person? who, Book? book) =>
      who != null &&
      who.active &&
      book != null &&
      !campus.library.held(book.id, who.id) &&
      !campus.library.openLoansOf(who.id).any((l) => l.bookId == book.id);

  void _keep() {
    final who = _who!, book = _book!;
    context.campus.library.reserve(book.id, who.id, atDesk: true);
    say(
      context,
      '${who.first} is in the queue',
      icon: Icons.hourglass_top_rounded,
      paper: Paper.mint,
    );
    setState(() => _book = null);
  }
}

/// Why the book cannot be lent, with a button to join the queue if that helps.
class _Why extends StatelessWidget {
  const _Why(this.why, {required this.waits, required this.onWait});
  final String why;

  /// Whether the button for the queue is shown.
  final bool waits;
  final VoidCallback onWait;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.pan_tool_outlined, size: 21, color: h.bad),
            const SizedBox(width: 11),
            Expanded(child: Text(why, style: T.lead)),
          ],
        ),
        if (waits) ...[
          const SizedBox(height: 14),
          CampusButton(
            'Put them in the queue',
            tone: Tone.quiet,
            icon: Icons.hourglass_top_rounded,
            onTap: onWait,
          ),
        ],
      ],
    );
  }
}
