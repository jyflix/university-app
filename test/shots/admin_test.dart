import 'dart:math' as math;

import 'package:campus/core/core.dart';
import 'package:campus/features/admin/alarm/alarm_page.dart';
import 'package:campus/features/admin/applicants/applicant_page.dart';
import 'package:campus/features/admin/applicants/files_page.dart';
import 'package:campus/features/admin/classes/class_sheet.dart';
import 'package:campus/features/admin/classes/classes_page.dart';
import 'package:campus/features/admin/desk/desk_page.dart';
import 'package:campus/features/admin/leave/leave_desk_page.dart';
import 'package:campus/features/admin/leave/leaves_page.dart';
import 'package:campus/features/admin/papers/papers_page.dart';
import 'package:campus/features/admin/papers/seal_page.dart';
import 'package:campus/features/admin/people/people_page.dart';
import 'package:campus/features/admin/people/person_page.dart';
import 'package:campus/features/admin/pulse/clock/caught_slip.dart';
import 'package:campus/features/admin/pulse/part_page.dart';
import 'package:campus/features/admin/pulse/parts.dart';
import 'package:campus/features/admin/pulse/pulse_page.dart';
import 'package:campus/features/shared/places/notices/notice_form.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shots.dart';
import '../support/stage.dart';

/// Pictures of the registrar's pages.
void main() {
  setUpAll(loadFonts);

  for (final (name, at, b, size, scale) in [
    ('morning', DateTime(2026, 7, 14, 7), Brightness.light, const Size(390, 844), 1.0),
    ('noon', DateTime(2026, 7, 14, 12), Brightness.light, const Size(390, 844), 1.0),
    ('dusk', DateTime(2026, 7, 14, 18, 20), Brightness.light, const Size(390, 844), 1.0),
    ('night', DateTime(2026, 7, 14, 23), Brightness.dark, const Size(390, 844), 1.0),
    ('small', DateTime(2026, 7, 14, 10, 20), Brightness.light, const Size(360, 640), 1.3),
  ]) {
    testWidgets('pulse $name', (tester) async {
      usePhone(tester, size: size);
      final t = testCampus(role: Role.admin, at: at);
      await tester.pumpWidget(
        stage(
          campus: t.campus,
          session: t.session,
          brightness: b,
          textScale: scale,
          child: const PulsePage(),
        ),
      );
      await settle(tester);
      await shoot(tester, 'pulse_$name', dpr: 2);
    });
  }

  /// Decides everything that is waiting, so that no slip is left between the
  /// wheels of the clock.
  void clear(Campus c) {
    for (final l in [...c.leave.pending]) {
      c.leave.decide(l.id, approve: true);
    }
    for (final p in [...c.papers.pending]) {
      c.papers.decide(p.id, seal: true);
    }
  }

  testWidgets('clock room', (tester) async {
    usePhone(tester);
    final t = testCampus(role: Role.admin);
    await tester.pumpWidget(stage(campus: t.campus, session: t.session, child: const PulsePage()));
    await settle(tester);
    // A slip pulled half way out from between two wheels.
    final slip = find.byType(CaughtSlip).first;
    final g = await tester.startGesture(tester.getCenter(slip));
    for (var i = 0; i < 12; i++) {
      await g.moveBy(const Offset(-5, -8));
      await tester.pump(const Duration(milliseconds: 20));
    }
    await shoot(tester, 'room_pull', dpr: 1.4);
    await g.up();
    await settle(tester);
    clear(t.campus);
    await settle(tester);
    // Back in the clock room, where the wheels can turn now.
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pump();
    for (var i = 0; i < 18; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    await shoot(tester, 'room_free', dpr: 1.4);
    await settle(tester, const Duration(seconds: 12));
    await shoot(tester, 'room_rest', dpr: 1.4);
    await tester.tapAt(const Offset(20, 300));
    for (final ms in [160, 1400]) {
      for (var i = 0; i < ms; i += 20) {
        await tester.pump(const Duration(milliseconds: 20));
      }
      await shoot(tester, 'room_front_$ms', dpr: 1.4);
    }
    t.campus.safety.raise(personId: Cast.student, place: 'Palash Grounds', what: 'Twisted ankle');
    await tester.tapAt(const Offset(200, 20));
    await settle(tester);
    await shoot(tester, 'room_help', dpr: 1.4);
  });

  /// Every page once by day, and once small, large-lettered and by night.
  void pages(
    String name,
    Widget Function(Campus c) page, {
    double tall = 844,
    void Function(Campus c)? set,
    Future<void> Function(WidgetTester tester)? then,
  }) {
    for (final small in [false, true]) {
      testWidgets('$name ${small ? 'small night' : 'day'}', (tester) async {
        usePhone(tester, size: small ? Size(360, math.max(690, tall * 1.1)) : Size(390, tall));
        final t = testCampus(role: Role.admin);
        set?.call(t.campus);
        await tester.pumpWidget(
          stage(
            campus: t.campus,
            session: t.session,
            brightness: small ? Brightness.dark : Brightness.light,
            textScale: small ? 1.3 : 1,
            child: page(t.campus),
          ),
        );
        await settle(tester);
        await then?.call(tester);
        await shoot(tester, '${name}_${small ? 'n' : 'd'}', dpr: 1.6);
      });
    }
  }

  pages('long_pulse', (_) => const PulsePage(), tall: 1900);
  pages('part_hostel', (_) => const PartPage(Part.hostel));
  pages('part_fees', (_) => const PartPage(Part.fees));
  pages('part_repairs', (_) => const PartPage(Part.repairs));
  pages('part_library', (_) => const PartPage(Part.library));
  pages('classes', (_) => const ClassesPage(), tall: 1300);
  pages('seal', (_) => const SealPage('pp-2'));
  pages('sealed', (_) => const SealPage('pp-3'));
  pages('papers', (_) => const PapersPage());
  pages('leave', (_) => const LeaveDeskPage('lv-1'), tall: 1500);
  pages('leave_first', (_) => const LeaveDeskPage('lv-1'));
  pages('leave_staff', (_) => const LeaveDeskPage('lv-2'));
  pages('leaves', (_) => const LeavesPage());
  pages(
    'leave_granted',
    (_) => const LeaveDeskPage('lv-1'),
    tall: 1300,
    then: (tester) async {
      await tester.tap(find.textContaining('Grant'));
      await settle(tester);
    },
  );
  pages('desk', (_) => const DeskPage(), tall: 1000);
  pages('desk_clear', (_) => const DeskPage(), set: clear);
  pages('alarm', (_) => const AlarmPage(), tall: 1000);
  pages(
    'alarm_on',
    (_) => const AlarmPage(),
    set: (c) => c.safety
      ..broadcast('This is a drill. Walk to Palash Grounds and say that you are safe.', Cast.admin)
      ..markSafe(Cast.guard),
  );
  pages('notice', (_) => const NoticeForm());
  pages('people', (_) => const PeoplePage(), tall: 1100);
  pages(
    'people_role',
    (_) => const PeoplePage(),
    then: (tester) async {
      await tester.tap(find.textContaining('Teachers').first);
      await settle(tester);
    },
  );
  pages('person', (_) => const PersonPage(Cast.teacher), tall: 1200);
  pages(
    'person_paused',
    (_) => const PersonPage(Cast.student),
    set: (c) => c.people.setActive(Cast.student, false),
  );
  pages(
    'refuse',
    (_) => const SealPage('pp-1'),
    then: (tester) async {
      await tester.tap(find.text('Not this time'));
      await settle(tester);
    },
  );
  pages(
    'class_sheet',
    (c) => Builder(
      builder: (context) => Center(
        child: CampusButton(
          'Open',
          onTap: () =>
              showClass(context, c.timetable.sectionDay('CS-2B', DateTime(2026, 7, 14)).last),
        ),
      ),
    ),
    then: (tester) async {
      await tester.tap(find.text('Open'));
      await settle(tester);
      await tester.tap(find.text('Move it to another room'));
      await settle(tester);
    },
  );
  pages(
    'notice_for',
    (_) => const NoticeForm(),
    then: (tester) async {
      for (final text in ['Marks are due on Friday', 'Hand them in before 5 at the Clock Tower.']) {
        await tester.enterText(find.byType(EditableText).first, text);
        await settle(tester);
        await tester.tap(find.text('Next'));
        await settle(tester);
      }
      await tester.tap(find.text('General'));
      await settle(tester);
      await tester.tap(find.text('Teachers'));
      await settle(tester);
    },
  );
  pages(
    'front',
    (_) => const PulsePage(),
    then: (tester) async {
      await tester.tapAt(const Offset(12, 330));
      await settle(tester, const Duration(seconds: 3));
    },
  );
  pages('files', (_) => const FilesPage());
  pages('applicant', (c) => ApplicantPage(c.admissions.at(Stage.offered).first.id), tall: 1300);

  testWidgets('sealing', (tester) async {
    usePhone(tester);
    final t = testCampus(role: Role.admin);
    await tester.pumpWidget(
      stage(campus: t.campus, session: t.session, child: const SealPage('pp-1')),
    );
    await settle(tester);
    Future<void> run(int ms) async {
      for (var i = 0; i < ms; i += 20) {
        await tester.pump(const Duration(milliseconds: 20));
      }
    }

    final g = await tester.startGesture(tester.getCenter(find.text('Hold to seal')));
    await run(500);
    await shoot(tester, 'seal_1', dpr: 1.4);
    await run(700);
    await shoot(tester, 'seal_2', dpr: 1.4);
    await run(700);
    await shoot(tester, 'seal_3', dpr: 1.4);
    await g.up();
    await run(300);
    await shoot(tester, 'seal_4', dpr: 1.4);
    await run(400);
    await shoot(tester, 'seal_5', dpr: 1.4);
    await settle(tester, const Duration(seconds: 3));
    await shoot(tester, 'seal_6', dpr: 1.4);
  });
}
