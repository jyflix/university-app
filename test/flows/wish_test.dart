import 'package:campus/core/core.dart';
import 'package:campus/features/librarian/desk/desk_page.dart';
import 'package:campus/features/librarian/shelves/add_book_page.dart';
import 'package:campus/features/librarian/wish/wish_page.dart';
import 'package:campus/features/student/errands/library/library_page.dart';
import 'package:campus/features/student/errands/library/wish_form.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shots.dart';
import '../support/stage.dart';

Future<Campus> _open(
  WidgetTester tester,
  Widget page,
  Role role, {
  void Function(Campus c)? before,
  void Function(BuildContext, AppLink)? onLink,
}) async {
  usePhone(tester);
  final t = testCampus(role: role);
  before?.call(t.campus);
  await tester.pumpWidget(
    stage(
      campus: t.campus,
      session: t.session,
      onLink: onLink,
      child: Navigator(
        onGenerateInitialRoutes: (_, _) => [
          MaterialPageRoute<void>(builder: (_) => const SizedBox()),
          MaterialPageRoute<void>(builder: (_) => page),
        ],
      ),
    ),
  );
  await settle(tester);
  return t.campus;
}

Future<void> _tap(WidgetTester tester, Finder it) async {
  if (Scrollable.maybeOf(tester.element(it.last)) != null) {
    await Scrollable.ensureVisible(tester.element(it.last), alignment: .5);
  }
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(it.last);
  await settle(tester);
}

BookWish _miss(Campus c) => c.library.miss(
  title: 'The Guide',
  author: 'R. K. Narayan',
  personId: Cast.student,
  why: 'For the pleasure of it',
);

/// A reader asks the library for a book it does not have.
void main() {
  setUpAll(loadFonts);

  testWidgets('a book that is not found is asked for in three lines', (tester) async {
    final c = await _open(tester, const LibraryPage(), Role.student);
    await _tap(tester, find.bySemanticsLabel('Find a book'));
    await tester.enterText(find.byType(EditableText), 'Guide');
    await settle(tester);
    expect(find.text('Not on these shelves'), findsOneWidget);
    await _tap(tester, find.text('Ask the library to get it'));
    expect(find.byType(WishForm), findsOneWidget);
    // The title is what was searched for, so the form goes on from there.
    if (find.text('Who wrote it?').evaluate().isEmpty) await _tap(tester, find.text('Next'));
    await tester.enterText(find.byType(EditableText).last, 'R. K. Narayan');
    await tester.pump();
    await _tap(tester, find.text('Next'));
    await _tap(tester, find.text('For the pleasure of it'));
    await _tap(tester, find.text('Done'));
    await _tap(tester, find.text('Ask Leela'));
    await settle(tester, const Duration(seconds: 4));
    final w = c.library.wishes.first;
    expect(
      (w.title, w.author, w.why, w.personId),
      ('Guide', 'R. K. Narayan', 'For the pleasure of it', Cast.student),
    );
    expect(c.inbox.of(Cast.librarian).first.link, w.link);
    // Back in the library the slip lies with what was asked for.
    expect(find.text('Leela looks for it. You hear when it is here.'), findsOneWidget);
  });

  testWidgets('the librarian finds it on the desk and says why not', (tester) async {
    final c = await _open(
      tester,
      const DeskPage(),
      Role.librarian,
      before: _miss,
      onLink: (context, link) => context.push(WishPage(link.id!)),
    );
    for (var i = 0; i < 8 && find.text('The Guide').evaluate().isEmpty; i++) {
      await tester.drag(find.byType(CustomScrollView).last, const Offset(0, -260));
      await tester.pump(const Duration(milliseconds: 400));
    }
    await _tap(tester, find.text('The Guide'));
    expect(find.text('Ira asks for a book'), findsOneWidget);
    await _tap(tester, find.text('Not this time'));
    await _tap(tester, find.text('It is out of print.'));
    expect(find.text('Ira was told: “It is out of print.”'), findsOneWidget);
    expect(
      (c.inbox.of(Cast.student).first.title, c.inbox.of(Cast.student).first.body),
      ('The library does not get The Guide', 'It is out of print.'),
    );
    // A second no, or a late yes, changes nothing.
    final w = c.library.wishes.firstWhere((w) => w.title == 'The Guide');
    c.library
      ..turnDown(w.id, 'Again')
      ..fulfil(w.id, c.library.books.first);
    expect(w.refused, 'It is out of print.');
  });

  testWidgets('getting it leads to the card with title and author filled in', (tester) async {
    late final BookWish w;
    await _open(
      tester,
      Builder(builder: (context) => WishPage(w.id)),
      Role.librarian,
      before: (c) => w = _miss(c),
    );
    await _tap(tester, find.text('Get it'));
    final form = tester.widget<AddBookPage>(find.byType(AddBookPage));
    expect((form.title, form.author), ('The Guide', 'R. K. Narayan'));
    expect(find.text('Where does it belong?'), findsOneWidget);
  });

  test('a book that came is kept for whoever missed it', () {
    final c = testCampus().campus, w = _miss(c);
    final b = c.library.addBook(
      title: w.title,
      author: w.author,
      shelf: 'LT 21',
      copies: 2,
      tone: 3,
      height: .7,
      thick: .4,
    );
    c.library.fulfil(w.id, b);
    expect(c.library.wish(w.id), isNull);
    final hold = c.library.queueFor(b.id).single;
    expect((hold.personId, c.library.kept(hold)), (Cast.student, true));
    final mail = c.inbox.of(Cast.student).first;
    expect((mail.title, mail.link), ('The Guide is here', hold.link));
    expect(c.has(mail.link!), isTrue);
    // The librarian need not read about it any more.
    expect(c.inbox.of(Cast.librarian).any((m) => m.link == w.link && !m.read), isFalse);
  });

  test('wishes are saved', () {
    final a = testCampus().campus;
    a.library.turnDown(_miss(a).id, 'Too dear');
    final b = Campus(clock: a.clock, persist: false);
    expect(b.decode(a.encode()), isTrue);
    expect(
      [for (final w in b.library.wishes) (w.id, w.title, w.author, w.why, w.refused)],
      [for (final w in a.library.wishes) (w.id, w.title, w.author, w.why, w.refused)],
    );
  });
}
