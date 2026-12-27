import 'dart:async';

import '../../../core/core.dart';
import '../lend/find_reader.dart';
import '../lend/lend_page.dart';
import '../library_words.dart';
import 'book_stand.dart';

/// One book, taken off the shelf: turn it in your hand, and see who has a copy
/// and who waits for one.
class BookPage extends StatelessWidget {
  const BookPage(this.id, {super.key});
  final String id;

  /// Asks who wants the book next and puts them in the queue for it.
  void _add(BuildContext context, Book book) => unawaited(
    showCampusSheet<void>(
      context,
      title: 'Who wants it next?',
      lead: 'They get a message when a copy is back.',
      builder: (sheet) => FindReader(
        onPick: (p) {
          final library = context.campus.library;
          final no = switch (p) {
            _ when library.held(book.id, p.id) => '${p.first} is in the queue already',
            _ when library.openLoansOf(p.id).any((l) => l.bookId == book.id) =>
              '${p.first} has a copy at home',
            _ when !p.active => '${p.first}’s card is paused',
            _ => null,
          };
          if (no == null) library.reserve(book.id, p.id, atDesk: true);
          Buzz.tap(context);
          Navigator.of(sheet).pop();
          say(
            context,
            no ?? '${p.first} is in the queue',
            icon: Icons.hourglass_top_rounded,
            paper: Paper.mint,
          );
        },
      ),
    ),
  );

  /// Takes [who] off the queue, after a question. They have changed their mind,
  /// or never came for the book.
  Future<void> _drop(BuildContext context, Book book, Person who) async {
    if (!await confirm(
      context,
      title: 'Take ${who.first} off the queue?',
      line: 'They lose their place, and the next person moves up.',
      yes: 'Take them off',
      no: 'Keep the place',
    )) {
      return;
    }
    if (!context.mounted) return;
    context.campus.library.unreserve(book.id, who.id);
    Buzz.tap(context);
    say(
      context,
      '${who.first} is off the queue',
      icon: Icons.person_remove_outlined,
      paper: Paper.mint,
    );
  }

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final campus = context.campus;
    final library = context.watch<LibraryStore>();
    final now = context.watchNow();
    final book = library.book(id);
    final free = library.available(id);
    final out = [
      for (final l in library.openLoans)
        if (l.bookId == id) l,
    ];
    final queue = [
      for (final o in library.holds)
        if (o.bookId == id) o,
    ];
    final before = library.loans.where((l) => l.bookId == id && !l.out).length;
    final ready = [
      for (final o in queue)
        if (library.kept(o)) o,
    ];
    void lend([Person? who]) => unawaited(context.push(LendPage(who: who, book: book)));
    final title = SceneTitle(
      shortTitle(book.title, 60),
      above: '${LibraryStore.sectionName(book.section)}, ${book.shelf}',
      below: book.author,
      ink: Colors.white,
      size: book.title.length > 26 ? 26 : 32,
    );
    return ScenePage(
      title: book.title,
      height: 460,
      picture: 236,
      edge: SceneEdge.flat,
      headline: title,
      scene: (context, clear) => BookStand(book, clear: clear, copiesIn: free),
      footer: switch (ready.firstOrNull) {
        final next? => CampusButton(
          'Hand it to ${campus.people.byId(next.personId).first}',
          icon: Icons.approval_rounded,
          onTap: () => lend(campus.people.byId(next.personId)),
        ),
        _ when free > 0 => CampusButton('Lend it', icon: Icons.approval_rounded, onTap: lend),
        _ => CampusButton(
          'Put someone in the queue',
          icon: Icons.hourglass_top_rounded,
          onTap: () => _add(context, book),
        ),
      },
      children: [
        const SizedBox(height: 20),
        Text(switch (free) {
          0 => 'Every copy is out',
          final n when n == book.copies => 'All ${book.copies} copies are in',
          _ => '$free of ${book.copies} copies are in',
        }, style: T.title.size(23)),
        const SizedBox(height: 6),
        Text(
          book.about.isEmpty ? 'Nobody has written a note about this one yet.' : book.about,
          style: T.body.size(16.5).tint(h.inkSoft),
        ),
        if (out.isNotEmpty) ...[
          const SectionHead('With'),
          for (final l in out)
            CampusRow(
              key: ValueKey(l.id),
              leading: FaceAvatar.of(campus.people.byId(l.personId)),
              title: campus.people.byId(l.personId).name,
              sub: l.daysLate(now) > 0
                  ? '${Fmt.plural(l.daysLate(now), 'day')} late'
                  : 'Due ${Fmt.dayIn(l.dueAt, now)}',
              trailing: l.daysLate(now) > 0 ? const Pill('Late', tone: PillTone.bad) : null,
              rule: l != out.last,
              onTap: () => context.openLink(AppLink(LinkKind.loan, l.id)),
            ),
        ],
        if (queue.isNotEmpty)
          SectionHead(
            'Waiting',
            action: ready.isEmpty ? null : 'Add someone',
            onAction: () => _add(context, book),
          ),
        for (final o in queue)
          if (campus.people.byId(o.personId) case final who)
            CampusRow(
              key: ValueKey(who.id),
              leading: FaceAvatar.of(who),
              title: who.name,
              sub: '${holdLine(campus, o)}. Asked ${Fmt.dayIn(o.at, now)}.',
              trailing: RoundButton(
                Icons.close_rounded,
                label: 'Take ${who.first} off the queue',
                fill: Colors.transparent,
                onTap: () => unawaited(_drop(context, book, who)),
              ),
              rule: o != queue.last,
              onTap: () => context.showPerson(who),
            ),
        if (out.isEmpty && queue.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 18),
            child: Text(
              before == 0
                  ? 'Nobody has taken it home yet.'
                  : 'Nobody has it now. It has been lent ${before == 1 ? 'once' : '$before times'} before.',
              style: T.body.tint(h.inkSoft),
            ),
          ),
      ],
    );
  }
}
