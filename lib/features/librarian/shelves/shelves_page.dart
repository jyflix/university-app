import 'dart:async';

import '../../../core/core.dart';
import 'add_book_page.dart';
import 'book_case.dart';
import 'book_page.dart';
import 'shelf_flow.dart';

enum _Show { all, out, late, wanted }

/// The whole collection in its bookcase, with a search and a choice of what to
/// show. New books are added here.
class ShelvesPage extends StatefulWidget {
  const ShelvesPage({super.key});

  @override
  State<ShelvesPage> createState() => _ShelvesPageState();
}

class _ShelvesPageState extends State<ShelvesPage> {
  final _search = TextEditingController();
  final _scroll = PageScroll();
  final _case = GlobalKey();
  _Show _show = _Show.all;
  String? _arriving;

  @override
  void dispose() {
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final draft = await context.push<BookDraft>(const AddBookPage());
    if (draft == null || !mounted) return;
    // Wait until the case is on screen again before the new book goes in.
    await Future<void>.delayed(context.motion(const Duration(milliseconds: 380)));
    if (!mounted) return;
    _search.clear();
    setState(() {
      _show = _Show.all;
      _arriving = draft.shelve(context.campus.library).id;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _bringUp());
  }

  /// Scrolls to the shelf the new book stands on.
  void _bringUp() {
    final box = _case.currentContext?.findRenderObject() as RenderBox?;
    if (!mounted || box == null || !_scroll.hasClients) return;
    final library = context.campus.library;
    final spot = ShelfFlow(
      library,
      library.books,
      width: box.size.width,
      scale: BookCase.scaleOf(context),
    ).of(_arriving!);
    if (spot == null) return;
    final y =
        box.localToGlobal(Offset.zero).dy +
        _scroll.offset +
        spot.box.center.dy -
        MediaQuery.sizeOf(context).height * .45;
    final to = y.clamp(0.0, _scroll.position.maxScrollExtent);
    context.calm
        ? _scroll.jumpTo(to)
        : unawaited(
            _scroll.animateTo(to, duration: const Duration(milliseconds: 420), curve: Moves.ease),
          );
  }

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final library = context.watch<LibraryStore>();
    final now = context.watchNow();
    final out = library.openLoans;
    final books = [
      for (final b in library.search(_search.text))
        if (switch (_show) {
          _Show.all => true,
          _Show.out => out.any((l) => l.bookId == b.id),
          _Show.late => out.any((l) => l.bookId == b.id && l.daysLate(now) > 0),
          _Show.wanted => library.holds.any((o) => o.bookId == b.id),
        })
          b,
    ];
    final copies = library.books.fold(0, (s, b) => s + b.copies);
    return CampusPage(
      title: 'Shelves',
      controller: _scroll,
      actions: [
        RoundButton(Icons.add_rounded, label: 'Add a book', onTap: () => unawaited(_add())),
      ],
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: Gap.page),
          sliver: SliverList.list(
            children: [
              Text(
                '${copies - out.length} of $copies books are in, ${out.length} are with readers.',
                style: T.body.size(16).tint(h.inkSoft),
              ),
              const SizedBox(height: 14),
              SearchField(
                controller: _search,
                hint: 'Title, author or shelf',
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              ChoiceWrap<_Show>(
                scroll: true,
                options: const {
                  _Show.all: 'All',
                  _Show.out: 'Out',
                  _Show.late: 'Late',
                  _Show.wanted: 'Waited for',
                },
                isOn: (s) => s == _show,
                onTap: (s) => setState(() => _show = s),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
        SliverToBoxAdapter(
          child: books.isEmpty
              ? Padding(
                  padding: const EdgeInsets.fromLTRB(Gap.page, 30, Gap.page, 0),
                  child: EmptyState(
                    title: 'An empty shelf',
                    line: _search.text.trim().isEmpty
                        ? 'No book is in that state now.'
                        : 'Nothing here is called that. Try a word from the title.',
                    compact: true,
                  ),
                )
              : BookCase(
                  books,
                  key: _case,
                  arriving: _arriving,
                  onOpen: (b) => unawaited(context.push(BookPage(b.id))),
                ),
        ),
        if (books.isNotEmpty)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(Gap.page, 14, Gap.page, 0),
            sliver: SliverToBoxAdapter(
              child: Text(
                'A light dot is a copy in the library, a dark one is out. A mint card shows who brings the next one back.',
                style: T.small.tint(h.inkSoft),
              ),
            ),
          ),
      ],
    );
  }
}
