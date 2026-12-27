import 'package:campus/core/core.dart';
import 'package:campus/features/teacher/ask/ask_page.dart';
import 'package:campus/features/teacher/ask/poll_page.dart';
import 'package:campus/features/teacher/marking/marking_tab.dart';
import 'package:campus/features/teacher/marking/pile_page.dart';
import 'package:campus/features/teacher/marking/post_form.dart';
import 'package:campus/features/teacher/marking/work_page.dart';
import 'package:campus/features/teacher/people/class_tab.dart';
import 'package:campus/features/teacher/people/pick_page.dart';
import 'package:campus/features/teacher/people/student_page.dart';
import 'package:campus/features/teacher/register/register_page.dart';
import 'package:campus/features/teacher/today/class_sheet.dart';
import 'package:campus/features/teacher/today/today_page.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shots.dart';
import '../support/stage.dart';

typedef _Set = ({Campus campus, Session session});

/// Sets [child] up on a phone and lets it settle.
Future<_Set> _open(
  WidgetTester tester,
  Widget child, {
  bool pushed = false,
  DateTime? at,
  Brightness look = Brightness.light,
  Size size = const Size(390, 844),
  double scale = 1,
  bool calm = false,
  void Function(Campus)? before,
}) async {
  await loadFonts();
  usePhone(tester, size: size);
  final t = testCampus(role: Role.teacher, at: at);
  before?.call(t.campus);
  await tester.pumpWidget(
    stage(
      campus: t.campus,
      session: t.session,
      brightness: look,
      textScale: scale,
      calm: calm,
      child: pushed ? _pushed(child) : child,
    ),
  );
  await settle(tester);
  return t;
}

/// [page] with a page under it, so it has its back button.
Widget _pushed(Widget page) => Navigator(
  key: UniqueKey(),
  onGenerateInitialRoutes: (_, _) => [
    MaterialPageRoute<void>(builder: (_) => const SizedBox()),
    MaterialPageRoute<void>(builder: (_) => page),
  ],
);

Future<void> _run(WidgetTester tester, int ms) async {
  for (var t = 0; t < ms; t += 20) {
    await tester.pump(const Duration(milliseconds: 20));
  }
}

/// The class at ten o'clock on the test day.
const _now = 'a6@2026-7-14';

void _mark(Campus c, {int until = 36, bool close = false}) {
  final s = c.timetable.sessionById(_now)!;
  final people = c.people.section('CS-2A');
  for (final (i, p) in people.indexed) {
    if (i >= until) break;
    c.attendance.mark(s, p.id, switch (i) {
      4 => Mark.absent,
      13 => Mark.absent,
      9 => Mark.late,
      22 => Mark.excused,
      27 => Mark.late,
      _ => Mark.present,
    });
  }
  if (close) c.attendance.submit(s);
}

