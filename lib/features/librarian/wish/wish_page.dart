import 'dart:async';

import '../../../core/core.dart';
import '../shelves/add_book_page.dart';

/// Books that readers miss on the shelves, newest first. Shows nothing while
/// there are none.
class Wishes extends StatelessWidget {
  const Wishes({super.key});

  @override
  Widget build(BuildContext context) {
    final open = [
      for (final w in context.watch<LibraryStore>().wishes)
        if (w.refused == null) w,
    ];
    if (open.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHead('Book wishes'),
        for (final w in open)
          Padding(
            key: ValueKey(w.id),
            padding: const EdgeInsets.only(bottom: 12),
            child: Press(onTap: () => context.openLink(w.link), give: .98, child: WishSlip(w)),
          ),
      ],
    );
  }
}

/// A wish as it lies on the desk: who misses what, and why.
class WishSlip extends StatelessWidget {
  const WishSlip(this.wish, {super.key, this.whole = false});
  final BookWish wish;

  /// Whether the slip shows everything, as on its own page.
  final bool whole;

  @override
  Widget build(BuildContext context) {
    final who = context.campus.people.byId(wish.personId);
    if (whole) {
      return Slip(
        paper: Paper.mint,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SlipHead(title: 'Book wish', issuer: University.library),
            const SizedBox(height: 12),
            SlipField('Title', wish.title, strong: true),
            const SizedBox(height: 8),
            SlipField('Written by', wish.author),
            if (wish.why.isNotEmpty) ...[const SizedBox(height: 8), SlipField('For', wish.why)],
            const SizedBox(height: 8),
            SlipField('Asked by', '${who.name}, ${Fmt.dayTimeIn(wish.at, context.watchNow())}'),
          ],
        ),
      );
    }
    return Slip(
      paper: Paper.mint,
      lift: .7,
      padding: const EdgeInsets.fromLTRB(14, 13, 16, 14),
      child: Row(
        children: [
          FaceAvatar.of(who, size: 44),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  wish.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: T.lead.weight(700),
                ),
                const SizedBox(height: 2),
                Text(
                  wish.why.isEmpty ? '${who.name} asks for it' : '${who.name}. ${wish.why}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: T.small.weight(560).tint(Hues.slipInkSoft),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          const Icon(Icons.library_add_rounded, size: 22, color: Hues.slipInkSoft),
        ],
      ),
    );
  }
}

/// One wish. The librarian gets the book, writes its card and keeps the first
/// copy for whoever missed it, or says why not.
class WishPage extends StatefulWidget {
  const WishPage(this.id, {super.key});
  final String id;

  @override
  State<WishPage> createState() => _WishPageState();
}

class _WishPageState extends State<WishPage> {
  /// The wish as it was when the page opened. It is kept here because it leaves
  /// the list once it has come true.
  late final BookWish? _wish = context.campus.library.wish(widget.id);
  Book? _got;

  Future<void> _get(BookWish w) async {
    final library = context.campus.library;
    final draft = await context.push<BookDraft>(AddBookPage(title: w.title, author: w.author));
    if (draft == null || !mounted) return;
    final book = draft.shelve(library);
    library.fulfil(w.id, book);
    Buzz.thud(context);
    setState(() => _got = book);
  }

  Future<void> _no(BookWish w, Person who) async {
    final library = context.campus.library;
    final why = await askWhy(
      context,
      title: 'Why not this one?',
      lead: '${who.first} reads your answer.',
      usual: const [
        'The budget for this year is spent.',
        'It is out of print.',
        'We have one much like it on the shelf.',
      ],
    );
    if (why != null) library.turnDown(w.id, why);
  }

  @override
  Widget build(BuildContext context) {
    context.watch<LibraryStore>();
    final w = _wish;
    if (w == null) {
      return const GonePage(
        title: 'Wish',
        line: 'This one has come true already.',
        action: 'Go to the desk',
        link: AppLink(LinkKind.loan),
      );
    }
    final who = context.campus.people.byId(w.personId), got = _got;
    return CampusPage(
      title: got != null
          ? 'It is on the shelf'
          : (w.refused != null ? 'Not this time' : '${who.first} asks for a book'),
      footer: got != null || w.refused != null
          ? CampusButton('Done', onTap: () => Navigator.maybePop(context))
          : Row(
              children: [
                Expanded(
                  flex: 2,
                  child: CampusButton(
                    'Not this time',
                    tone: Tone.quiet,
                    onTap: () => unawaited(_no(w, who)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 3,
                  child: CampusButton(
                    'Get it',
                    icon: Icons.library_add_rounded,
                    onTap: () => unawaited(_get(w)),
                  ),
                ),
              ],
            ),
      children: [
        const SizedBox(height: 4),
        Stamped(
          down: got != null || w.refused != null,
          stamp: got != null
              ? const RubberStamp('BOUGHT', size: 27)
              : const RubberStamp('DECLINED', color: Hues.stampRed, size: 25),
          corner: const Offset(18, 16),
          child: WishSlip(w, whole: true),
        ),
        const SizedBox(height: 18),
        if (got != null) ...[
          Text(
            'Shelf ${got.shelf}. The first copy waits at the desk for ${who.first} until tomorrow.',
            style: T.lead,
          ),
          if (who.id == Cast.student) ...[
            const SizedBox(height: 16),
            const Handoff(to: Role.student, doing: 'to pick it up', link: AppLink(LinkKind.loan)),
          ],
        ] else if (w.refused case final why?)
          Text('${who.first} was told: “$why”', style: T.lead)
        else
          Text(
            'Get it, and you write its card next. ${who.first} hears the moment it stands on the shelf.',
            style: T.body.size(16.5).tint(context.hues.inkSoft),
          ),
      ],
    );
  }
}
