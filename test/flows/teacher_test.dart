import 'package:campus/core/core.dart';
import 'package:campus/features/teacher/ask/ask_page.dart';
import 'package:campus/features/teacher/ask/poll_page.dart';
import 'package:campus/features/teacher/marking/marking_tab.dart';
import 'package:campus/features/teacher/marking/pile_page.dart';
import 'package:campus/features/teacher/marking/post_form.dart';
import 'package:campus/features/teacher/marking/sheet.dart';
import 'package:campus/features/teacher/marking/work_page.dart';
import 'package:campus/features/teacher/people/pick_page.dart';
import 'package:campus/features/teacher/register/register_page.dart';
import 'package:campus/features/teacher/teacher_module.dart';
import 'package:campus/features/teacher/today/today_page.dart';
import 'package:campus/features/teacher/word/word_form.dart';

import '../support/shots.dart';
import '../support/stage.dart';
import '../support/tests.dart';

const _now = 'a6@2026-7-14';

Future<Campus> _open(
  WidgetTester tester,
  Widget child, {
  bool calm = false,
  Size size = const Size(390, 844),
}) async {
  usePhone(tester, size: size);
  final t = testCampus(role: Role.teacher);
  // A page under it, so that pages which close themselves have somewhere to go.
  await tester.pumpWidget(
    stage(
      campus: t.campus,
      session: t.session,
      calm: calm,
      child: Navigator(
        onGenerateInitialRoutes: (_, _) => [
          MaterialPageRoute<void>(builder: (_) => const SizedBox()),
          MaterialPageRoute<void>(builder: (_) => child),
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
    await tester.drag(find.byType(CustomScrollView).last, const Offset(0, -260));
    await tester.pump(const Duration(milliseconds: 500));
  }
  if (Scrollable.maybeOf(tester.element(it.last)) != null) {
    await Scrollable.ensureVisible(tester.element(it.last), alignment: .5);
  }
  await tester.pump(const Duration(milliseconds: 50));
}

Future<void> _press(WidgetTester tester, String text) async {
  await _reach(tester, find.text(text));
  await tester.tap(find.text(text).last);
  await settle(tester);
}

/// Megha has a doctor's note for today, so the register has her excused.
const _ill = 's-17';

/// The teacher: the register, the timetable, questions to the class and the pile
/// of work to mark.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFonts);

  testWidgets('a sweep marks a bench, a tap changes one, the button does the rest', (tester) async {
    final c = await _open(tester, const TeacherToday());
    final s = c.timetable.sessionById(_now)!;
    // An iPhone keeps the outermost twenty pixels for the swipe back.
    final g = await tester.startGesture(const Offset(22, 392));
    for (var x = 22.0; x <= 372; x += 10) {
      await g.moveTo(Offset(x, 392));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await g.up();
    await tester.pump(const Duration(milliseconds: 400));
    final marks = {...c.attendance.registerFor(s).marks};
    expect(marks.remove(_ill), Mark.excused);
    expect(marks.length, inInclusiveRange(7, 9));
    expect(marks.values, everyElement(Mark.present));

    await tester.tapAt(const Offset(30, 392));
    await settle(tester);
    expect(c.attendance.registerFor(s).count(Mark.late), 1);

    await _press(tester, 'Everyone else is here');
    expect(c.attendance.registerFor(s).marks.length, 36);
    expect(c.attendance.registerFor(s).submitted, isFalse);
    await _press(tester, 'Close the register');
    expect(c.attendance.registerFor(s).submitted, isTrue);
    expect(find.text('35 of 36 came'), findsOneWidget);
  });

  for (final calm in [false, true]) {
    testWidgets('a second tap on Close the register hits nothing${calm ? ', calm' : ''}', (
      tester,
    ) async {
      final c = await _open(tester, const TeacherToday(), calm: calm);
      final s = c.timetable.sessionById(_now)!;
      await _press(tester, 'Everyone else is here');
      final at = tester.getCenter(find.text('Close the register'));
      for (var i = 0; i < 4; i++) {
        await tester.tapAt(at);
        await tester.pump(const Duration(milliseconds: 90));
      }
      await settle(tester);
      expect(c.attendance.registerFor(s).submitted, isTrue);
      // The pile of slips has moved up to where the button was. The extra taps have
      // not spread it out, and now it can be tapped.
      expect(find.text('Spread out all 6'), findsOneWidget);
      await tester.tap(find.text('Register, CS-4A'), warnIfMissed: false);
      await settle(tester);
      expect(find.text('Spread out all 6'), findsNothing);
    });
  }

  testWidgets('a second tap in the larger hall does not leave it', (tester) async {
    final c = await _open(tester, const RegisterPage(_now));
    await _press(tester, 'Everyone else is here');
    final at = tester.getCenter(find.text('Close the register'));
    await tester.tapAt(at);
    await tester.pump(const Duration(milliseconds: 90));
    await tester.tapAt(at);
    await settle(tester);
    expect(c.attendance.registerFor(c.timetable.sessionById(_now)!).submitted, isTrue);
    expect(find.byType(RegisterPage), findsOneWidget);
    await _press(tester, 'Done');
    expect(find.byType(RegisterPage), findsNothing);
  });

  testWidgets('a long press names someone and sets their mark', (tester) async {
    final c = await _open(tester, const RegisterPage(_now), calm: true);
    await tester.longPressAt(const Offset(35, 600));
    await settle(tester);
    await _press(tester, 'Excused');
    expect(c.attendance.registerFor(c.timetable.sessionById(_now)!).marks.values, [
      Mark.excused,
      Mark.excused,
    ]);
  });

  testWidgets('the list and the hall share one register', (tester) async {
    final c = await _open(tester, const RegisterPage(_now, asList: true));
    await tester.tap(find.byIcon(Icons.close_rounded).at(1));
    await settle(tester);
    expect(c.attendance.registerFor(c.timetable.sessionById(_now)!).count(Mark.absent), 1);
    await tester.tap(find.bySemanticsLabel('Show the hall'));
    await settle(tester);
    expect(find.text('2 away'), findsOneWidget);
  });

  testWidgets('a class moves, comes back, and is cancelled', (tester) async {
    final c = await _open(tester, const TeacherToday());
    ClassSession s() => c.timetable.teacherDay(Cast.teacher, c.clock.now).last;
    final home = s().room;
    await _press(tester, 'CS-2B, Data Structures');
    await _press(tester, 'Move it to another room');
    await tester.tap(
      find.descendant(of: find.byType(ChoiceWrap<String>), matching: find.byType(Text)).first,
    );
    await settle(tester);
    await tester.tap(find.textContaining('Move to '));
    await settle(tester);
    expect(s().room, isNot(home));
    await _press(tester, 'CS-2B, Data Structures');
    await _press(tester, 'Put it back');
    expect(s().room, home);
    await _press(tester, 'CS-2B, Data Structures');
    await _press(tester, 'Cancel this class');
    expect(s().cancelled, isFalse);
    await _press(tester, 'Cancel the class');
    expect(s().cancelled, isTrue);
  });

  testWidgets('the week shows who stands in, and lets a class be cancelled', (tester) async {
    final c = await _open(tester, const TeacherToday());
    final thursday = c.timetable.sessionById('a17@2026-7-16')!;
    c.timetable.substitute(thursday, 'p-arvind');
    await _press(tester, 'Week');
    expect(find.textContaining('17 classes.'), findsOneWidget);
    expect(find.text(c.people.byId('p-arvind').first), findsOneWidget);
    await tester.tap(find.bySemanticsLabel(RegExp('Algorithm Design, CS-4A, Friday')));
    await settle(tester);
    await _press(tester, 'Cancel this class');
    await _press(tester, 'Cancel the class');
    expect(c.timetable.sessionById('c5@2026-7-17')!.cancelled, isTrue);
    expect(find.text('off'), findsOneWidget);
    expect(find.textContaining('16 classes, 1 cancelled.'), findsOneWidget);
    // The message about it has to leave before the test ends.
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('a word to one class reaches that class and nobody else', (tester) async {
    final c = await _open(tester, const ClassWordForm('CS-2B'));
    final student = c.people.byId(Cast.student), guardian = c.people.byId(Cast.guardian);
    int news(Person p) => c.inbox.of(p.id).where((m) => m.link?.kind == LinkKind.notice).length;
    final before = (news(student), news(guardian));
    Future<void> write(String title, String section, String to) async {
      await tester.tap(find.text(title));
      await settle(tester);
      await tester.tap(find.text('Next'));
      await settle(tester);
      await tester.tap(
        find.descendant(of: find.byType(ChoiceBar<String>), matching: find.text(section)),
      );
      await settle(tester);
      await tester.tap(find.text(to));
      await settle(tester);
      await tester.tap(find.text('Tell $section'));
      await settle(tester, const Duration(seconds: 4));
    }

    await write('I am ten minutes late', 'CS-2B', 'The class');
    expect(c.board.notices.first.section, 'CS-2B');
    expect((news(student), news(guardian)), before);
    expect(c.board.noticesFor(student).any((n) => n.section == 'CS-2B'), isFalse);

    await tester.pumpWidget(const SizedBox());
    final d = await _open(tester, const ClassWordForm('CS-2B'));
    await write('Bring your laptops tomorrow', 'CS-2A', 'The class and their guardians');
    for (final p in [student, guardian]) {
      expect(d.inbox.of(p.id).first.title, 'Bring your laptops tomorrow');
      expect(d.board.noticesFor(p).any((n) => n.section == 'CS-2A'), isTrue);
    }
  });

  testWidgets('everyone gets one turn before anyone gets two', (tester) async {
    await _open(tester, const PickPage('CS-2A', seed: 2), calm: true);
    // Everyone but Megha, who is ill.
    for (var i = 1; i <= 35; i++) {
      await tester.tap(find.textContaining('Pick someone'));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.textContaining('$i of 36 had'), findsOneWidget);
    }
    await tester.tap(find.textContaining('Pick someone'));
    await settle(tester);
    expect(find.textContaining('1 of 36 had'), findsOneWidget);
  });

  testWidgets('a question goes out in one tap, and stops', (tester) async {
    final c = await _open(tester, const AskPage(section: 'CS-2A'));
    await _press(tester, 'Did that make sense?');
    final poll = c.polls.liveFor('CS-2A')!;
    expect(poll.question, 'Did that make sense?');
    expect(c.polls.byId('pl-1').open, isFalse);
    c.polls.vote(poll.id, Cast.student, 0);
    await settle(tester);
    expect(find.text('1 of 36 answered'), findsOneWidget);
    await _press(tester, 'Stop and show the result');
    expect(c.polls.byId(poll.id).open, isFalse);
  });

  testWidgets('a question says who makes up the answers', (tester) async {
    await _open(tester, const PollPage('pl-1'));
    expect(find.textContaining('This phone makes up the answers, all'), findsOneWidget);
    tester.element(find.byType(PollPage)).session.live = false;
    await settle(tester);
    expect(find.text('Living campus is off in the settings. Only Ira can answer.'), findsOneWidget);
  });

  testWidgets('without Ira in the class every answer is made up', (tester) async {
    final c = await _open(tester, const AskPage(section: 'CS-4A'));
    await _press(tester, 'How is the pace?');
    expect(c.polls.liveFor('CS-4A'), isNotNull);
    expect(find.text('This phone makes up the answers.'), findsOneWidget);
  });

  testWidgets('a written question needs two different answers', (tester) async {
    final c = await _open(tester, const AskPage(section: 'CS-4A'));
    final fields = find.byType(EditableText);
    await _reach(tester, find.text('Add an answer'));
    await tester.enterText(fields.at(0), 'Is greedy enough here?');
    await tester.enterText(fields.at(1), 'Yes');
    await tester.enterText(fields.at(2), 'Yes');
    await tester.pump();
    await tester.tap(find.text('Ask CS-4A'));
    await settle(tester);
    expect(c.polls.liveFor('CS-4A'), isNull);
    await tester.enterText(fields.at(2), 'No');
    await tester.pump();
    await _press(tester, 'Ask CS-4A');
    expect(c.polls.liveFor('CS-4A')!.options, ['Yes', 'No']);
    expect(find.byType(PollPage), findsOneWidget);
  });

  testWidgets('marking: a sheet needs a score, then a throw finishes it', (tester) async {
    final c = await _open(tester, const PilePage('w-2'));
    final first = (c.work.unmarked('w-2')..sort((a, b) => a.at.compareTo(b.at))).first.studentId;
    const from = Offset(190, 380);
    await tester.flingFrom(from, const Offset(220, 10), 1400);
    await settle(tester);
    expect(c.work.unmarked('w-2').length, 21);

    // The ruler is flicked one way or the other, and rests on a whole mark.
    await tester.dragFrom(const Offset(195, 660), const Offset(-120, 0));
    await settle(tester);
    await _press(tester, 'Clean work');
    await tester.flingFrom(from, const Offset(220, 10), 1400);
    await settle(tester);
    final s = c.work.submission('w-2', first)!;
    expect(s.score, greaterThan(10));
    expect(s.feedback, 'Clean work.');
    expect(c.work.unmarked('w-2').length, 20);

    // To the left means later, and nothing is marked. The next sheet lies
    // where the last one lay.
    final lay = tester.getRect(find.byType(WorkSheet).last);
    await tester.flingFrom(from, const Offset(-220, 0), 1400);
    await settle(tester);
    expect(c.work.unmarked('w-2').length, 20);
    expect(tester.getRect(find.byType(WorkSheet).last), lay);
  });

  testWidgets('a sheet that is taken back is pulled off the pile, also out of a hand', (
    tester,
  ) async {
    final c = await _open(tester, const PilePage('w-2'));
    final pile = c.work.unmarked('w-2')..sort((a, b) => a.at.compareTo(b.at));
    Finder sheet(int i) => find.byWidgetPredicate((w) => w is WorkSheet && w.submission == pile[i]);
    double top(int i) => tester.getRect(sheet(i)).top;
    final lay = top(0);
    final hand = await tester.startGesture(const Offset(190, 380));
    for (var i = 0; i < 6; i++) {
      await hand.moveBy(const Offset(10, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    c.work.withdraw('w-2', pile[0].studentId);
    await tester.pump();
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    // The sheet is flying out, and the next one is seen under it.
    expect(top(0), lessThan(lay - 200));
    expect(find.text(c.people.byId(pile[1].studentId).name), findsOneWidget);
    await settle(tester);
    await hand.up();
    await settle(tester);
    expect(sheet(0), findsNothing);
    expect(top(1), closeTo(lay, 1));
    // When a sheet further down the pile goes, nothing moves.
    c.work.withdraw('w-2', pile[6].studentId);
    await settle(tester);
    expect(top(1), closeTo(lay, 1));
  }, moves: true);

  testWidgets('a mark counts also when the page is left at once, and only that page goes', (
    tester,
  ) async {
    late String who;
    final c = await _open(
      tester,
      Builder(
        builder: (context) => Press(
          onTap: () => context.push(PilePage('w-2', only: who)),
          child: const Text('Under it'),
        ),
      ),
    );
    who = c.work.unmarked('w-2').first.studentId;
    await tester.tap(find.text('Under it'));
    await settle(tester);
    await tester.tap(find.bySemanticsLabel('One mark more'));
    await settle(tester);
    await tester.tap(find.textContaining('Give '));
    await tester.pump(const Duration(milliseconds: 700));
    await tester.tap(find.bySemanticsLabel('Back'));
    await settle(tester);
    expect(c.work.submission('w-2', who)!.score, isNotNull);
    expect(find.text('Under it').hitTestable(), findsOneWidget);
  });

  testWidgets('the whole pile ends in a summary', (tester) async {
    final c = await _open(tester, const PilePage('w-8'), calm: true);
    for (var i = 0; i < 9; i++) {
      await tester.tap(find.bySemanticsLabel('One mark more'));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.textContaining('Give '));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await settle(tester);
    expect(c.work.unmarked('w-8'), isEmpty);
    expect(find.text('The pile is gone'), findsOneWidget);
  });

  testWidgets('new work reaches the class', (tester) async {
    final c = await _open(tester, const PostWorkForm());
    await _press(tester, 'CS-2B, Data Structures');
    await tester.enterText(find.byType(EditableText).first, 'Queue simulator');
    await tester.pump();
    await _press(tester, 'Next');
    await _press(tester, 'Pairs are fine');
    await _press(tester, 'Next');
    await tester.tap(
      find.descendant(of: find.byType(DayStrip), matching: find.byType(Press)).at(2),
    );
    await settle(tester);
    await _press(tester, 'Next');
    await _press(tester, '20');
    await _press(tester, 'Hand it out');
    await settle(tester, const Duration(seconds: 3));
    final a = c.work.byTeacher(Cast.teacher).firstWhere((a) => a.title == 'Queue simulator');
    expect((a.section, a.points, a.brief), ('CS-2B', 20, 'Pairs are fine.'));
    expect(a.due.isAfter(c.clock.now), isTrue);
    expect(find.byType(WorkPage), findsOneWidget);
  });

  testWidgets('a declined leave shows on Today, with the reason', (tester) async {
    final c = await _open(tester, const TeacherToday());
    final day = dateOnly(c.clock.now).add(const Duration(days: 9));
    final asked = c.leave.ask(personId: Cast.teacher, from: day, to: day, reason: 'A wedding');
    c.leave.decide(asked.id, approve: false, reason: 'Exams are on.');
    await settle(tester);
    await _reach(tester, find.textContaining('Declined for'));
    expect(find.text('Declined for ${Fmt.dayMonth(day)}. Exams are on.'), findsOneWidget);
  });

  testWidgets('links open their pages', (tester) async {
    late BuildContext at;
    await _open(
      tester,
      Builder(
        builder: (context) {
          at = context;
          return const SizedBox();
        },
      ),
    );
    Type? page(String kind, [String? id]) =>
        teacherModule.pageFor!(at, AppLink(kind, id))?.runtimeType;
    expect(page(LinkKind.register, _now), RegisterPage);
    expect(page(LinkKind.register), RegisterPage);
    expect(page(LinkKind.work), MarkingTab);
    expect(page(LinkKind.work, 'w-2'), WorkPage);
    expect(page(LinkKind.poll), AskPage);
    expect(page(LinkKind.poll, 'pl-1'), PollPage);
    expect(page(LinkKind.outpass), isNull);
  });
}
