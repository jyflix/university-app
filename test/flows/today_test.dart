import 'package:campus/core/core.dart';
import 'package:campus/features/student/today/today_page.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shots.dart';
import '../support/stage.dart';

/// The student's first tab: the sun can be dragged through the day, and the page
/// tells about the class it stands over.
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadFonts();
  });

  /// At 10:20 on a Tuesday, in the middle of Data Structures. Returns the links
  /// that were opened.
  Future<List<AppLink>> open(WidgetTester tester, {bool calm = false, DateTime? at}) async {
    usePhone(tester);
    final t = testCampus(role: Role.student, at: at);
    final opened = <AppLink>[];
    await tester.pumpWidget(
      stage(
        campus: t.campus,
        session: t.session,
        calm: calm,
        onLink: (_, link) => opened.add(link),
        child: const TodayPage(),
      ),
    );
    await settle(tester);
    return opened;
  }

  /// A point on the sky, right of the clock tower and clear of the headline.
  const sky = Offset(300, 262);
  final looksAway = find.textContaining(RegExp(r'^At \d'));

  testWidgets('dragging the sun tells about the class it stands over', (tester) async {
    await open(tester);
    final g = await tester.startGesture(sky - const Offset(180, 0));
    for (var i = 0; i < 16; i++) {
      await g.moveBy(const Offset(10, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(looksAway, findsOneWidget);
    expect(find.text('Good morning, Ira'), findsNothing);
    await g.up();
    await settle(tester);
    expect(looksAway, findsNothing);
    expect(find.text('Good morning, Ira'), findsOneWidget);
  });

  for (final calm in [false, true]) {
    testWidgets('a tap on the sky visits a class and comes back${calm ? ' without motion' : ''}', (
      tester,
    ) async {
      final opened = await open(tester, calm: calm);
      await tester.tapAt(sky);
      await settle(tester, const Duration(milliseconds: 1500));
      expect(looksAway, findsOneWidget);
      await settle(tester, const Duration(seconds: 4));
      expect(looksAway, findsNothing);
      expect(opened, isEmpty);
    });
  }

  testWidgets('a tap on the headline opens its class', (tester) async {
    final opened = await open(tester);
    await tester.tapAt(const Offset(120, 152));
    await settle(tester, const Duration(milliseconds: 300));
    expect([for (final l in opened) (l.kind, l.id)], [(LinkKind.register, 'a6@2026-7-14')]);
  });

  testWidgets('scrolling from the sky leaves the sun alone', (tester) async {
    await open(tester);
    final g = await tester.startGesture(sky);
    for (var i = 0; i < 10; i++) {
      await g.moveBy(const Offset(1, -12));
      await tester.pump(const Duration(milliseconds: 16));
      expect(looksAway, findsNothing);
    }
    await g.up();
    await settle(tester);
    expect(
      tester.widget<CustomScrollView>(find.byType(CustomScrollView)).controller!.offset,
      greaterThan(80),
    );
  });

  testWidgets('a cancelled day says so', (tester) async {
    usePhone(tester);
    final t = testCampus(role: Role.student, at: DateTime(2026, 7, 14, 8));
    for (final s in t.campus.timetable.sectionDay('CS-2A', t.campus.clock.now)) {
      t.campus.timetable.cancel(s);
    }
    await tester.pumpWidget(stage(campus: t.campus, session: t.session, child: const TodayPage()));
    await settle(tester);
    expect(find.text('No classes today'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
