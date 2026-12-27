import 'package:campus/core/core.dart';
import 'package:campus/features/librarian/back/take_back_page.dart';
import 'package:campus/features/librarian/desk/desk_page.dart';
import 'package:campus/features/librarian/lend/lend_page.dart';
import 'package:campus/features/librarian/loan/loan_page.dart';
import 'package:campus/features/librarian/room/room_page.dart';
import 'package:campus/features/librarian/scene/desk_plan.dart';
import 'package:campus/features/librarian/scene/issue_desk.dart';
import 'package:campus/features/librarian/shelves/book_case.dart';
import 'package:campus/features/librarian/shelves/book_page.dart';
import 'package:campus/features/librarian/shelves/shelves_page.dart';
import 'package:campus/features/librarian/shelves/spine_maker.dart';

import '../support/shots.dart';
import '../support/stage.dart';
import '../support/tests.dart';

Future<Campus> _open(
  WidgetTester tester,
  Widget Function(Campus c) page, {
  bool calm = false,
  void Function(Campus c)? first,
  void Function(AppLink)? onLink,
}) async {
  usePhone(tester);
  final t = testCampus(role: Role.librarian);
  first?.call(t.campus);
  // A page under it, so that pages which close themselves have somewhere to go.
  await tester.pumpWidget(
    stage(
      campus: t.campus,
      session: t.session,
      calm: calm,
      onLink: (_, link) => onLink?.call(link),
      child: Navigator(
        onGenerateInitialRoutes: (_, _) => [
          MaterialPageRoute<void>(builder: (_) => const SizedBox()),
          MaterialPageRoute<void>(builder: (_) => page(t.campus)),
        ],
      ),
    ),
  );
  await settle(tester);
  return t.campus;
}

/// Scrolls down to [it] the way a thumb would, and away from the edges.
Future<void> _reach(WidgetTester tester, Finder it) async {
  for (var i = 0; i < 12 && it.evaluate().isEmpty; i++) {
    await tester.dragFrom(const Offset(8, 600), const Offset(0, -260));
    await tester.pump(const Duration(milliseconds: 500));
  }
  if (Scrollable.maybeOf(tester.element(it.last)) != null) {
    await Scrollable.ensureVisible(tester.element(it.last), alignment: .6);
  }
  await settle(tester, const Duration(milliseconds: 400));
}

Future<void> _press(
  WidgetTester tester,
  String text, {
  Duration then = const Duration(seconds: 2),
}) async {
  await _reach(tester, find.text(text));
  await tester.tap(find.text(text).last);
  await settle(tester, then);
}

/// Where a thing on the desk is, on the screen.
Offset _on(WidgetTester tester, Offset Function(DeskPlan p) spot) {
  final desk = tester.widget<IssueDesk>(find.byType(IssueDesk));
  final plan = DeskPlan(
    Size(tester.view.physicalSize.width / tester.view.devicePixelRatio, desk.height),
    desk.clear,
  );
  return plan.px(spot(plan));
}

