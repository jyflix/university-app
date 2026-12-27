import 'dart:async';

import '../../../core/core.dart';
import '../lend/lend_page.dart';
import '../library_words.dart';
import '../scene/desk_job.dart';
import '../scene/issue_desk.dart';

/// Takes any book back. For a late one, the page shows how the fine adds up and
/// asks whether it is paid.
class TakeBackPage extends StatefulWidget {
  const TakeBackPage({super.key, this.loan});

  /// The loan to end. Null when the librarian still has to find it.
  final Loan? loan;

  @override
  State<TakeBackPage> createState() => _TakeBackPageState();
}

class _TakeBackPageState extends State<TakeBackPage> {
  final _desk = GlobalKey<IssueDeskState>();
  final _scroll = PageScroll();
  late Loan? _loan = widget.loan;
  bool _paid = true;
  Loan? _done;
  bool _clear = true;
  String _query = '';

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _pick(Loan l) {
    Buzz.tap(context);
    FocusScope.of(context).unfocus();
    setState(() {
      _loan = l;
      _query = '';
    });
    if (_scroll.hasClients) {
      context.calm
          ? _scroll.jumpTo(0)
          : unawaited(_scroll.animateTo(0, duration: Moves.brisk, curve: Moves.ease));
    }
  }

  void _takeBack(BackJob job) {
    final late = job.loan.daysLate(context.campus.clock.now) > 0;
    context.campus.library.giveBack(job.loan.id, finePaid: late && _paid);
    setState(() {
      _done = job.loan;
      _clear = false;
      _loan = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final campus = context.campus;
    final library = context.watch<LibraryStore>();
    final now = context.watchNow();
    final loan = _loan, done = _done;
    final (line, below) = switch ((done, loan)) {
      (final Loan l, _) => (
        'Back on the shelf',
        '${shortTitle(library.book(l.bookId).title, 28)}, ${library.book(l.bookId).shelf}',
      ),
      (_, final Loan l) => (
        'Back from ${campus.people.byId(l.personId).first}',
        shortTitle(library.book(l.bookId).title),
      ),
      _ => ('Take a book back', 'Find it by title or by reader'),
    };
    final title = SceneTitle(
      line,
      above: University.library,
      below: below,
      ink: Colors.white,
      oneLine: true,
    );
    final fine = loan == null ? 0 : loan.fine(now);
    return ScenePage(
      title: 'Take a book back',
      height: 470,
      edge: SceneEdge.flat,
      controller: _scroll,
      headline: title,
      scene: (context, clear) => IssueDesk(
        key: _desk,
        height: SceneHome.heightOf(context, height: 470, headline: title),
        clear: clear,
        queue: [
          if (loan != null)
            BackJob(loan, campus.people.byId(loan.personId), library.book(loan.bookId)),
        ],
        onLend: (_) {},
        onBack: _takeBack,
        onDone: (_) => setState(() => _clear = true),
      ),
      footer: done == null
          ? CampusButton(
              fine > 0 && _paid ? 'Take ${Fmt.rupees(fine)} and the book' : 'Take it back',
              icon: Icons.move_to_inbox_rounded,
              onTap: loan == null ? null : () => unawaited(_desk.currentState?.act()),
            )
          : CampusButton(
              'Take another back',
              icon: Icons.move_to_inbox_rounded,
              onTap: _clear ? () => setState(() => _done = null) : null,
            ),
      children: switch ((done, loan)) {
        (final Loan l, _) => _after(campus, l, now),
        (_, final Loan l) => _chosen(campus, l, now),
        _ => _choose(campus, library, now),
      },
    );
  }

  List<Widget> _choose(Campus campus, LibraryStore library, DateTime now) {
    final found = [
      for (final l in library.openLoans)
        if (finds(_query, '${library.book(l.bookId).title} ${campus.people.byId(l.personId).name}'))
          l,
    ];
    return [
      const SizedBox(height: 20),
      SearchField(hint: 'Title or reader', onChanged: (v) => setState(() => _query = v)),
      const SizedBox(height: 8),
      if (found.isEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Text(
            _query.trim().isEmpty ? 'Every book is on the shelf.' : 'Nothing like that is out.',
            style: T.body.tint(context.hues.inkSoft),
          ),
        ),
      for (final l in found)
        CampusRow(
          key: ValueKey(l.id),
          leading: BookThumb(library.book(l.bookId), height: 54),
          title: library.book(l.bookId).title,
          sub:
              '${campus.people.byId(l.personId).name}, ${l.daysLate(now) > 0 ? '${Fmt.plural(l.daysLate(now), 'day')} late' : 'due ${Fmt.dayIn(l.dueAt, now)}'}',
          rule: l != found.last,
          onTap: () => _pick(l),
        ),
    ];
  }

  List<Widget> _chosen(Campus campus, Loan l, DateTime now) {
    final who = campus.people.byId(l.personId);
    return [
      const SizedBox(height: 14),
      CampusRow(
        leading: FaceAvatar.of(who),
        title: who.name,
        sub: 'Has had it since ${Fmt.dayMonth(l.issuedAt)}',
        rule: false,
        onTap: () => context.showPerson(who),
      ),
      if (l.fine(now) > 0) ...[
        const SizedBox(height: 10),
        Text('${Fmt.rupees(l.fine(now))} to pay', style: T.title.size(24)),
        const SizedBox(height: 4),
        Text('${fineLine(l, now)}.', style: T.body.size(16.5)),
        const SizedBox(height: 16),
        ChoiceBar<bool>(
          options: const {true: 'Paid now', false: 'Pays later'},
          value: _paid,
          onChanged: (v) => setState(() => _paid = v),
        ),
        const SizedBox(height: 10),
        Text(
          _paid
              ? 'Cash in the drawer. The slip says it is paid.'
              : 'It stays open on the slip until they pay.',
          style: T.small.tint(context.hues.inkSoft),
        ),
      ] else
        Text('On time, so there is nothing to pay.', style: T.body.size(16.5)),
      const SizedBox(height: 14),
      if (widget.loan == null)
        CampusButton(
          'Choose another book',
          tone: Tone.ghost,
          onTap: () => setState(() => _loan = null),
        ),
    ];
  }

  List<Widget> _after(Campus campus, Loan l, DateTime now) {
    final next = [
      for (final h in campus.library.holds)
        if (h.bookId == l.bookId && campus.library.kept(h)) campus.people.byId(h.personId),
    ].firstOrNull;
    return [
      const SizedBox(height: 20),
      if (l.fine(now) > 0) ...[
        Text(
          l.finePaid
              ? 'The fine of ${Fmt.rupees(l.fine(now))} is paid.'
              : 'The fine of ${Fmt.rupees(l.fine(now))} is still open.',
          style: T.body.size(16.5),
        ),
        const SizedBox(height: 14),
      ],
      if (next != null) ...[
        Appear(
          child: Slip(
            paper: Paper.mint,
            child: Row(
              children: [
                FaceAvatar.of(next, size: 46),
                const SizedBox(width: 13),
                Expanded(
                  child: Text(
                    '${next.first} has been waiting for this one, and has been told.',
                    style: T.lead,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        CampusButton(
          'Hand it to ${next.first}',
          tone: Tone.quiet,
          icon: Icons.approval_rounded,
          onTap: () => unawaited(
            Navigator.of(context).pushReplacement(
              MaterialPageRoute<void>(
                builder: (_) => LendPage(who: next, book: campus.library.book(l.bookId)),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
      ],
      CampusButton(
        'Open the slip',
        tone: Tone.quiet,
        onTap: () => context.openLink(AppLink(LinkKind.loan, l.id)),
      ),
    ];
  }
}
