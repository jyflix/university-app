import 'package:flutter/services.dart';

import '../../../core/core.dart';
import 'book_page.dart';
import 'spine_maker.dart';

/// A new book as it was filled in on the [AddBookPage]. It is not in the
/// catalogue until [shelve] is called.
class BookDraft {
  const BookDraft({
    required this.title,
    required this.author,
    required this.shelf,
    required this.copies,
    required this.tone,
    required this.height,
    required this.thick,
  });
  final String title;
  final String author;
  final String shelf;
  final int copies;
  final int tone;
  final double height;
  final double thick;

  /// Puts it in the catalogue and returns the new book.
  Book shelve(LibraryStore library) => library.addBook(
    title: title,
    author: author,
    shelf: shelf,
    copies: copies,
    tone: tone,
    height: height,
    thick: thick,
  );
}

/// Opens the card for a new book from anywhere in the app, puts the book in the
/// catalogue and shows its page. Does nothing more when the card is closed.
Future<void> addBookFrom(BuildContext context) async {
  final draft = await context.push<BookDraft>(const AddBookPage());
  if (draft == null || !context.mounted) return;
  final book = draft.shelve(context.campus.library);
  await context.push<void>(BookPage(book.id));
}

/// The card for a new book. The last thing to fill in is the spine, which is
/// pulled into shape. The page closes with a [BookDraft] as its result.
class AddBookPage extends StatefulWidget {
  const AddBookPage({super.key, this.title, this.author});

  /// Title and author, when they are known already from a reader's wish.
  final String? title;
  final String? author;

  @override
  State<AddBookPage> createState() => _AddBookPageState();
}

class _AddBookPageState extends State<AddBookPage> {
  late final _title = TextEditingController(text: widget.title),
      _author = TextEditingController(text: widget.author);
  String? _section;
  int _copies = 1;
  SpineLook _look = const SpineLook(tone: 4, height: .82, thick: .5);
  bool _made = false;

  @override
  void dispose() {
    _title.dispose();
    _author.dispose();
    super.dispose();
  }

  /// The shelf mark for the next book of [section], one after its highest
  /// number.
  String _mark(LibraryStore library, String section) {
    final last = [
      for (final b in library.books)
        if (b.section == section) int.tryParse(b.shelf.split(' ').last) ?? 0,
    ].fold(0, (m, n) => n > m ? n : m);
    return '$section ${'${last + 1}'.padLeft(2, '0')}';
  }

  String? _text(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryStore>();
    final sections = {for (final b in library.books) b.section}.toList()..sort();
    final section = _section;
    final shelf = section == null ? null : _mark(library, section);
    final title = _text(_title), author = _text(_author);
    final short = [LengthLimitingTextInputFormatter(70)];
    return SlipForm(
      title: 'New book',
      paper: Paper.mint,
      form: 'Catalogue card',
      issuer: University.library,
      send: 'Put it on the shelf',
      skipKnown: true,
      steps: [
        SlipStep(
          label: 'Title',
          question: 'What is it called?',
          value: title,
          ask: (_) => CampusField(
            label: 'Title',
            controller: _title,
            hint: 'The Guide',
            capitals: TextCapitalization.words,
            formatters: short,
            onChanged: (_) => setState(() {}),
          ),
        ),
        SlipStep(
          label: 'Written by',
          question: 'Who wrote it?',
          value: author,
          ask: (_) => CampusField(
            label: 'Author',
            controller: _author,
            hint: 'R. K. Narayan',
            capitals: TextCapitalization.words,
            formatters: short,
            onChanged: (_) => setState(() {}),
          ),
        ),
        SlipStep(
          label: 'Shelf',
          question: 'Where does it belong?',
          hint: 'It gets the next free number there.',
          half: true,
          value: shelf,
          auto: true,
          ask: (_) => ChoiceWrap<String>(
            options: {for (final s in sections) s: LibraryStore.sectionName(s)},
            isOn: (s) => s == section,
            onTap: (s) => setState(() => _section = s),
          ),
        ),
        SlipStep(
          label: 'Copies',
          question: 'How many copies?',
          value: '$_copies',
          ask: (_) => Align(
            alignment: Alignment.centerLeft,
            child: Counter(
              value: _copies,
              min: 1,
              max: 12,
              what: 'copies',
              onChanged: (n) => setState(() => _copies = n),
            ),
          ),
        ),
        SlipStep(
          label: 'Spine',
          question: 'What does its spine look like?',
          hint: 'Pull the brass knob until it is the right size.',
          value: _made ? _look.words : null,
          ask: (_) => SpineMaker(
            title: title ?? 'New book',
            author: author ?? '',
            shelf: shelf ?? 'CS 01',
            look: _look,
            onChanged: (look) => setState(() {
              _look = look;
              _made = true;
            }),
          ),
        ),
      ],
      ready: (context) => Text(
        'It goes to ${LibraryStore.sectionName(section!)}, shelf mark $shelf.',
        style: T.body.size(16.5).tint(context.hues.inkSoft),
      ),
      onSend: (context) => Navigator.pop(
        context,
        BookDraft(
          title: title!,
          author: author!,
          shelf: shelf!,
          copies: _copies,
          tone: _look.tone,
          height: _look.height,
          thick: _look.thick,
        ),
      ),
    );
  }
}
