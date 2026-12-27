import 'package:campus/core/core.dart';
import 'package:campus/features/shared/places/places.dart';
import 'package:campus/features/student/errands/errands.dart';
import 'package:campus/features/student/errands/papers/held_paper.dart';

import '../support/shots.dart';
import '../support/stage.dart';
import '../support/tests.dart';

/// The page for [link] at the library, the bus or the registrar, as the app
/// opens it for the student. Null when the link leads somewhere else.
Widget? _page(BuildContext context, AppLink link) =>
    errandsPage(context, link) ?? placesPage(context, link);

/// What a student does at the library, the bus stop and the registrar.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFonts);

  /// Opens [link] and lets links lead to further errands, as the shell does.
  Future<({Campus campus, List<AppLink> followed})> open(
    WidgetTester tester,
    AppLink link, {
    void Function(Campus)? before,
    bool calm = false,
    Size size = const Size(390, 844),
  }) async {
    usePhone(tester, size: size);
    final t = testCampus(role: Role.student);
    before?.call(t.campus);
    final followed = <AppLink>[];
    await tester.pumpWidget(
      stage(
        campus: t.campus,
        session: t.session,
        calm: calm,
        onLink: (context, to) {
          followed.add(to);
          if (_page(context, to) case final page?) {
            Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
          }
        },
        child: Builder(builder: (context) => _page(context, link)!),
      ),
    );
    await settle(tester);
    return (campus: t.campus, followed: followed);
  }

  testWidgets('every kind of errand opens with and without an id', (tester) async {
    for (final link in const [
      AppLink(LinkKind.loan),
      AppLink(LinkKind.trip),
      AppLink(LinkKind.trip, 'r-station'),
      AppLink(LinkKind.trip, 'gone'),
      AppLink(LinkKind.paper),
      AppLink(LinkKind.paper, 'pp-3'),
      AppLink(LinkKind.paper, 'gone'),
    ]) {
      await open(tester, link, calm: true);
      expect(tester.takeException(), isNull, reason: '$link');
      await tester.pumpWidget(const SizedBox());
    }
    final loan = testCampus(role: Role.student).campus.library.loans
        .firstWhere((l) => l.personId == Cast.student && l.returnedAt == null);
    await open(tester, AppLink(LinkKind.loan, loan.id), calm: true);
    expect(tester.takeException(), isNull);
  });

  testWidgets('pulling a book off the shelf and reserving it', (tester) async {
    final t = await open(tester, const AppLink(LinkKind.loan));
    final library = t.campus.library;
    // Any book in sight that is not at home already.
    bool free(Book b) =>
        !library.held(b.id, Cast.student) &&
        !library.loans.any(
          (l) => l.bookId == b.id && l.personId == Cast.student && l.returnedAt == null,
        );
    Finder spine(Book b) => find.bySemanticsLabel(RegExp('^${RegExp.escape(b.title)}, '));
    final book = library.books.firstWhere(
      (b) =>
          free(b) &&
          spine(b).evaluate().isNotEmpty &&
          const Rect.fromLTRB(30, 280, 360, 460).contains(tester.getCenter(spine(b))),
    );
    await tester.dragFrom(tester.getCenter(spine(book)), const Offset(0, 90));
    await settle(tester);
    expect(find.text('Put it back'), findsOneWidget);
    await tester.tap(
      find.byWidgetPredicate(
        (w) => w is CampusButton && (w.label == 'Keep it for me' || w.label == 'Join the queue'),
      ),
    );
    await settle(tester);
    expect(t.campus.library.held(book.id, Cast.student), isTrue);
    // The book that was pulled out by hand goes back into its own gap.
    final gap = tester.getCenter(spine(book));
    await tester.tap(find.text('Put it back'));
    await tester.pump();
    var last = Offset.zero;
    while (find.byType(Book3D).evaluate().isNotEmpty) {
      last = tester.getCenter(find.byType(Book3D));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect((last - gap).distance, lessThan(12));
    expect(find.text('Put it back'), findsNothing);
  }, moves: true);

  testWidgets('a book found by its name grows out of its row and shrinks back into it', (
    tester,
  ) async {
    final t = await open(tester, const AppLink(LinkKind.loan));
    final book = t.campus.library.books[4];
    await tester.tap(find.byIcon(Icons.search_rounded));
    await settle(tester);
    await tester.enterText(find.byType(EditableText), book.title);
    await settle(tester);
    final row = find.descendant(of: find.byType(CampusRow), matching: find.text(book.title));
    final cover = tester.getCenter(
      find.descendant(
        of: find.ancestor(of: row, matching: find.byType(CampusRow)),
        matching: find.byType(BookThumb),
      ),
    );
    await tester.tap(row);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect((tester.getCenter(find.byType(Book3D)) - cover).distance, lessThan(12));
    await settle(tester);
    expect(find.text('Put it back'), findsOneWidget);
    await tester.tap(find.text('Put it back'));
    await tester.pump();
    var last = Offset.zero;
    while (find.byType(Book3D).evaluate().isNotEmpty) {
      last = tester.getCenter(find.byType(Book3D));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect((last - cover).distance, lessThan(12));
  }, moves: true);

  testWidgets('a sign on the road becomes your stop, and boarding puts you on the bus', (
    tester,
  ) async {
    final t = await open(tester, const AppLink(LinkKind.trip, 'r-town'));
    expect(find.textContaining('reaches Clock market'), findsWidgets);
    await tester.drag(find.text('Your stop'), const Offset(0, -260));
    await settle(tester);
    await tester.tap(find.text('Old Town square'));
    await settle(tester);
    expect(find.textContaining('reaches Old Town'), findsWidgets);

    await tester.tap(find.text('I am on this bus'));
    await settle(tester);
    expect(t.campus.transit.trip('r-town').onBoard, contains(Cast.student));
    expect(tester.widget<RoadView>(find.byType(RoadView)).rider?.id, Cast.student);
    await tester.tap(find.text('I got off'));
    await settle(tester);
    expect(t.campus.transit.trip('r-town').onBoard, isNot(contains(Cast.student)));
  });

  testWidgets('tapping the sign itself picks the stop too', (tester) async {
    await open(tester, const AppLink(LinkKind.trip, 'r-town'));
    final road = tester.widget<RoadView>(find.byType(RoadView));
    // Somewhere down the visible road there is a sign that is not picked yet.
    int? tapped;
    await tester.pumpWidget(const SizedBox());
    final t = testCampus(role: Role.student);
    await tester.pumpWidget(
      stage(
        campus: t.campus,
        session: t.session,
        child: RoadView(
          route: road.route,
          progress: .3,
          hour: 10,
          stop: 2,
          inset: road.inset,
          onStop: (i) => tapped = i,
        ),
      ),
    );
    await settle(tester);
    for (var y = 230.0; y < 500 && tapped == null; y += 20) {
      for (var x = 100.0; x < 300 && tapped == null; x += 40) {
        await tester.tapAt(Offset(x, y));
      }
    }
    expect(tapped, isNotNull);
  });

  testWidgets('renewing a loan moves its date', (tester) async {
    final all = testCampus(role: Role.student).campus.library;
    final loan = all.loans.firstWhere(
      (l) =>
          l.personId == Cast.student &&
          l.returnedAt == null &&
          l.renewals == 0 &&
          l.daysLate(DateTime(2026, 7, 14, 10, 20)) <= 0 &&
          !all.holds.any((h) => h.bookId == l.bookId),
    );
    final due = loan.dueAt;
    final t = await open(tester, AppLink(LinkKind.loan, loan.id));
    // The second tap comes while the stamp is still falling.
    await tester.tap(find.textContaining('Renew until'));
    await tester.pump(const Duration(milliseconds: 90));
    await tester.tap(find.textContaining('Renew until'));
    await settle(tester);
    expect(t.campus.library.loan(loan.id).renewals, 1);
    expect(t.campus.library.loan(loan.id).dueAt.isAfter(due), isTrue);
    await tester.tap(find.textContaining('Renew until'));
    await settle(tester);
    expect(t.campus.library.loan(loan.id).renewals, 2);
    expect(find.textContaining('Renew until'), findsNothing);
  });

  testWidgets('the road can be pushed away and comes back to the bus', (tester) async {
    await open(tester, const AppLink(LinkKind.trip, 'r-town'));
    expect(find.bySemanticsLabel('Back to the bus'), findsNothing);
    await tester.dragFrom(const Offset(60, 420), const Offset(0, -160));
    await settle(tester);
    await tester.tap(find.bySemanticsLabel('Back to the bus'));
    await settle(tester);
    expect(find.bySemanticsLabel('Back to the bus'), findsNothing);
  });

  testWidgets('a bus drives to its end and says so', (tester) async {
    final t = await open(tester, const AppLink(LinkKind.trip, 'r-town'));
    final stops = t.campus.transit.route('r-town').stops.length;
    while (t.campus.transit.trip('r-town').status == TripStatus.running) {
      t.campus.transit.arrive('r-town');
      await settle(tester, const Duration(milliseconds: 600));
      expect(tester.takeException(), isNull);
    }
    expect(stops, greaterThan(2));
    expect(find.textContaining('is at the last stop'), findsWidgets);
    expect(find.text('I am on this bus'), findsNothing);
  });

  testWidgets('a transcript is asked for on a slip and lands with the registrar', (tester) async {
    final t = await open(tester, const AppLink(LinkKind.paper));
    await tester.tap(find.text('Transcript'));
    await settle(tester);
    await tester.tap(find.text('An internship'));
    await tester.pump();
    await tester.tap(find.text('Done'));
    await settle(tester);
    await tester.tap(find.text('Tear off and send'));
    await settle(tester, const Duration(seconds: 3));
    final paper = t.campus.papers.of(Cast.student).first;
    expect(
      (paper.kind, paper.why, paper.status),
      (PaperKind.transcript, 'An internship', PaperStatus.asked),
    );
    expect(find.byType(Handoff), findsOneWidget);

    // The registrar seals it while the page is open.
    t.campus.papers.decide(paper.id, seal: true);
    await settle(tester);
    expect(find.byType(HeldPaper), findsOneWidget);
    expect(find.byType(Handoff), findsNothing);
  });

  testWidgets('a name correction carries the spelling and the proof', (tester) async {
    final t = await open(tester, const AppLink(LinkKind.paper), size: const Size(390, 1000));
    await tester.drag(find.text('Transcript'), const Offset(-300, 0));
    await settle(tester);
    await tester.tap(find.text('Name correction'));
    await settle(tester);
    await tester.enterText(find.byType(EditableText), 'Ira Senn');
    await tester.pump();
    await tester.tap(find.text('Next'));
    await settle(tester);
    await tester.tap(find.text('Passport'));
    await settle(tester);
    await tester.tap(find.text('Tear off and send'));
    await settle(tester, const Duration(seconds: 3));
    expect(
      t.campus.papers.of(Cast.student).first.why,
      'It should read Ira Senn, as on the passport.',
    );
  });

  testWidgets('a refused paper is asked for again with what was written', (tester) async {
    for (final (kind, why, seen) in const [
      (PaperKind.transcript, 'An internship', ['An internship']),
      (PaperKind.nameChange, 'It should read Ira Senn, as on the passport.', ['Ira Senn']),
    ]) {
      late PaperRequest paper;
      final t = await open(
        tester,
        const AppLink(LinkKind.paper),
        size: const Size(390, 1200),
        before: (c) {
          paper = c.papers.ask(Cast.student, kind, why);
          c.papers.decide(paper.id, seal: false, reason: 'The bank needs a date on it.');
        },
      );
      await tester.tap(find.text(why).last);
      await settle(tester);
      expect(find.textContaining('The bank needs a date on it.'), findsOneWidget);
      await tester.tap(find.text('Ask again'));
      await settle(tester);
      for (final words in seen) {
        expect(find.text(words), findsWidgets, reason: words);
      }
      while (find.text('Next').evaluate().isNotEmpty || find.text('Done').evaluate().isNotEmpty) {
        await tester.tap(
          find.text('Next').evaluate().isNotEmpty ? find.text('Next') : find.text('Done'),
        );
        await settle(tester);
      }
      await tester.tap(find.text('Tear off and send'));
      await settle(tester, const Duration(seconds: 3));
      final again = t.campus.papers.of(Cast.student).first;
      expect(
        (again.id != paper.id, again.kind, again.why, again.status),
        (true, kind, why, PaperStatus.asked),
      );
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('a sealed paper tilts under the finger and springs back', (tester) async {
    await open(tester, const AppLink(LinkKind.paper, 'pp-3'));
    Matrix4 held() => tester
        .widget<Transform>(
          find.descendant(of: find.byType(HeldPaper), matching: find.byType(Transform)).first,
        )
        .transform;
    final flat = held();
    final g = await tester.startGesture(tester.getCenter(find.byType(HeldPaper)));
    await g.moveBy(const Offset(40, 0));
    await g.moveBy(const Offset(60, 0));
    await tester.pump();
    expect(held(), isNot(flat));
    await g.up();
    await settle(tester, const Duration(seconds: 4));
    expect((held().storage[0] - 1).abs(), lessThan(.001));
  });

  testWidgets('a paper that is shared lands with the guardian', (tester) async {
    final t = await open(tester, const AppLink(LinkKind.paper, 'pp-3'));
    await tester.tap(find.text('Share'));
    await settle(tester);
    await tester.tap(find.text('Gets a copy to look at'));
    await settle(tester);
    final news = t.campus.inbox.of(Cast.guardian).first;
    expect(
      (news.title, news.link),
      ('Ira shares a bonafide certificate', const AppLink(LinkKind.paper, 'pp-3')),
    );
    expect(find.text('Sunil has a copy now'), findsOneWidget);
  });
}
