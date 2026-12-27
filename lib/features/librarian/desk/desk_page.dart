import 'dart:async';

import '../../../core/core.dart';
import '../back/take_back_page.dart';
import '../lend/lend_page.dart';
import '../library_words.dart';
import '../scene/desk_job.dart';
import '../scene/issue_desk.dart';
import '../shelves/book_page.dart';
import '../wish/wish_page.dart';
import 'due_soon.dart';
import 'kept_books.dart';
import 'late_books.dart';

/// The librarian's desk. People step up with a reservation or a book to bring
/// back, and both are dealt with by hand, right in the picture.
class DeskPage extends StatefulWidget {
  const DeskPage({super.key});

  @override
  State<DeskPage> createState() => _DeskPageState();
}

class _DeskPageState extends State<DeskPage> {
  final _desk = GlobalKey<IssueDeskState>();
  final _scroll = PageScroll();

  /// How many people at the front of the queue are passed over. The bell adds
  /// to it, and they stand at the back.
  int _turn = 0;

  /// Headline and second line about what was just done, until the next reader
  /// steps up.
  (String, String)? _news;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  List<DeskJob> _queue(DateTime now) {
    final all = deskQueue(context.campus, now);
    return [for (var i = 0; i < all.length; i++) all[(i + _turn) % all.length]];
  }

  void _lend(LendJob job) {
    final loan = context.campus.library.issue(job.book!.id, job.who!.id);
    if (loan != null) {
      _tell(
        'Due back ${Fmt.dayMonth(loan.dueAt)}',
        '${job.who!.first} has ${shortTitle(job.book!.title, 28)}',
      );
    }
  }

  void _takeBack(BackJob job) {
    context.campus.library.giveBack(job.loan.id);
    _tell('Back on the shelf', '${shortTitle(job.book!.title, 28)}, ${job.book!.shelf}');
  }

  /// Puts what was just done into the headline, until the next reader steps up.
  /// Without motion they do so at once, and a message says it instead.
  void _tell(String line, String below) {
    setState(() => _news = (line, below));
    if (context.calm) say(context, '$line. $below.');
  }

  /// Calls the reader of one reservation up to the desk. When no copy is kept
  /// for them yet, it opens the book instead.
  void _call(Hold h) {
    if (!context.campus.library.kept(h)) return unawaited(context.push(BookPage(h.bookId)));
    final all = deskQueue(context.campus, context.campus.clock.now);
    final at = all.indexWhere((j) => j.who?.id == h.personId && j.book?.id == h.bookId);
    if (at < 0) {
      return unawaited(
        context.push(
          LendPage(
            who: context.campus.people.byId(h.personId),
            book: context.campus.library.book(h.bookId),
          ),
        ),
      );
    }
    Buzz.tap(context);
    setState(() => _turn = at);
    if (_scroll.hasClients) {
      context.calm
          ? _scroll.jumpTo(0)
          : unawaited(_scroll.animateTo(0, duration: Moves.brisk, curve: Moves.ease));
    }
  }

  (String, String) _say(List<DeskJob> queue, DateTime now) {
    if (_news case final news?) return news;
    final late = context.campus.library.overdue;
    return switch (queue.firstOrNull) {
      LendJob(:final who?, :final book?) => ('Kept for ${who.first}', shortTitle(book.title)),
      BackJob(:final who?, :final book?, :final loan) => (
        'Back from ${who.first}',
        '${shortTitle(book.title, 28)}, due ${Fmt.dayIn(loan.dueAt, now)}',
      ),
      _ when late.isNotEmpty => (
        '${Fmt.plural(late.length, 'book')} ${late.length == 1 ? 'is' : 'are'} late',
        late.length == 1
            ? 'It is the gap on the shelf. Touch it.'
            : 'They are the gaps on the shelf. Touch one.',
      ),
      _ => (
        'A quiet ${switch (now.hour) {
          < 12 => 'morning',
          < 17 => 'afternoon',
          _ => 'evening',
        }}',
        'Nobody at the desk, and no book is late.',
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final library = context.watch<LibraryStore>();
    final queue = _queue(now);
    final (line, below) = _say(queue, now);
    final title = SceneTitle(
      line,
      above: University.library,
      below: below,
      ink: Colors.white,
      oneLine: true,
    );
    final job = queue.firstOrNull;
    return SceneHome(
      title: 'Desk',
      height: 470,
      edge: SceneEdge.flat,
      controller: _scroll,
      headline: title,
      scene: IssueDesk(
        key: _desk,
        height: SceneHome.heightOf(context, height: 470, headline: title),
        clear: SceneTitle.clearOf(context, title),
        queue: queue,
        kept: [
          for (final j in queue.skip(1))
            if (j is LendJob) j.book!,
        ],
        onLend: _lend,
        onBack: _takeBack,
        onDone: (_) => setState(() => _news = null),
        onGap: (loan) => context.openLink(AppLink(LinkKind.loan, loan.id)),
        onBell: queue.length > 1 ? () => setState(() => _turn++) : null,
      ),
      children: [
        const OutageLine('library'),
        const SizedBox(height: 18),
        _Actions(job: job, busy: _news != null, onAct: () => unawaited(_desk.currentState?.act())),
        KeptBooks(onCall: _call),
        const LateBooks(),
        const Wishes(),
        DueSoon(library: library),
      ],
    );
  }
}

/// The one thing to do for whoever stands at the desk, and the two that can
/// always be done.
class _Actions extends StatelessWidget {
  const _Actions({required this.job, required this.busy, required this.onAct});
  final DeskJob? job;
  final bool busy;
  final VoidCallback onAct;

  @override
  Widget build(BuildContext context) {
    final due = Fmt.dayMonth(dayPlus(context.watchNow(), LibraryStore.loanDays));
    void lend() => unawaited(context.push(const LendPage()));
    void back() => unawaited(context.push(const TakeBackPage()));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        switch (job) {
          LendJob() => CampusButton(
            'Stamp $due',
            icon: Icons.approval_rounded,
            onTap: busy ? null : onAct,
          ),
          BackJob() => CampusButton(
            'Take it back',
            icon: Icons.move_to_inbox_rounded,
            onTap: busy ? null : onAct,
          ),
          null => CampusButton('Lend a book', icon: Icons.menu_book_rounded, onTap: lend),
        },
        const SizedBox(height: 10),
        if (job == null)
          CampusButton('Take a book back', tone: Tone.quiet, onTap: back)
        else
          Row(
            children: [
              Expanded(
                child: CampusButton('Lend a book', small: true, tone: Tone.quiet, onTap: lend),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: CampusButton('Take one back', small: true, tone: Tone.quiet, onTap: back),
              ),
            ],
          ),
      ],
    );
  }
}
