import '../../../../core/core.dart';

/// The sheet below the book on a [BookRoute]: what the book is about, how many
/// copies are in, and the button that reserves it, leaves the queue or opens the
/// loan slip.
class BookDetails extends StatefulWidget {
  const BookDetails(this.book, {super.key, required this.onBack});
  final Book book;

  /// Puts the book back on the shelf.
  final VoidCallback onBack;

  @override
  State<BookDetails> createState() => _BookDetailsState();
}

class _BookDetailsState extends State<BookDetails> {
  final _scroll = PageScroll();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Reserves the book. On a small phone the slip that then appears lies below
  /// the edge of the screen, so the sheet scrolls down to it.
  void _keep(LibraryStore library) {
    Buzz.thud(context);
    library.reserve(widget.book.id, context.me.id);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: context.motion(Moves.brisk) + const Duration(milliseconds: 1),
          curve: Moves.ease,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final book = widget.book;
    final h = context.hues;
    final media = MediaQuery.of(context);
    final library = context.watch<LibraryStore>();
    final me = context.me;
    final loan = library.openLoansOf(me.id).where((l) => l.bookId == book.id).firstOrNull;
    final free = library.available(book.id);
    final queue = [
      for (final o in library.holds)
        if (o.bookId == book.id) o,
    ];
    final place = queue.indexWhere((o) => o.personId == me.id) + 1;
    final ready = place > 0 && place <= free;
    final back = library.openLoans.where((l) => l.bookId == book.id).firstOrNull?.dueAt;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: media.size.height * .58),
      child: Material(
        color: h.paper,
        shape: const RoundedSuperellipseBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(Corners.sheet)),
        ),
        clipBehavior: Clip.antiAlias,
        // The sheet grows and shrinks with its content, and the book above it
        // moves along.
        child: Resize(
          child: SingleChildScrollView(
            controller: _scroll,
            padding: EdgeInsets.fromLTRB(Gap.page, 22, Gap.page, media.padding.bottom + 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Semantics(header: true, child: Text(book.title, style: T.title.size(24))),
                const SizedBox(height: 4),
                Text(book.author, style: T.body.tint(h.inkSoft)),
                const SizedBox(height: 14),
                Text(
                  book.about.isEmpty ? 'Nobody has written a note about this one yet.' : book.about,
                  style: T.body.size(16.5),
                ),
                const SizedBox(height: 18),
                CopyRow(book, free: free),
                const SizedBox(height: 18),
                Swap(
                  child: Column(
                    key: ValueKey((loan?.id, place, ready)),
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (loan != null) ...[
                        Text(
                          'One of them is with you until ${Fmt.date(loan.dueAt)}.',
                          style: T.body.weight(560),
                        ),
                        const SizedBox(height: 14),
                        CampusButton(
                          'Open the slip',
                          icon: Icons.receipt_long_rounded,
                          onTap: () => context.openLink(AppLink(LinkKind.loan, loan.id)),
                        ),
                      ] else if (place > 0) ...[
                        Slip(
                          paper: Paper.mint,
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                ready
                                    ? 'Kept for ${me.name}'
                                    : 'You are number $place in the queue',
                                style: T.lead.weight(700),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                ready
                                    ? 'At the desk until tomorrow. Bring your card.'
                                    : 'You get a message the moment a copy is back${back == null ? '' : ', around ${Fmt.dayMonth(back)}'}.',
                                style: T.small.weight(560).tint(Hues.slipInkSoft),
                              ),
                            ],
                          ),
                        ),
                        if (ready) ...[
                          const SizedBox(height: 12),
                          Handoff(
                            to: Role.librarian,
                            doing: 'to hand it over',
                            link: queue[place - 1].link,
                          ),
                        ],
                        const SizedBox(height: 12),
                        CampusButton(
                          ready ? 'Let someone else have it' : 'Leave the queue',
                          tone: Tone.quiet,
                          onTap: () {
                            library.unreserve(book.id, me.id);
                            say(
                              context,
                              ready ? 'Back on the shelf' : 'You left the queue',
                              paper: Paper.mint,
                            );
                          },
                        ),
                      ] else
                        CampusButton(
                          free > 0 ? 'Keep it for me' : 'Join the queue',
                          icon: free > 0
                              ? Icons.bookmark_add_rounded
                              : Icons.hourglass_empty_rounded,
                          onTap: () => _keep(library),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                CampusButton('Put it back', tone: Tone.ghost, onTap: widget.onBack),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A row of small spines, one for each copy of a book (eight at most), and the
/// same in words with the shelf mark. Filled spines are in, outlines are out.
class CopyRow extends StatelessWidget {
  const CopyRow(this.book, {super.key, required this.free});
  final Book book;

  /// How many copies are in.
  final int free;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final words = switch (free) {
      0 => switch (book.copies) {
        1 => 'The only copy is out',
        2 => 'Both copies are out',
        final n => 'All $n copies are out',
      },
      _ when free == book.copies => switch (free) {
        1 => 'The only copy is in',
        2 => 'Both copies are in',
        _ => 'All $free copies are in',
      },
      _ => '$free of ${book.copies} copies are in',
    };
    return Row(
      children: [
        ExcludeSemantics(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < book.copies.clamp(0, 8); i++)
                Container(
                  margin: const EdgeInsets.only(right: 3.5),
                  width: 9,
                  height: 30 - (i * 7 % 3) * 2,
                  decoration: BoxDecoration(
                    color: i < free ? h.tone(book.tone) : null,
                    border: i < free ? null : Border.all(color: h.inkFaint, width: 1.4),
                    borderRadius: BorderRadius.circular(2.5),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            '$words. Shelf ${book.shelf.replaceAll(' ', '\u00A0')}.',
            style: T.body.weight(560),
          ),
        ),
      ],
    );
  }
}
