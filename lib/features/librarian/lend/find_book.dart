import 'dart:async';

import '../../../core/core.dart';
import 'scan_page.dart';

/// Picks a book by its title, writer or shelf, or by scanning its spine.
class FindBook extends StatefulWidget {
  const FindBook({super.key, required this.onPick});
  final ValueChanged<Book> onPick;

  @override
  State<FindBook> createState() => _FindBookState();
}

class _FindBookState extends State<FindBook> {
  String _query = '';

  Future<void> _scan() async {
    final book = await context.push<Book>(const ScanPage());
    if (book == null || !mounted) return;
    // Wait until the scan page has slid away, so that the book is seen
    // landing on the desk.
    if (!context.calm) await Future<void>.delayed(const Duration(milliseconds: 460));
    if (mounted) widget.onPick(book);
  }

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryStore>();
    final asked = _query.trim().isNotEmpty;
    final found = library.search(_query);
    return GlideColumn(
      children: [
        SearchField(hint: 'Title, author or shelf', onChanged: (q) => setState(() => _query = q)),
        const SizedBox(height: 12),
        if (!asked)
          CampusButton(
            'Scan the spine',
            icon: Icons.barcode_reader,
            tone: Tone.quiet,
            onTap: () => unawaited(_scan()),
          )
        else if (found.isEmpty)
          Text('No book like that on the shelves.', style: T.body.tint(context.hues.inkSoft))
        else
          for (final b in found.take(5))
            CampusRow(
              key: ValueKey(b.id),
              leading: BookThumb(b, height: 54),
              title: b.title,
              sub:
                  '${b.shelf}, ${switch (library.available(b.id)) {
                    0 => 'every copy is out',
                    final n => '$n of ${b.copies} in',
                  }}',
              rule: b != found.take(5).last,
              onTap: () => widget.onPick(b),
            ),
      ],
    );
  }
}