/// The librarian: lending and taking back at the desk, the reminders, the
/// shelves and the reading room.
void main() {
  setUpAll(loadFonts);

  testWidgets('pulling the stamp onto the slip lends the book that was kept', (tester) async {
    final c = await _open(tester, (_) => const DeskPage());
    expect(find.text('Kept for Rohan'), findsWidgets);
    final from = _on(tester, (p) => p.pad - const Offset(0, 40)),
        to = _on(tester, (p) => p.slip - const Offset(0, 40));
    final hand = await tester.startGesture(from);
    for (var i = 1; i <= 12; i++) {
      await hand.moveTo(Offset.lerp(from, to, i / 12)!);
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(c.library.held('b16', 's-28'), isTrue);
    await hand.up();
    await settle(tester, const Duration(milliseconds: 700));
    final loan = c.library.openLoansOf('s-28').single;
    expect(loan.bookId, 'b16');
    expect(loan.dueAt, DateTime(2026, 7, 28));
    expect(c.library.held('b16', 's-28'), isFalse);
    expect(find.text('Due back 28 Jul'), findsWidgets);
    // The next reader steps up without a tap.
    await settle(tester, const Duration(seconds: 4));
    expect(find.text('Back from Ira'), findsWidgets);
  }, moves: true);

  testWidgets('letting go of the stamp too early lends nothing', (tester) async {
    final c = await _open(tester, (_) => const DeskPage());
    final n = c.library.loans.length;
    await tester.dragFrom(_on(tester, (p) => p.pad - const Offset(0, 40)), const Offset(-20, -30));
    await settle(tester);
    expect(c.library.loans.length, n);
    expect(find.text('Kept for Rohan'), findsWidgets);
  });

  testWidgets('a book pushed through the slit is back on the shelf', (tester) async {
    final c = await _open(tester, (_) => const DeskPage(), first: (c) => c.library.holds.clear());
    expect(find.text('Back from Ira'), findsWidgets);
    await tester.dragFrom(_on(tester, (p) => p.book), const Offset(-110, 0));
    await settle(tester, const Duration(milliseconds: 600));
    expect(c.library.loan('ln-1').out, isFalse);
    await settle(tester, const Duration(seconds: 3));
    expect(find.text('4 books are late'), findsWidgets);
  });

  testWidgets('everything works the same when motion is turned down', (tester) async {
    final c = await _open(tester, (_) => const DeskPage(), calm: true);
    await _press(tester, 'Stamp 28 Jul');
    expect(c.library.openLoansOf('s-28'), hasLength(1));
    expect(find.textContaining('Due back 28 Jul. Rohan has'), findsOneWidget);
    await _press(tester, 'Take it back');
    expect(c.library.loan('ln-1').out, isFalse);
    expect(find.textContaining('Back on the shelf. '), findsOneWidget);
    await settle(tester, const Duration(seconds: 3));
  });

  testWidgets('late readers are reminded one by one, then all', (tester) async {
    final c = await _open(tester, (_) => const DeskPage(), calm: true);
    int told() => c.library.overdue
        .where((l) => c.inbox.of(l.personId).any((i) => i.link == AppLink(LinkKind.loan, l.id)))
        .length;
    expect(told(), 0);
    await _reach(tester, find.bySemanticsLabel('Remind Manav'));
    await tester.tap(find.bySemanticsLabel('Remind Manav'));
    await settle(tester);
    expect(told(), 1);
    expect(find.text('Remind all 3'), findsOneWidget);
    await _press(tester, 'Remind all 3');
    expect(told(), 4);
    expect(find.textContaining('Remind all'), findsNothing);
  });

  testWidgets('any book goes to any reader, by name and by scanner', (tester) async {
    final c = await _open(tester, (_) => const LendPage());
    await tester.enterText(find.byType(EditableText).first, 'Jai Shetty');
    await settle(tester);
    await tester.tap(find.widgetWithText(CampusRow, 'Jai Shetty'));
    await settle(tester);
    expect(find.text('For Jai'), findsWidgets);
    await _press(tester, 'Scan the spine');
    await tester.tap(find.bySemanticsLabel('Poor Economics'));
    await settle(tester, const Duration(seconds: 5));
    await tester.tap(find.text('Stamp 28 Jul'));
    await settle(tester, const Duration(seconds: 5));
    expect(c.library.openLoansOf('s-12').any((l) => l.bookId == 'b7'), isTrue);
    expect(find.text('Lend another'), findsOneWidget);
  });

  testWidgets('it says why a book cannot go, and offers the queue', (tester) async {
    final c = await _open(
      tester,
      (c) => LendPage(who: c.people.byId('s-12'), book: c.library.book('b4')),
      calm: true,
    );
    expect(find.textContaining('Every copy is out'), findsOneWidget);
    expect(
      tester.widget<CampusButton>(find.widgetWithText(CampusButton, 'Stamp 28 Jul')).onTap,
      isNull,
    );
    await _press(tester, 'Put them in the queue');
    expect(c.library.held('b4', 's-12'), isTrue);
  });

  testWidgets('when every copy is out, somebody can wait for one, and change their mind', (
    tester,
  ) async {
    final c = await _open(
      tester,
      (_) => const BookPage('b4'),
      calm: true,
      first: (c) => c.library.holds.clear(),
    );
    await tester.tap(find.text('Put someone in the queue'));
    await settle(tester);
    await tester.enterText(find.byType(TextField), 'Jai Shetty');
    await settle(tester);
    await tester.tap(find.text('Jai Shetty').last);
    await settle(tester);
    expect(c.library.held('b4', 's-12'), isTrue);
    await _reach(tester, find.text('Waiting'));
    expect(find.text('Waiting'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Take Jai off the queue'));
    await settle(tester);
    await tester.tap(find.text('Take them off'));
    await settle(tester);
    expect(c.library.holds, isEmpty);
    expect(find.text('Waiting'), findsNothing);
  });

  testWidgets('the last copy stays with whoever it is kept for', (tester) async {
    await _open(
      tester,
      (c) => LendPage(who: c.people.byId('s-12'), book: c.library.book('b16')),
      calm: true,
    );
    expect(find.text('The last copy is kept for Rohan.'), findsOneWidget);
  });

  testWidgets('a late book is settled as it comes back', (tester) async {
    final c = await _open(tester, (c) => const TakeBackPage(), calm: true);
    await _press(tester, 'India After Gandhi');
    expect(find.text('15 days at ₹2 a day is ₹30.'), findsOneWidget);
    await tester.tap(find.text('Take ₹30 and the book'));
    await settle(tester);
    expect(c.library.loan('ln-6').out, isFalse);
    expect(c.library.loan('ln-6').finePaid, isTrue);
  });

  testWidgets('a fine left open is settled later on the slip', (tester) async {
    final c = await _open(tester, (c) => TakeBackPage(loan: c.library.loan('ln-4')), calm: true);
    await _press(tester, 'Pays later');
    await tester.tap(find.text('Take it back').last);
    await settle(tester);
    expect(c.library.loan('ln-4').finePaid, isFalse);
    Navigator.of(tester.element(find.byType(TakeBackPage)))
        .push(MaterialPageRoute<void>(builder: (_) => const LoanPage('ln-4')))
        .ignore();
    await settle(tester);
    await _press(tester, 'Take ₹16');
    expect(c.library.loan('ln-4').finePaid, isTrue);
    expect(find.text('Take ₹16'), findsNothing);
  });

  testWidgets('a loan is renewed for its reader until the rules say stop', (tester) async {
    final c = await _open(tester, (_) => const LoanPage('ln-1'));
    await _press(tester, 'Renew for Ira');
    await _press(tester, 'Renew for Ira');
    expect(c.library.loan('ln-1').renewals, 2);
    expect(find.text('Renew for Ira'), findsNothing);
    expect(find.textContaining('Renewed twice'), findsOneWidget);
  });

  testWidgets('a new book keeps the spine it was given and takes its place', (tester) async {
    final c = await _open(tester, (_) => const ShelvesPage());
    final n = c.library.books.length;
    await tester.tap(find.bySemanticsLabel('Add a book'));
    await settle(tester);
    await tester.enterText(find.byType(EditableText), 'The Hungry Tide');
    await tester.pump();
    await tester.tap(find.text('Next'));
    await settle(tester);
    await tester.enterText(find.byType(EditableText), 'Amitav Ghosh');
    await tester.pump();
    await tester.tap(find.text('Next'));
    await settle(tester);
    await _press(tester, 'Literature');
    await _reach(tester, find.bySemanticsLabel('Teal cloth'));
    await tester.tap(find.bySemanticsLabel('Teal cloth'));
    await settle(tester);
    expect(find.byType(SpineMaker), findsOneWidget);
    await tester.tap(find.text('Done'));
    await settle(tester);
    await tester.tap(find.text('Put it on the shelf'));
    await settle(tester, const Duration(milliseconds: 3000));
    await settle(tester);
    expect(c.library.books.length, n + 1);
    final b = c.library.books.first;
    expect((b.title, b.author, b.shelf, b.tone), ('The Hungry Tide', 'Amitav Ghosh', 'LT 15', 2));
    expect(
      find.descendant(
        of: find.byType(BookCase),
        matching: find.bySemanticsLabel('The Hungry Tide, 1 of 1 in'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('search leaves only the books that match', (tester) async {
    await _open(tester, (_) => const ShelvesPage(), calm: true);
    await tester.enterText(find.byType(EditableText), 'mathematics');
    await settle(tester);
    expect(find.bySemanticsLabel(RegExp(r' of \d+ in$')), findsNWidgets(2));
    await tester.enterText(find.byType(EditableText), 'zebra');
    await settle(tester);
    expect(find.text('An empty shelf'), findsOneWidget);
  });

  testWidgets('a seat is freed, closing is posted, and the lights go out', (tester) async {
    final c = await _open(tester, (_) => const RoomPage());
    final seat = c.library.seats.keys.first, n = c.library.seatsTaken;
    await tester.tap(find.bySemanticsLabel(RegExp('^Seat ${seatName(seat)},')));
    await settle(tester);
    await _press(tester, 'Free ${seatName(seat)}');
    expect((c.library.seatsTaken, c.library.seats.containsKey(seat)), (n - 1, false));
    await _press(tester, 'Say we close in 15 minutes');
    expect(c.board.notices.first.body, contains('10:35\u00A0am'));
    expect(find.text('Everyone has been told'), findsOneWidget);
    // The page goes back up by itself, so that the lamps are seen going out.
    await _press(tester, 'Lights out');
    await tester.tap(find.text('Turn them off'));
    await settle(tester, const Duration(milliseconds: 1500));
    expect(find.byType(ReadingRoomPicture).hitTestable(), findsOneWidget);
    await settle(tester, const Duration(seconds: 3));
    expect(c.library.seats, isEmpty);
    expect(find.text('Closed for the night.'), findsOneWidget);
    expect(find.text('The lamps are out and the cat has the room.'), findsOneWidget);
    // Somebody who comes back to the room finds it as they left it.
    Navigator.of(tester.element(find.byType(RoomPage)))
        .pushReplacement(
          MaterialPageRoute<void>(builder: (_) => const RoomPage(key: ValueKey('again'))),
        )
        .ignore();
    await settle(tester);
    expect(find.text('Closed for the night.'), findsOneWidget);
    await _press(tester, 'Open the room again');
    await settle(tester, const Duration(seconds: 5));
    expect(find.text('Nobody here. 0 of 48 seats taken.'), findsOneWidget);
  });
}
