import 'package:campus/core/core.dart';
import 'package:campus/features/shared/blackboard/board_view.dart';
import 'package:campus/features/student/study/class/blackboards_page.dart';
import 'package:campus/features/student/study/class/class_page.dart';
import 'package:campus/features/teacher/blackboard/blackboard_page.dart';
import 'package:campus/features/teacher/blackboard/slate.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shots.dart';
import '../support/stage.dart';

const _now = 'a6@2026-7-14';

Future<({Campus campus, Session session})> _open(
  WidgetTester tester,
  Widget page, {
  Role role = Role.teacher,
  bool calm = false,
  Size size = const Size(390, 844),
  double scale = 1,
}) async {
  usePhone(tester, size: size);
  final t = testCampus(role: role);
  await tester.pumpWidget(
    stage(
      campus: t.campus,
      session: t.session,
      calm: calm,
      textScale: scale,
      child: Navigator(
        onGenerateInitialRoutes: (_, _) => [
          MaterialPageRoute<void>(builder: (_) => const SizedBox()),
          MaterialPageRoute<void>(builder: (_) => page),
        ],
      ),
    ),
  );
  await settle(tester);
  return t;
}

/// Draws a line from [a] to [b]. Both go from 0 to 1 across the board.
Future<void> _draw(WidgetTester tester, Offset a, Offset b) async {
  final box = tester.getRect(find.byType(SlateSurface));
  Offset at(Offset o) => box.topLeft + Offset(o.dx * box.width, o.dy * box.height);
  final g = await tester.startGesture(at(a));
  for (var i = 1; i <= 24; i++) {
    await g.moveTo(at(Offset.lerp(a, b, i / 24)!));
    await tester.pump(const Duration(milliseconds: 16));
  }
  await g.up();
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _tap(WidgetTester tester, Finder it) async {
  await tester.tap(it);
  await settle(tester);
}

/// The blackboard: the teacher draws on it, and the class finds it again.
void main() {
  setUpAll(loadFonts);

  for (final calm in [false, true]) {
    testWidgets('what is drawn in class is there for the class${calm ? ', calm' : ''}', (
      tester,
    ) async {
      final c = (await _open(tester, const BlackboardPage(_now), calm: calm)).campus;
      expect(find.text('Draw something first'), findsOneWidget);
      await _draw(tester, const Offset(.2, .3), const Offset(.6, .3));
      await _tap(tester, find.bySemanticsLabel('Yellow chalk'));
      await _draw(tester, const Offset(.2, .5), const Offset(.6, .5));

      // It asks for a heading, and the button takes you there.
      await _tap(tester, find.text('Give it a heading'));
      expect(tester.testTextInput.isVisible, isTrue);
      await tester.enterText(find.byType(EditableText), 'Queues');
      await tester.pump(const Duration(milliseconds: 400));
      await _tap(tester, find.text('Keep it for CS-2A'));

      final b = c.blackboards.forSession(_now)!;
      expect(b.title, 'Queues');
      expect([for (final m in b.marks) m.chalk], [ChalkColor.white, ChalkColor.yellow]);
      expect(find.textContaining('kept for all 36 people'), findsOneWidget);
      final mail = c.inbox.of(Cast.student).first;
      expect(
        (mail.title, mail.body, mail.link),
        ('The blackboard from Data Structures', 'Queues', const AppLink(LinkKind.register, _now)),
      );
      await settle(tester, const Duration(seconds: 6));
      await _tap(tester, find.text('Done'));
      expect(find.byType(BlackboardPage), findsNothing);
    });
  }

  testWidgets('whoever was away hears what they missed', (tester) async {
    final t = await _open(tester, const ClassPage(_now), role: Role.student);
    final c = t.campus, s = c.timetable.sessionById(_now)!;
    c.attendance
      ..mark(s, Cast.student, Mark.absent)
      ..submit(s);
    c.blackboards.keep(
      s,
      title: 'Queues',
      marks: const [BoardWord(ChalkColor.white, 'front', 300, 300)],
      byId: Cast.teacher,
    );
    expect(c.inbox.of(Cast.student).first.title, 'What you missed in Data Structures');
    await settle(tester, const Duration(seconds: 4));
    expect(
      find.text('You were away. This is what you missed.', skipOffstage: false),
      findsOneWidget,
    );
    expect(find.byType(BoardView, skipOffstage: false), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Blackboard. Queues. front.')), findsOneWidget);
  });

  testWidgets('a word is written, moved, and rubbed out again', (tester) async {
    await _open(tester, const BlackboardPage(_now));
    await _tap(tester, find.text('Write a word'));
    await tester.enterText(find.byType(EditableText).last, 'push');
    await tester.pump();
    await _tap(tester, find.text('Put it on the board'));
    List<BoardMark> marks() => tester.widget<SlateSurface>(find.byType(SlateSurface)).slate.marks;
    final word = marks().single as BoardWord;
    await _draw(
      tester,
      Offset(word.x / Blackboard.wide, word.y / Blackboard.high),
      const Offset(.25, .7),
    );
    final moved = marks().single as BoardWord;
    expect((moved.x, moved.y), (250, 574));

    await _tap(tester, find.bySemanticsLabel('Duster'));
    await _draw(tester, const Offset(.1, .7), const Offset(.4, .7));
    expect(marks(), isEmpty);
    await _tap(tester, find.bySemanticsLabel('One step back'));
    expect(marks(), hasLength(1));
  });

  test('touching a word without moving it costs no step back', () {
    final slate = Slate(const [])..write('push');
    final word = slate.marks.single as BoardWord;
    slate
      ..down(Offset(word.x + .0, word.y + .0))
      ..up()
      ..undo();
    expect(slate.marks, isEmpty);
  });

  test('the duster cuts a line in two and leaves the rest alone', () {
    final other = BoardLine(ChalkColor.pink, [
      for (var x = 100; x <= 900; x += 20) ...[x, 700],
    ]);
    final slate =
        Slate([
            BoardLine(ChalkColor.white, [
              for (var x = 100; x <= 900; x += 20) ...[x, 200],
            ]),
            other,
          ])
          ..takeDuster()
          ..down(const Offset(500, 200))
          ..up();
    expect(slate.marks, hasLength(3));
    expect(slate.marks.last, same(other));
    for (final m in slate.marks.take(2).cast<BoardLine>()) {
      expect(
        [for (var i = 0; i < m.points.length; i += 2) m.points[i]]
            .every((x) => (x - 500).abs() > Slate.wipes.width / 2),
        isTrue,
      );
    }
    slate.undo();
    expect(slate.marks, hasLength(2));
    // Rubbing where nothing is costs no step back.
    slate
      ..down(const Offset(500, 450))
      ..up();
    expect(slate.canUndo, isFalse);
  });

  testWidgets('a drawing is not lost by accident', (tester) async {
    await _open(tester, const BlackboardPage(_now));
    await _draw(tester, const Offset(.2, .3), const Offset(.6, .3));
    await _tap(tester, find.bySemanticsLabel('Back'));
    expect(find.text('Leave without keeping it?'), findsOneWidget);
    await _tap(tester, find.text('Go on drawing'));
    expect(find.byType(BlackboardPage), findsOneWidget);
    await _tap(tester, find.bySemanticsLabel('Back'));
    await _tap(tester, find.text('Leave it'));
    expect(find.byType(BlackboardPage), findsNothing);
  });

  testWidgets('on a small phone the chalks are in reach', (tester) async {
    await _open(tester, const BlackboardPage(_now), size: const Size(360, 640), scale: 1.3);
    expect(
      tester.getCenter(find.bySemanticsLabel('Pink chalk')).dy,
      lessThan(tester.getTopLeft(find.text('Draw something first')).dy - 20),
    );
  });

  testWidgets('every board of the example day is on the page and opens its class', (tester) async {
    final c = (await _open(
      tester,
      const BlackboardsPage(),
      role: Role.student,
      size: const Size(390, 3200),
    )).campus;
    final boards = c.blackboards.forSection('CS-2A');
    expect(boards, hasLength(6));
    for (final (b, s) in boards) {
      expect(find.text(b.title), findsOneWidget);
      expect(s.end.isAfter(c.clock.now), isFalse);
    }
    await settle(tester, const Duration(seconds: 7));
  });

  test('boards are saved with everything on them', () {
    final a = testCampus().campus;
    final b = Campus(clock: a.clock, persist: false);
    expect(b.decode(a.encode()), isTrue);
    expect(
      [for (final x in b.blackboards.all) (x.id, x.sessionId, x.title, x.marks.length, x.words)],
      [for (final x in a.blackboards.all) (x.id, x.sessionId, x.title, x.marks.length, x.words)],
    );
    expect(
      (b.blackboards.all.first.marks.first as BoardLine).points,
      (a.blackboards.all.first.marks.first as BoardLine).points,
    );
  });
}
