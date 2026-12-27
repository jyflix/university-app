import 'package:campus/core/core.dart';
import 'package:campus/features/student/study/class/class_page.dart';
import 'package:campus/features/student/study/class/my_week.dart';
import 'package:campus/features/student/study/focus/focus_page.dart';
import 'package:campus/features/student/study/focus/grove_page.dart';
import 'package:campus/features/student/study/home/exams.dart';
import 'package:campus/features/student/study/poll/poll_page.dart';
import 'package:campus/features/student/study/results/grades_page.dart';
import 'package:campus/features/student/study/results/result_page.dart';
import 'package:campus/features/student/study/study.dart';
import 'package:campus/features/student/study/work/assignment_page.dart';
import 'package:campus/features/student/study/work/work_list.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shots.dart';
import '../support/stage.dart';

/// Pictures of the student's classes, work and results.
void main() {
  for (final (name, b, size, scale) in [
    ('light', Brightness.light, const Size(390, 844), 1.0),
    ('dark', Brightness.dark, const Size(390, 844), 1.0),
    ('small', Brightness.light, const Size(360, 690), 1.3),
  ]) {
    testWidgets('scene $name', (tester) async {
      await loadFonts();
      usePhone(tester, size: size);
      final t = testCampus(role: Role.student);
      await tester.pumpWidget(
        stage(
          campus: t.campus,
          session: t.session,
          brightness: b,
          textScale: scale,
          child: const StudyTab(),
        ),
      );
      await settle(tester, const Duration(seconds: 3));
      await shoot(tester, 'scene_${name}_0');
      final slider = find
          .byWidgetPredicate((w) => w is Semantics && w.properties.slider == true)
          .first;
      final g = await tester.startGesture(tester.getTopLeft(slider) + const Offset(44, 30));
      for (var i = 0; i < 20; i++) {
        await g.moveBy(const Offset(8.6, 0));
        await tester.pump(const Duration(milliseconds: 20));
      }
      await shoot(tester, 'scene_${name}_1');
      await g.up();
      await settle(tester);
      await tester.tap(find.text('Econ').first);
      await settle(tester);
      await shoot(tester, 'scene_${name}_2');
    });
  }

  /// Opens [page] on a phone and lets it settle.
  Future<({Campus campus, Session session})> open(
    WidgetTester tester,
    Widget page, {
    Brightness b = Brightness.light,
    Size size = const Size(390, 844),
    double scale = 1,
    bool calm = false,
    DateTime? at,
    void Function(Campus)? before,
  }) async {
    await loadFonts();
    usePhone(tester, size: size);
    final t = testCampus(role: Role.student, at: at);
    before?.call(t.campus);
    await tester.pumpWidget(
      stage(
        campus: t.campus,
        session: t.session,
        brightness: b,
        textScale: scale,
        calm: calm,
        child: page,
      ),
    );
    await settle(tester, const Duration(seconds: 3));
    return t;
  }

  Future<void> frames(WidgetTester tester, String name, List<int> at) async {
    var now = 0;
    for (final ms in at) {
      while (now < ms) {
        await tester.pump(const Duration(milliseconds: 20));
        now += 20;
      }
      await shoot(tester, '${name}_${ms.toString().padLeft(4, '0')}', dpr: 1.2);
    }
  }

  testWidgets('work list', (tester) async {
    await open(tester, const WorkPage(), size: const Size(390, 1000));
    await shoot(tester, 'work_all');
  });

  testWidgets('work hand in', (tester) async {
    await open(tester, const AssignmentPage('w-2'));
    await shoot(tester, 'work_open');
    await tester.tap(find.text('Hand it in'));
    await settle(tester, const Duration(seconds: 1));
    await tester.tap(find.text('stack_machine_ira.pdf'));
    await settle(tester, const Duration(seconds: 1));
    await shoot(tester, 'work_choose');
    await tester.tap(find.text('Fold it and send'));
    await settle(tester, const Duration(milliseconds: 300));
    await frames(tester, 'plane', [
      100,
      260,
      360,
      460,
      640,
      760,
      860,
      1000,
      1200,
      1400,
      1600,
      1800,
      2000,
      2200,
    ]);
    await settle(tester);
    await shoot(tester, 'work_sent');
  });

  testWidgets('work marked', (tester) async {
    await open(tester, const AssignmentPage('w-1'), b: Brightness.dark);
    await shoot(tester, 'work_marked');
  });

  testWidgets('work small', (tester) async {
    await open(tester, const AssignmentPage('w-6'), size: const Size(360, 690), scale: 1.3);
    await shoot(tester, 'work_small');
  });

  for (final b in Brightness.values) {
    testWidgets('result opening ${b.name}', (tester) async {
      await open(tester, const ResultPage('t3'), b: b);
      await shoot(tester, 'result_${b.name}_sealed');
      final g = await tester.startGesture(const Offset(195, 600));
      for (var i = 0; i < 24; i++) {
        await g.moveBy(const Offset(0, -10));
        await tester.pump(const Duration(milliseconds: 20));
        if (i == 6 || i == 11 || i == 16 || i == 23) {
          await shoot(tester, 'result_${b.name}_pull$i', dpr: 1.2);
        }
      }
      await g.up();
      await frames(tester, 'result_${b.name}', [200, 600, 900, 1200, 1600, 2400, 3200, 4600]);
      await settle(tester, const Duration(seconds: 4));
      await shoot(tester, 'result_${b.name}_done');
    });
  }

  testWidgets('grades', (tester) async {
    await open(tester, const GradesPage(), size: const Size(390, 1500));
    await shoot(tester, 'grades');
    await open(
      tester,
      const GradesPage(),
      size: const Size(360, 1500),
      scale: 1.3,
      b: Brightness.dark,
    );
    await shoot(tester, 'grades_small');
  });

  testWidgets('poll', (tester) async {
    final t = await open(tester, const PollPage('pl-1'));
    await shoot(tester, 'poll_before');
    await tester.tap(find.text('An underflow error'));
    await frames(tester, 'poll_vote', [120, 320]);
    await settle(tester);
    final rest = t.campus.people
        .section('CS-2A')
        .where((p) => !t.campus.polls.byId('pl-1').votes.containsKey(p.id))
        .take(6);
    for (final (i, p) in rest.indexed) {
      t.campus.polls.vote('pl-1', p.id, i % 3);
    }
    await settle(tester);
    await shoot(tester, 'poll_after');
    await open(
      tester,
      const PollPage(null),
      b: Brightness.dark,
      size: const Size(360, 690),
      scale: 1.3,
      before: (c) => c.polls.vote('pl-1', Cast.student, 2),
    );
    await shoot(tester, 'poll_small');
  });

  testWidgets('week', (tester) async {
    await open(
      tester,
      const StudentWeek(),
      at: DateTime(2026, 7, 14, 13, 20),
      before: (c) {
        final day = c.timetable.sectionDay('CS-2A', DateTime(2026, 7, 16));
        c.timetable.cancel(day[0]);
        c.timetable.moveRoom(day[1], 'Seminar 1');
      },
    );
    await shoot(tester, 'week');
    await open(
      tester,
      const StudentWeek(),
      size: const Size(360, 780),
      scale: 1.3,
      b: Brightness.dark,
    );
    await shoot(tester, 'week_small');
    await tester.tap(find.text('Next week'));
    await frames(tester, 'week_change', [300, 600]);
  });

  testWidgets('class', (tester) async {
    await open(
      tester,
      const ClassPage('a6@2026-7-14'),
      size: const Size(390, 1250),
      before: (c) => c.attendance.submit(c.timetable.sessionById('a6@2026-7-14')!),
    );
    await shoot(tester, 'class_marked');
    await open(
      tester,
      const ClassPage('a7@2026-7-14'),
      size: const Size(390, 1250),
      b: Brightness.dark,
      before: (c) => c.timetable.cancel(c.timetable.sessionById('a7@2026-7-14')!),
    );
    await shoot(tester, 'class_cancelled');
    await open(
      tester,
      const ClassPage('a8@2026-7-14'),
      size: const Size(360, 1250),
      scale: 1.3,
      before: (c) {
        final s = c.timetable.sessionById('a8@2026-7-14')!;
        c.timetable.moveRoom(s, 'Banyan 402');
      },
    );
    await shoot(tester, 'class_moved');
  });

  testWidgets('whole tab', (tester) async {
    await open(tester, const StudyTab(), size: const Size(390, 2300));
    await shoot(tester, 'tab_light', dpr: 1.4);
    await open(
      tester,
      const StudyTab(),
      size: const Size(390, 2300),
      b: Brightness.dark,
      at: DateTime(2026, 7, 14, 18, 20),
      before: (c) => c.exams.open('t3'),
    );
    await shoot(tester, 'tab_dark', dpr: 1.4);
    await open(tester, const StudyTab(), size: const Size(360, 2500), scale: 1.3, calm: true);
    await shoot(tester, 'tab_small', dpr: 1.4);
    await open(tester, const HallTicketPage(), size: const Size(360, 780));
    await shoot(tester, 'hall_ticket');
  });

  testWidgets('focus', (tester) async {
    final t = await open(tester, const FocusPage());
    await shoot(tester, 'focus_choose');
    final g = await tester.startGesture(const Offset(195, 640));
    await frames(tester, 'focus_press', [500, 900]);
    await g.up();
    await settle(tester);
    await shoot(tester, 'focus_start');
    t.campus.clock.shift = const Duration(minutes: 7, seconds: 12);
    await settle(tester, const Duration(seconds: 3));
    await shoot(tester, 'focus_part');
    t.campus.clock.shift = const Duration(minutes: 17);
    await settle(tester, const Duration(seconds: 3));
    await shoot(tester, 'focus_more');
    await tester.tap(find.text('Skip ahead, just to see it grow'));
    await settle(tester, const Duration(milliseconds: 4800));
    await shoot(tester, 'focus_burst');
    await settle(tester, const Duration(seconds: 3));
    await shoot(tester, 'focus_done');
  });

  testWidgets('focus small', (tester) async {
    await open(
      tester,
      const FocusPage(),
      size: const Size(360, 690),
      scale: 1.3,
      b: Brightness.dark,
      at: DateTime(2026, 7, 14, 21, 20),
    );
    await shoot(tester, 'focus_small');
  });

  testWidgets('grove', (tester) async {
    await open(tester, const GrovePage());
    await shoot(tester, 'grove');
    await tester.tapAt(const Offset(200, 480));
    await settle(tester);
    await shoot(tester, 'grove_tap');
    await open(
      tester,
      const GrovePage(),
      size: const Size(360, 690),
      scale: 1.3,
      b: Brightness.dark,
      at: DateTime(2026, 7, 14, 18, 30),
      before: (c) {
        for (var i = 0; i < 14; i++) {
          c.grove.trees.add((15 + i * 5, c.clock.now, TimetableStore.attended[i % 5]));
        }
      },
    );
    await shoot(tester, 'grove_many');
  });
}
