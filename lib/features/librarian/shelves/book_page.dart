import 'dart:async';

import '../../../core/core.dart';
import '../lend/lend_page.dart';
import '../library_words.dart';
import '../scene/desk_job.dart';
import 'book_stand.dart';

/// One book, taken off the shelf: turn it in your hand, and see who has a copy
/// and who waits for one.
class BookPage extends StatelessWidget {
  const BookPage(this.id, {super.key});
  final String id;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final campus = context.campus;
    final library = context.watch<LibraryStore>();
    final now = context.watchNow();
    final book = library.book(id);
    final free = library.available(id);
    final out = [for (final l in library.openLoans) if (l.bookId == id) l];
    final queue = [for (final o in library.holds) if (o.bookId == id) o];
    final before = library.loans.where((l) => l.bookId == id && !l.out).length;
    final ready = [for (final o in queue) if (holdReady(library, o)) o];
    void lend([Person? who]) => unawaited(context.push(LendPage(who: who, book: book)));
    final title = SceneTitle(shortTitle(book.title, 60), above: '${LibraryStore.sectionName(book.section)}, ${book.shelf}', below: book.author, ink: Colors.white, size: book.title.length > 26 ? 26 : 32);
    return ScenePage(
      title: book.title,
      height: 460,
      picture: 236,
      edge: SceneEdge.flat,
      headline: title,
      scene: (context, clear) => BookStand(book, clear: clear, copiesIn: free),
      footer: CampusButton(ready.isNotEmpty ? 'Hand it to ${campus.people.byId(ready.first.personId).first}' : 'Lend it', icon: Icons.approval_rounded, onTap: ready.isNotEmpty ? () => lend(campus.people.byId(ready.first.personId)) : (free > 0 ? lend : null)),
      children: [
        const SizedBox(height: 20),
        Text(switch (free) { 0 => 'Every copy is out', final n when n == book.copies => 'All ${book.copies} copies are in', _ => '$free of ${book.copies} copies are in' }, style: T.title.size(23)),
        const SizedBox(height: 6),
        Text(book.about.isEmpty ? 'Nobody has written a note about this one yet.' : book.about, style: T.body.size(16.5).tint(h.inkSoft)),
        if (out.isNotEmpty) ...[
          const SectionHead('With'),
          for (final l in out)
            CampusRow(
              leading: FaceAvatar.of(campus.people.byId(l.personId)),
              title: campus.people.byId(l.personId).name,
              sub: l.daysLate(now) > 0 ? '${Fmt.plural(l.daysLate(now), 'day')} late' : 'Due ${Fmt.dayIn(l.dueAt, now)}',
              trailing: l.daysLate(now) > 0 ? const Pill('Late', tone: PillTone.bad) : null,
              rule: l != out.last,
              onTap: () => context.openLink(AppLink(LinkKind.loan, l.id)),
            ),
        ],
        if (queue.isNotEmpty) ...[
          const SectionHead('Waiting'),
          for (final o in queue)
            CampusRow(
              leading: FaceAvatar.of(campus.people.byId(o.personId)),
              title: campus.people.byId(o.personId).name,
              sub: '${holdLine(campus, o)}. Asked ${Fmt.dayIn(o.at, now)}.',
              rule: o != queue.last,
              onTap: () => context.showPerson(campus.people.byId(o.personId)),
            ),
        ],
        if (out.isEmpty && queue.isEmpty) Padding(padding: const EdgeInsets.only(top: 18), child: Text(before == 0 ? 'Nobody has taken it home yet.' : 'Nobody has it now. It has been lent ${before == 1 ? 'once' : '$before times'} before.', style: T.body.tint(h.inkSoft))),
      ],
    );
  }
}
