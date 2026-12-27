import 'package:campus/core/core.dart';
import 'package:campus/features/student/study/class/class_page.dart';
import 'package:campus/features/teacher/register/register_page.dart';
import 'package:campus/features/teacher/today/today_page.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shots.dart';
import '../support/stage.dart';

/// Ira's last Economics class. She was not there.
const _missed = 'a22@2026-7-10';

/// The class that is on, given by Kavya.
const _now = 'a6@2026-7-14';

Future<Campus> _open(
  WidgetTester tester,
  Widget page, {
  required Role role,
  Size size = const Size(390, 844),
  double scale = 1,
  void Function(Campus c)? before,
}) async {
  usePhone(tester, size: size);
  final t = testCampus(role: role);
  before?.call(t.campus);
  await tester.pumpWidget(
    stage(campus: t.campus, session: t.session, textScale: scale, child: page),
  );
  await settle(tester);
  return t.campus;
}

Future<void> _tap(WidgetTester tester, Finder it) async {
  if (it.evaluate().isEmpty) {
    for (var i = 0; i < 8 && it.evaluate().isEmpty; i++) {
      await tester.drag(find.byType(CustomScrollView).last, const Offset(0, -260));
      await tester.pump(const Duration(milliseconds: 500));
    }
  }
  if (Scrollable.maybeOf(tester.element(it.last)) != null) {
    await Scrollable.ensureVisible(tester.element(it.last), alignment: .5);
  }
  await tester.pump(const Duration(milliseconds: 400));
  await tester.tap(it.last);
  await settle(tester);
}

/// Marks Ira absent and closes the register.
ClassSession _absent(Campus c) {
  final s = c.timetable.sessionById(_now)!;
  c.attendance
    ..mark(s, Cast.student, Mark.absent)
    ..submit(s);
  return s;
}

