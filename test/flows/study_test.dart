import 'package:campus/core/core.dart';
import 'package:campus/features/student/study/focus/focus_page.dart';
import 'package:campus/features/student/study/focus/grove_page.dart';
import 'package:campus/features/student/study/results/grades_page.dart';
import 'package:campus/features/student/study/results/mark_rail.dart';
import 'package:campus/features/student/study/study.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shots.dart';
import '../support/stage.dart';

/// The student's classes, the work to hand in, polls, marks and the grove, where
/// time spent studying grows into trees.
void main() {
  // Before the first page, so the news of new fonts does not reach a test that has just ended.
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadFonts();
  });

  Future<({Campus campus, Session session})> open(
    WidgetTester tester,
    Widget page, {
    bool calm = false,
    Size size = const Size(390, 844),
    double scale = 1,
    DateTime? at,
    void Function(Campus)? before,
  }) async {
    usePhone(tester, size: size);
    final t = testCampus(role: Role.student, at: at);
    before?.call(t.campus);
    await tester.pumpWidget(
      stage(campus: t.campus, session: t.session, calm: calm, textScale: scale, child: page),
    );
    await settle(tester, const Duration(seconds: 1));
    return t;
  }

  Widget linked(String kind, [String? id]) =>
      Builder(builder: (context) => studyPage(context, AppLink(kind, id))!);

  testWidgets('sliding the ruler rewrites the headline and changes no register', (tester) async {
    final t = await open(tester, const StudyTab());
    final before = t.campus.attendance.tally(Cast.student, 'HS204').held;
    expect(find.text('Go to all'), findsNothing);
    final ruler = find
        .byWidgetPredicate((w) => w is Semantics && w.properties.slider == true)
        .first;
    await tester.dragFrom(tester.getTopLeft(ruler) + const Offset(44, 30), const Offset(280, 0));
    await settle(tester);
    expect(find.text('Go to all'), findsOneWidget);
    expect(find.text('Econ is wilting'), findsNothing);
    expect(t.campus.attendance.tally(Cast.student, 'HS204').held, before);
    await tester.tap(find.text('Go to all'));
    await settle(tester);
    expect(find.text('Econ is wilting'), findsWidgets);
  });

  testWidgets('work is handed in once the plane has landed', (tester) async {
    final t = await open(tester, linked(LinkKind.work, 'w-2'));
    await tester.tap(find.text('Hand it in'));
    await settle(tester, const Duration(seconds: 1));
    await tester.tap(find.text('stack_machine_ira.pdf'));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.text('Fold it and send'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(t.campus.work.submission('w-2', Cast.student), isNull);
    await settle(tester, const Duration(seconds: 4));
    expect(t.campus.work.submission('w-2', Cast.student)?.fileName, 'stack_machine_ira.pdf');
    expect(find.text('Hand it in'), findsNothing);
  });

  testWidgets('work is handed in also when somebody scrolls on while it is folded', (tester) async {
    final t = await open(
      tester,
      linked(LinkKind.work, 'w-2'),
      size: const Size(360, 480),
      scale: 1.3,
    );
    await tester.tap(find.text('Hand it in'));
    await settle(tester, const Duration(seconds: 1));
    await tester.ensureVisible(find.text('stack_machine_ira.pdf'));
    await settle(tester, const Duration(milliseconds: 500));
    await tester.tap(find.text('stack_machine_ira.pdf'));
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -2000));
    await settle(tester, const Duration(seconds: 1));
    await tester.tap(find.text('Fold it and send'));
    // The page starts to scroll up to the sheet by itself, and a finger stops it.
    await tester.pump(const Duration(milliseconds: 16));
    final finger = await tester.startGesture(tester.getCenter(find.byType(CustomScrollView)));
    for (var i = 0; i < 12; i++) {
      await finger.moveBy(const Offset(0, -60));
      await tester.pump(const Duration(milliseconds: 40));
    }
    await finger.up();
    await settle(tester, const Duration(seconds: 4));
    expect(t.campus.work.submission('w-2', Cast.student)?.fileName, 'stack_machine_ira.pdf');
  });

  testWidgets('a short pull closes the envelope again, a long one opens it', (tester) async {
    final t = await open(tester, linked(LinkKind.result, 't3'));
    await tester.timedDragFrom(
      const Offset(195, 600),
      const Offset(0, -40),
      const Duration(milliseconds: 600),
    );
    await settle(tester);
    expect(t.campus.exams.opened('t3'), isFalse);
    await tester.timedDragFrom(
      const Offset(195, 650),
      const Offset(0, -300),
      const Duration(milliseconds: 600),
    );
    await settle(tester, const Duration(seconds: 7));
    expect(t.campus.exams.opened('t3'), isTrue);
    expect(find.text('Statement of grades'), findsOneWidget);
  });

  testWidgets('a tap opens the envelope without motion too', (tester) async {
    final t = await open(tester, linked(LinkKind.result, 't3'), calm: true);
    await tester.tapAt(const Offset(195, 500));
    await settle(tester, const Duration(seconds: 1));
    expect(t.campus.exams.opened('t3'), isTrue);
  });

  testWidgets('a vote counts and can be changed', (tester) async {
    final t = await open(tester, linked(LinkKind.poll, 'pl-1'));
    await tester.tap(find.text('Nothing'));
    await settle(tester, const Duration(seconds: 1));
    await tester.tap(find.text('A silent zero'));
    await settle(tester, const Duration(seconds: 1));
    expect(t.campus.polls.byId('pl-1').votes[Cast.student], 3);
    expect(find.text('18 of 36 have answered'), findsOneWidget);
  });

  testWidgets('a poll that closes keeps showing its answers', (tester) async {
    final t = await open(tester, linked(LinkKind.poll), before: (c) => c.polls.close('pl-1'));
    expect(find.textContaining('The poll is closed. Most said “'), findsOneWidget);
    await tester.tap(find.text('Nothing'));
    await settle(tester, const Duration(seconds: 1));
    expect(t.campus.polls.byId('pl-1').votes[Cast.student], isNull);
  });

  testWidgets('a tree is planted when its time is over', (tester) async {
    final t = await open(tester, const FocusPage());
    final trees = t.campus.grove.trees.length;
    final g = await tester.startGesture(const Offset(195, 640));
    await settle(tester, const Duration(seconds: 1));
    await g.up();
    await settle(tester, const Duration(milliseconds: 1500));
    expect(find.text('Skip ahead, just to see it grow'), findsOneWidget);
    t.campus.clock.shift = const Duration(minutes: 24);
    await settle(tester);
    expect(t.campus.grove.trees.length, trees);
    t.campus.clock.shift = const Duration(minutes: 25);
    await settle(tester);
    expect(t.campus.grove.trees.length, trees + 1);
    expect(t.campus.grove.trees.last.$1, 25);
    await tester.tap(find.text('See the grove'));
    await settle(tester, const Duration(seconds: 2));
    expect(find.byType(GrovePage), findsOneWidget);
    // The headline of the grove is about the new tree.
    expect(find.textContaining('25 minutes, today'), findsOneWidget);
  });

  testWidgets('a tree goes on growing while the app is closed', (tester) async {
    final first = testCampus(role: Role.student).campus..grove.begin(25, 'CS201');
    final saved = first.encode(), trees = first.grove.trees.length;
    final t = await open(
      tester,
      const FocusPage(),
      before: (c) => c
        ..decode(saved)
        ..clock.shift = const Duration(minutes: 10),
    );
    expect(find.text('15:00'), findsOneWidget);
    t.campus.clock.shift = const Duration(minutes: 25);
    await settle(tester);
    expect(find.text('It is in the grove'), findsWidgets);
    expect(t.campus.grove.trees.length, trees + 1);
    // A tree that was finished while the app was closed stands in the grove as
    // soon as it opens.
    final later = testCampus(at: DateTime(2026, 7, 14, 11)).campus..decode(saved);
    expect(later.grove.growing, isNull);
    expect(later.grove.trees.length, trees + 1);
    expect(later.grove.trees.last.$2, DateTime(2026, 7, 14, 10, 45));
  });

  testWidgets('leaving early asks once and plants nothing', (tester) async {
    final t = await open(
      tester,
      Builder(
        builder: (context) => CampusButton('Go', onTap: () => context.push(const FocusPage())),
      ),
    );
    final trees = t.campus.grove.trees.length;
    await tester.tap(find.text('Go'));
    await settle(tester, const Duration(seconds: 1));
    final g = await tester.startGesture(const Offset(195, 640));
    await settle(tester, const Duration(seconds: 1));
    await g.up();
    await tester.tap(find.byIcon(Icons.close_rounded));
    await settle(tester, const Duration(seconds: 1));
    await tester.tap(find.text('Stop'));
    await settle(tester, const Duration(seconds: 1));
    expect(find.byType(FocusPage), findsNothing);
    expect(t.campus.grove.growing, isNull);
    expect(t.campus.grove.trees.length, trees);
  });

  testWidgets('turning the dial changes the time', (tester) async {
    await open(tester, const FocusPage());
    expect(find.textContaining('25 min'), findsWidgets);
    final dial = tester.getCenter(
      find.byWidgetPredicate((w) => w is Semantics && w.properties.label == 'How long'),
    );
    final g = await tester.startGesture(dial + const Offset(0, 100));
    await g.moveTo(dial + const Offset(-70, 70));
    await g.moveTo(dial + const Offset(-100, 0));
    await g.up();
    await settle(tester);
    expect(find.textContaining('25 min'), findsNothing);
  });

  testWidgets('what if moves only the prediction', (tester) async {
    final t = await open(tester, const GradesPage(), size: const Size(390, 1500));
    final cgpa = t.campus.exams.cgpa;
    final rail = find.byType(MarkRail).first;
    await tester.tapAt(tester.getTopRight(rail) + const Offset(-24, 24));
    await settle(tester, const Duration(seconds: 1));
    expect(tester.widget<MarkRail>(rail).letter, 'O');
    expect(t.campus.exams.cgpa, cgpa);
  });

  testWidgets('scrolling from a mark rail keeps the mark', (tester) async {
    await open(tester, const GradesPage(), size: const Size(390, 700));
    final page = find.byType(CustomScrollView).first;
    await tester.drag(page, const Offset(0, -420));
    await settle(tester, const Duration(milliseconds: 600));
    final before = [for (final w in tester.widgetList<MarkRail>(find.byType(MarkRail))) w.letter];
    final rail = tester.getRect(find.byType(MarkRail).hitTestable().first);
    // Slow enough to count as a press at first.
    await tester.timedDragFrom(
      rail.centerRight - const Offset(24, 0),
      const Offset(0, -90),
      const Duration(milliseconds: 900),
    );
    await settle(tester, const Duration(milliseconds: 600));
    expect(
      [
        for (final w in tester.widgetList<MarkRail>(find.byType(MarkRail, skipOffstage: false)))
          w.letter,
      ].take(before.length),
      before,
    );
  });

  testWidgets('every link opens a page, known or not', (tester) async {
    for (final (kind, id, words) in const [
      (LinkKind.register, null, '13 Jul to 18 Jul'),
      (LinkKind.register, 'a6@2026-7-14', 'Data Structures'),
      (LinkKind.register, 'nowhere', 'This class is not in the timetable'),
      (LinkKind.work, null, 'Stack machine'),
      (LinkKind.work, 'w-1', 'Linked list toolkit'),
      (LinkKind.work, 'w-99', 'Stack machine'),
      (LinkKind.result, null, 'Grades'),
      (LinkKind.result, 't1', 'Semester 1'),
      (LinkKind.result, 't9', 'Grades'),
      (LinkKind.poll, null, 'What does popping an empty stack cost you?'),
    ]) {
      await open(tester, KeyedSubtree(key: ValueKey((kind, id)), child: linked(kind, id)));
      expect(find.text(words), findsWidgets, reason: '$kind $id');
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('nothing overflows on a small phone with large text', (tester) async {
    for (final page in [
      const StudyTab(),
      linked(LinkKind.register),
      linked(LinkKind.register, 'a8@2026-7-14'),
      linked(LinkKind.work),
      linked(LinkKind.work, 'w-2'),
      linked(LinkKind.result),
      linked(LinkKind.result, 't2'),
      linked(LinkKind.result, 't3'),
      linked(LinkKind.poll),
      const FocusPage(),
      const GrovePage(),
    ]) {
      await open(
        tester,
        KeyedSubtree(key: UniqueKey(), child: page),
        size: const Size(360, 690),
        scale: 1.3,
      );
      if (find.byType(CustomScrollView).evaluate().isNotEmpty) {
        await tester.drag(
          find.byType(CustomScrollView).first,
          const Offset(0, -900),
          warnIfMissed: false,
        );
        await settle(tester, const Duration(milliseconds: 600));
      }
      expect(tester.takeException(), isNull);
    }
  });
}