/// Pictures of the teacher's pages.
void main() {
  for (final (name, at, look, size, scale, before)
      in <(String, DateTime, Brightness, Size, double, void Function(Campus)?)>[
        ('open', DateTime(2026, 7, 14, 10, 20), Brightness.light, const Size(390, 1900), 1.0, null),
        (
          'half',
          DateTime(2026, 7, 14, 10, 20),
          Brightness.light,
          const Size(390, 844),
          1.0,
          (c) => _mark(c, until: 24),
        ),
        (
          'closed_dark',
          DateTime(2026, 7, 14, 10, 30),
          Brightness.dark,
          const Size(390, 1900),
          1.0,
          (c) => _mark(c, close: true),
        ),
        (
          'gathering',
          DateTime(2026, 7, 14, 12, 7),
          Brightness.light,
          const Size(390, 844),
          1.0,
          null,
        ),
        ('free', DateTime(2026, 7, 14, 13, 40), Brightness.light, const Size(390, 844), 1.0, null),
        ('night', DateTime(2026, 7, 14, 21, 10), Brightness.dark, const Size(390, 844), 1.0, null),
        (
          'small',
          DateTime(2026, 7, 14, 10, 20),
          Brightness.light,
          const Size(360, 690),
          1.3,
          (c) => _mark(c, until: 24),
        ),
        (
          'small_long',
          DateTime(2026, 7, 14, 10, 20),
          Brightness.dark,
          const Size(360, 2300),
          1.3,
          null,
        ),
      ]) {
    testWidgets('today $name', (tester) async {
      await _open(
        tester,
        const TeacherToday(),
        at: at,
        look: look,
        size: size,
        scale: scale,
        before: before,
      );
      await shoot(tester, 'today_$name', dpr: 2);
    });
  }

  testWidgets('sweep and wipe', (tester) async {
    final t = await _open(tester, const TeacherToday());
    final g = await tester.startGesture(const Offset(20, 390));
    for (var x = 20.0; x < 300; x += 14) {
      await g.moveTo(Offset(x, 390));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await shoot(tester, 'sweep_1', dpr: 1.6);
    for (var x = 300.0; x > 90; x -= 14) {
      await g.moveTo(Offset(x, 335));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await shoot(tester, 'sweep_2', dpr: 1.6);
    await g.up();
    _mark(t.campus);
    await _run(tester, 1200);
    t.campus.attendance.submit(t.campus.timetable.sessionById(_now)!);
    await _run(tester, 260);
    await shoot(tester, 'wipe_1', dpr: 1.2);
    await _run(tester, 200);
    await shoot(tester, 'wipe_2', dpr: 1.2);
    await _run(tester, 640);
    await shoot(tester, 'wipe_3', dpr: 1.2);
    await _run(tester, 1500);
    await shoot(tester, 'wipe_4', dpr: 1.2);
  });

  for (final (name, look, size, scale, list, before)
      in <(String, Brightness, Size, double, bool, void Function(Campus)?)>[
        ('open', Brightness.light, const Size(390, 844), 1.0, false, null),
        ('half', Brightness.light, const Size(390, 844), 1.0, false, (c) => _mark(c, until: 24)),
        ('dark', Brightness.dark, const Size(390, 844), 1.0, false, (c) => _mark(c, close: true)),
        ('small', Brightness.light, const Size(360, 690), 1.3, false, (c) => _mark(c, until: 24)),
        ('list', Brightness.light, const Size(390, 844), 1.0, true, (c) => _mark(c, until: 24)),
        (
          'list_small',
          Brightness.dark,
          const Size(360, 690),
          1.3,
          true,
          (c) => _mark(c, until: 24),
        ),
      ]) {
    testWidgets('register $name', (tester) async {
      await _open(
        tester,
        RegisterPage(_now, asList: list),
        look: look,
        size: size,
        scale: scale,
        before: before,
      );
      await shoot(tester, 'register_$name', dpr: 1.6);
    });
  }

  for (final (name, look, size, scale) in [
    ('light', Brightness.light, const Size(390, 1900), 1.0),
    ('dark', Brightness.dark, const Size(390, 1900), 1.0),
    ('small', Brightness.light, const Size(360, 1900), 1.3),
  ]) {
    testWidgets('pages $name', (tester) async {
      final t = await _open(tester, const ClassTab(), look: look, size: size, scale: scale);
      await shoot(tester, 'class_$name', dpr: 1.3);
      final worst =
          (t.campus.people.section('CS-2A')..sort(
                (a, b) => t.campus.attendance
                    .tally(a.id, 'CS201')
                    .rate
                    .compareTo(t.campus.attendance.tally(b.id, 'CS201').rate),
              ))
              .first;
      for (final (page, shot) in [
        (StudentPage(worst.id), 'student'),
        (const MarkingTab(), 'marking'),
        (const WorkPage('w-1'), 'work'),
        (const AskPage(), 'ask'),
      ]) {
        await tester.pumpWidget(
          stage(
            campus: t.campus,
            session: t.session,
            brightness: look,
            textScale: scale,
            child: page is MarkingTab ? page : _pushed(page),
          ),
        );
        await settle(tester);
        await shoot(tester, '${shot}_$name', dpr: 1.3);
      }
    });
    testWidgets('pick and poll $name', (tester) async {
      final phone = Size(size.width, scale > 1 ? 690 : 844);
      final t = await _open(
        tester,
        const PickPage('CS-2A', seed: 4),
        look: look,
        size: phone,
        scale: scale,
      );
      await shoot(tester, 'pick_0_$name', dpr: 1.3);
      await tester.tap(find.text('Pick someone'));
      await _run(tester, 1100);
      await shoot(tester, 'pick_1_$name', dpr: 1.3);
      await _run(tester, 4500);
      await shoot(tester, 'pick_2_$name', dpr: 1.3);
      await tester.pumpWidget(
        stage(
          campus: t.campus,
          session: t.session,
          brightness: look,
          textScale: scale,
          child: const PollPage('pl-1'),
        ),
      );
      await settle(tester);
      await shoot(tester, 'poll_0_$name', dpr: 1.3);
      await tester.tap(find.text('Stop and show the result'));
      await settle(tester);
      await shoot(tester, 'poll_1_$name', dpr: 1.3);
    });
    testWidgets('pile $name', (tester) async {
      final phone = Size(size.width, scale > 1 ? 690 : 844);
      await _open(
        tester,
        const PilePage('w-2'),
        pushed: true,
        look: look,
        size: phone,
        scale: scale,
      );
      await shoot(tester, 'pile_0_$name', dpr: 1.3);
      await tester.tap(find.bySemanticsLabel('One mark more'));
      await _run(tester, 300);
      await tester.tap(find.text('Clean work'));
      await _run(tester, 300);
      await shoot(tester, 'pile_1_$name', dpr: 1.3);
      await tester.tap(find.textContaining('Give '));
      await _run(tester, 420);
      await shoot(tester, 'pile_2_$name', dpr: 1.3);
      await _run(tester, 300);
      await shoot(tester, 'pile_3_$name', dpr: 1.3);
      await settle(tester);
    });
  }

  for (final (name, look, size, scale) in [
    ('light', Brightness.light, const Size(390, 844), 1.0),
    ('dark', Brightness.dark, const Size(390, 844), 1.0),
    ('small', Brightness.light, const Size(360, 690), 1.3),
  ]) {
    testWidgets('sheets and forms $name', (tester) async {
      final t = await _open(
        tester,
        const RegisterPage(_now),
        pushed: true,
        look: look,
        size: size,
        scale: scale,
        before: _mark,
      );
      await tester.longPressAt(Offset(40, size.height * .5));
      await settle(tester);
      await shoot(tester, 'hold_$name', dpr: 1.3);
      Future<void> put(Widget page) async {
        await tester.pumpWidget(
          stage(
            campus: t.campus,
            session: t.session,
            brightness: look,
            textScale: scale,
            child: KeyedSubtree(key: UniqueKey(), child: _pushed(page)),
          ),
        );
        await settle(tester);
      }

      await put(
        Builder(
          builder: (context) => Center(
            child: CampusButton('Open', onTap: () => showClassSheet(context, 'a6@2026-7-16')),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await settle(tester);
      if (find.text('Move it to another room').evaluate().isNotEmpty) {
        await tester.tap(find.text('Move it to another room'));
        await settle(tester);
      }
      await shoot(tester, 'sheet_$name', dpr: 1.3);
      await put(const PostWorkForm());
      await shoot(tester, 'post_0_$name', dpr: 1.3);
      await tester.tap(find.text('CS-2A, Data Structures'));
      await settle(tester);
      await tester.enterText(find.byType(EditableText).first, 'Queue simulator');
      await tester.pump();
      await tester.tap(find.text('Next'));
      await settle(tester);
      await shoot(tester, 'post_1_$name', dpr: 1.3);
      await tester.tap(find.text('Pairs are fine'));
      await settle(tester);
      await tester.tap(find.text('Next'));
      await settle(tester);
      await shoot(tester, 'post_2_$name', dpr: 1.3);
      for (final s in t.campus.work.unmarked('w-2').skip(1)) {
        t.campus.work.grade('w-2', s.studentId, score: 9 + s.studentId.hashCode % 12);
      }
      await put(const PilePage('w-2'));
      await tester.tap(find.bySemanticsLabel('One mark more'));
      await settle(tester);
      await tester.tap(find.textContaining('Give '));
      await _run(tester, 1500);
      await shoot(tester, 'done_$name', dpr: 1.3);
      await settle(tester);
      await put(const WorkPage('w-3'));
      await shoot(tester, 'work_open_$name', dpr: 1.3);
    });
  }

  testWidgets('quiet days and calm motion', (tester) async {
    for (final look in Brightness.values) {
      await _open(tester, const TeacherToday(), at: DateTime(2026, 7, 19, 11), look: look);
      await shoot(tester, 'sunday_${look.name}', dpr: 1.3);
      await tester.pumpWidget(const SizedBox());
      await _open(
        tester,
        const MarkingTab(),
        look: look,
        before: (c) {
          for (final id in ['w-2', 'w-8']) {
            for (final s in c.work.unmarked(id)) {
              c.work.grade(id, s.studentId, score: 12);
            }
          }
        },
      );
      await shoot(tester, 'marking_done_${look.name}', dpr: 1.3);
      await tester.pumpWidget(const SizedBox());
    }
    final t = await _open(tester, const TeacherToday(), calm: true);
    _mark(t.campus, close: true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    await shoot(tester, 'calm', dpr: 1.3);
  });
}