/// A student who is marked absent says that they were there, and the teacher
/// looks again.
void main() {
  setUpAll(loadFonts);

  testWidgets('a student says they were there, and the teacher looks again', (tester) async {
    final c = await _open(tester, const ClassPage(_missed), role: Role.student);
    final s = c.timetable.sessionById(_missed)!,
        before = c.attendance.tally(Cast.student, 'HS204').present;
    expect(c.attendance.markOf(Cast.student, s), Mark.absent);
    expect(tester.widget<RubberStamp>(find.byType(RubberStamp)).text, 'ABSENT');
    await _tap(tester, find.text('I was there'));
    await _tap(tester, find.text('I sat at the back'));
    await _tap(tester, find.text('Send it'));
    expect(find.text('You said: “I sat at the back”'), findsOneWidget);
    expect(c.inbox.of(s.teacherId).first.title, 'Ira says they were there');

    c.attendance.correct(s, Cast.student, Mark.present);
    await settle(tester);
    expect(find.text('Prof. Thomas Varghese looked again and changed it.'), findsOneWidget);
    expect(c.attendance.tally(Cast.student, 'HS204').present, before + 1);
    expect(c.inbox.of(Cast.student).first.title, 'Marked present after all');
    expect(c.inbox.of(Cast.guardian).first.title, 'Ira was in Economics for Engineers after all');
    // Once is enough.
    expect(find.text('I was there'), findsNothing);
  });

  testWidgets('it lies on the desk of the teacher, who can let it stay', (tester) async {
    late final ClassSession s;
    final c = await _open(
      tester,
      const TeacherToday(),
      role: Role.teacher,
      before: (c) {
        s = _absent(c);
        c.attendance.question(s, Cast.student, 'I came in late');
      },
    );
    await _tap(tester, find.textContaining('Spread out all'));
    await _tap(tester, find.text('Was Ira there?'));
    expect(find.text('“I came in late”'), findsOneWidget);
    await _tap(tester, find.text('It stays'));
    await _tap(tester, find.text('You came after I had closed it.'));
    final q = c.attendance.registerFor(s).queries[Cast.student]!;
    expect((q.changed, q.answer), (false, 'You came after I had closed it.'));
    expect(c.attendance.markOf(Cast.student, s), Mark.absent);
    expect(c.inbox.of(Cast.student).first.title, 'Your mark in Data Structures stays');
    expect(find.text('Was Ira there?'), findsNothing);
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('the register shows it, and one tap changes the mark', (tester) async {
    final c = await _open(
      tester,
      const RegisterPage(_now),
      role: Role.teacher,
      before: (c) => c.attendance.question(_absent(c), Cast.student, 'I came in late'),
    );
    await _tap(tester, find.text('Was Ira there?'));
    await _tap(tester, find.text('They were there'));
    final s = c.timetable.sessionById(_now)!;
    expect(c.attendance.markOf(Cast.student, s), Mark.present);
    expect(c.attendance.registerFor(s).queries[Cast.student]!.changed, isTrue);
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('a mark can be changed after closing without being asked', (tester) async {
    final c = await _open(
      tester,
      const RegisterPage(_now, asList: true),
      role: Role.teacher,
      size: const Size(360, 690),
      scale: 1.3,
      before: _absent,
    );
    final s = c.timetable.sessionById(_now)!, t = c.attendance.tally(Cast.student, 'CS201');
    final was = (t.held, t.present);
    // In a closed register the boxes of the list cannot be tapped, but the seats
    // in the picture of the hall can.
    await _tap(tester, find.bySemanticsLabel('Show the hall'));
    c.attendance.correct(s, Cast.student, Mark.excused);
    expect((t.held, t.present), (was.$1 - 1, was.$2));
    c.attendance.correct(s, Cast.student, Mark.late);
    expect((t.held, t.present), (was.$1, was.$2 + 1));
    c.attendance.correct(s, Cast.student, Mark.absent);
    expect((t.held, t.present), was);
    await settle(tester);
  });

  test('an earlier class has a closed register, and always the same one', () {
    Map<String, Mark> marks(String id) {
      final c = testCampus().campus;
      final r = c.attendance.registerFor(c.timetable.sessionById(id)!);
      expect(r.submitted, isTrue);
      expect(r.marks, hasLength(c.people.section(r.section).length));
      return r.marks;
    }

    for (final id in const ['a1@2026-7-13', 'a14@2026-7-9', 'b3@2026-7-8']) {
      expect(marks(id), marks(id));
    }
    // Of the course with the low attendance, Ira missed only the last class.
    expect(marks('a16@2026-7-9')[Cast.student], Mark.present);
    expect(marks(_missed)[Cast.student], Mark.absent);
  });

  test('other teachers close their registers by themselves', () {
    final t = testCampus(role: Role.student, at: DateTime(2026, 7, 14, 11, 0));
    final c = t.campus, live = LiveCampus(c, t.session, seed: 4);
    ClassSession s(String id) => c.timetable.sessionById('$id@2026-7-14')!;
    expect(c.attendance.markOf(Cast.student, s('a5')), Mark.present);
    // Kavya is a role in the app, so her register stays open until somebody
    // closes it as her.
    expect(c.attendance.markOf(Cast.student, s('a6')), isNull);
    final held = c.attendance.tally(Cast.student, 'HS204').held;
    c.clock.jumpTo(12 + 10 / 60);
    for (var i = 0; i < 5; i++) {
      live.beat();
    }
    expect(c.attendance.markOf(Cast.student, s('a7')), Mark.present);
    expect(c.attendance.tally(Cast.student, 'HS204').held, held + 1);
    expect(c.attendance.registerFor(s('a6')).submitted, isFalse);
  });

  test('a teacher nobody can be answers after a while', () {
    final t = testCampus(role: Role.student);
    final c = t.campus,
        live = LiveCampus(c, t.session, seed: 4),
        s = c.timetable.sessionById(_missed)!;
    c.attendance.question(s, Cast.student, 'I sat at the back');
    live.beat();
    expect(c.attendance.registerFor(s).queries[Cast.student]!.open, isTrue);
    c.clock.jumpTo(10 + 21 / 60);
    for (var i = 0; i < 5; i++) {
      live.beat();
    }
    expect(c.attendance.registerFor(s).queries[Cast.student]!.open, isFalse);
  });

  test('the example day has one mark in question, and keeps it when it is saved', () {
    final a = testCampus().campus;
    final (s, who) = a.attendance.questioned(Cast.teacher).single;
    final b = Campus(clock: a.clock, persist: false);
    expect(b.decode(a.encode()), isTrue);
    expect(
      b.attendance.questioned(Cast.teacher).single,
      isA<(ClassSession, String)>().having((q) => (q.$1.id, q.$2), 'the same', (s.id, who)),
    );
  });
}
