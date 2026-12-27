import 'package:campus/core/core.dart';
import 'package:campus/features/admin/alarm/alarm_page.dart';
import 'package:campus/features/admin/classes/class_sheet.dart';
import 'package:campus/features/admin/desk/desk_page.dart';
import 'package:campus/features/admin/desk/in_tray.dart';
import 'package:campus/features/admin/leave/leave_desk_page.dart';
import 'package:campus/features/admin/papers/seal_page.dart';
import 'package:campus/features/admin/people/people_page.dart';
import 'package:campus/features/admin/people/person_page.dart';
import 'package:campus/features/admin/people/pond.dart';
import 'package:campus/features/admin/pulse/clock/caught_slip.dart';
import 'package:campus/features/admin/pulse/part_page.dart';
import 'package:campus/features/admin/pulse/parts.dart';
import 'package:campus/features/admin/pulse/pulse_page.dart';
import 'package:campus/features/shared/places/notices/notice_form.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shots.dart';
import '../support/stage.dart';

/// The registrar: the clock room with the slips between its wheels, the
/// decisions, and the pages behind them.
void main() {
  setUpAll(loadFonts);

  Future<Campus> open(
    WidgetTester tester,
    Widget page, {
    bool calm = false,
    Size size = const Size(390, 844),
    double scale = 1,
    void Function(Campus c)? set,
    void Function(BuildContext, AppLink)? onLink,
  }) async {
    usePhone(tester, size: size);
    final t = testCampus(role: Role.admin);
    set?.call(t.campus);
    await tester.pumpWidget(
      stage(
        campus: t.campus,
        session: t.session,
        calm: calm,
        textScale: scale,
        onLink: onLink,
        child: page,
      ),
    );
    await settle(tester, const Duration(seconds: 2));
    return t.campus;
  }

  Future<void> tap(WidgetTester tester, Finder what) async {
    await Scrollable.ensureVisible(what.evaluate().first, alignment: .5);
    await settle(tester, const Duration(milliseconds: 400));
    await tester.tap(what);
    await settle(tester, const Duration(seconds: 1));
  }

  /// Holds [what] down for [ms], then lets go.
  Future<void> hold(WidgetTester tester, Finder what, int ms) async {
    final finger = await tester.startGesture(tester.getCenter(what));
    for (var i = 0; i < ms; i += 40) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    await finger.up();
    await settle(tester, const Duration(seconds: 2));
  }

  group('the clock room', () {
    testWidgets('a slip pulled out of the teeth opens its decision', (tester) async {
      await open(tester, const PulsePage());
      final finger = await tester.startGesture(tester.getCenter(find.byType(CaughtSlip).first));
      for (var i = 0; i < 24; i++) {
        await finger.moveBy(const Offset(-6, -9));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await finger.up();
      await settle(tester, const Duration(seconds: 2));
      expect(
        find.byType(LeaveDeskPage).evaluate().length + find.byType(SealPage).evaluate().length,
        1,
      );
    });
  });

  testWidgets('a slip that is looked at but not decided goes back between its teeth', (
    tester,
  ) async {
    final c = await open(tester, const PulsePage());
    final slip = find.byType(CaughtSlip).first,
        home = tester.getCenter(slip),
        key = tester.widget(slip).key;
    final finger = await tester.startGesture(home);
    for (var i = 0; i < 24; i++) {
      await finger.moveBy(const Offset(-6, -9));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await finger.up();
    await settle(tester, const Duration(seconds: 2));
    expect(find.byType(CaughtSlip).hitTestable(), findsNothing);
    await tester.tap(find.bySemanticsLabel(RegExp('^Back')).hitTestable().first);
    await settle(tester, const Duration(seconds: 3));
    expect((tester.getCenter(find.byKey(key!)) - home).distance, lessThan(3));
    expect(c.leave.pending.length + c.papers.pending.length, 4);
  });

  testWidgets('a decided slip has nowhere to go back to and slides off the desk', (tester) async {
    final c = await open(tester, const PulsePage());
    final finger = await tester.startGesture(tester.getCenter(find.byType(CaughtSlip).first));
    for (var i = 0; i < 24; i++) {
      await finger.moveBy(const Offset(-6, -9));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await finger.up();
    await settle(tester, const Duration(seconds: 2));
    c.leave.decide(tester.widget<LeaveDeskPage>(find.byType(LeaveDeskPage)).id, approve: true);
    await settle(tester, const Duration(seconds: 2));
    await tester.tap(find.bySemanticsLabel(RegExp('^Back')).hitTestable().first);
    await tester.pump();
    var top = 0.0;
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      if (find.byType(LeaveDeskPage).evaluate().isEmpty) break;
      final y = tester.getTopLeft(find.byType(LeaveDeskPage)).dy;
      expect(y, greaterThanOrEqualTo(top));
      top = y;
    }
    expect(top, greaterThan(300));
    await settle(tester, const Duration(seconds: 2));
    expect(find.byType(LeaveDeskPage), findsNothing);
    expect(find.byType(CaughtSlip), findsNWidgets(3));
  });

  testWidgets('more slips than the works hold wait on the desk', (tester) async {
    await open(
      tester,
      const PulsePage(),
      set: (c) {
        for (var i = 0; i < 4; i++) {
          c.papers.ask('s-${30 + i}', PaperKind.bonafide, 'For the bank');
        }
      },
    );
    expect(find.text('8 slips in the works'), findsWidgets);
    expect(find.byType(CaughtSlip), findsNWidgets(5));
    expect(find.textContaining('3 more lie on your desk.'), findsWidgets);
  });

  testWidgets('the hostel wheel says what the warden sees', (tester) async {
    final c = await open(tester, const PartPage(Part.hostel));
    final inside = c.hostel.countOf(Presence.room), about = c.hostel.countOf(Presence.campus);
    final late = c.hostel.countOf(Presence.late), out = c.hostel.countOf(Presence.out) + late;
    expect(inside + about + out, c.hostel.residents.length);
    expect(
      find.text(paired('$inside of ${c.hostel.residents.length} at ${University.hostel} are in')),
      findsWidgets,
    );
    expect(
      find.text(paired('$about elsewhere on campus, $out out on a pass, $late of them late.')),
      findsWidgets,
    );
    expect(find.text('Out on a pass, $out'), findsOneWidget);
  });

  testWidgets('a quick flick that starts on a slip scrolls the page', (tester) async {
    await open(tester, const PulsePage());
    await tester.drag(find.byType(CaughtSlip).first, const Offset(0, -200));
    await settle(tester, const Duration(seconds: 1));
    expect(find.byType(PulsePage), findsOneWidget);
    expect(
      find.byType(LeaveDeskPage).evaluate().length + find.byType(SealPage).evaluate().length,
      0,
    );
    expect(
      tester.state<ScrollableState>(find.byType(Scrollable).first).position.pixels,
      closeTo(200, 1),
    );
  });

  group('the desk', () {
    testWidgets('the top slip opens, a flick shows the next one', (tester) async {
      final c = await open(tester, const DeskPage());
      expect(
        find.text('${c.leave.pending.length + c.papers.pending.length} to decide'),
        findsOneWidget,
      );
      await tester.fling(
        find.text('Vinay Solanki').hitTestable().first,
        const Offset(-160, 0),
        1400,
      );
      await settle(tester, const Duration(seconds: 2));
      expect(find.text('Vinay Solanki').hitTestable(), findsNothing);
      await tester.tapAt(tester.getTopLeft(find.byType(InTray)) + const Offset(160, 150));
      await settle(tester, const Duration(seconds: 1));
      expect(
        find.byType(LeaveDeskPage).evaluate().length + find.byType(SealPage).evaluate().length,
        1,
      );
    });

    testWidgets('holding the press seals the paper, letting go early does not', (tester) async {
      final c = await open(tester, const SealPage('pp-1'));
      await hold(tester, find.text('Hold to seal'), 300);
      expect(c.papers.byId('pp-1').status, PaperStatus.asked);
      await hold(tester, find.text('Hold to seal'), 3200);
      expect(c.papers.byId('pp-1').status, PaperStatus.sealed);
      expect(find.text('Hold to seal'), findsNothing);
    });

    testWidgets('a refusal tells the student why', (tester) async {
      final c = await open(tester, const SealPage('pp-1'));
      await tap(tester, find.text('Not this time'));
      await tap(tester, find.text('A bill is still open'));
      await tap(tester, find.text('Send it back'));
      expect(c.papers.byId('pp-1').status, PaperStatus.refused);
      expect(c.papers.byId('pp-1').declineReason, 'A bill is still open');
    });
  });

  group('leave', () {
    /// The first class that Nalini teaches on Friday.
    ClassSession friday(Campus c) => c.timetable
        .sectionDay('CS-2A', DateTime(2026, 7, 17))
        .firstWhere((s) => s.course.teacherId == 'p-nalini');

    testWidgets('granted with cover: a colleague has the class', (tester) async {
      final c = await open(tester, const LeaveDeskPage('lv-1'));
      expect(friday(c).teacherId, 'p-nalini');
      await tap(tester, find.textContaining('steps in').last);
      expect(c.leave.byId('lv-1').status, LeaveStatus.approved);
      expect(friday(c).substituted, isTrue);
      expect(friday(c).cancelled, isFalse);
    });

    testWidgets('granted with nobody: the class is cancelled', (tester) async {
      final c = await open(tester, const LeaveDeskPage('lv-1'));
      await tester.scrollUntilVisible(
        find.text('Nobody'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tap(tester, find.text('Nobody'));
      await tap(tester, find.text('Grant and cancel'));
      expect(c.leave.byId('lv-1').status, LeaveStatus.approved);
      expect(friday(c).cancelled, isTrue);
    });

    testWidgets('somebody who does not teach: the duty board follows the decision', (tester) async {
      final c = await open(tester, const LeaveDeskPage('lv-2'));
      expect(find.text('Away tomorrow?'), findsOneWidget);
      await tap(tester, find.text('Grant it'));
      expect(c.leave.byId('lv-2').status, LeaveStatus.approved);
      expect(find.text('Away tomorrow'), findsOneWidget);
    });

    testWidgets('declined with a reason, the class stays', (tester) async {
      final c = await open(tester, const LeaveDeskPage('lv-1'));
      await tap(tester, find.text('Not this time'));
      await tap(tester, find.text('It is an exam week'));
      expect(c.leave.byId('lv-1').status, LeaveStatus.declined);
      expect(find.text('“It is an exam week”'), findsOneWidget);
      expect(find.text('The classes stay as they are.'), findsOneWidget);
      expect(friday(c).teacherId, 'p-nalini');
    });
  });

  group('classes', () {
    ClassSession later(Campus c) => c.timetable
        .sectionDay('CS-2B', DateTime(2026, 7, 14))
        .firstWhere((s) => s.start.hour == 15);

    Widget door() => Builder(
      builder: (context) => Center(
        child: CampusButton('Open', onTap: () => showClass(context, later(context.campus))),
      ),
    );

    testWidgets('moves to a free room and back', (tester) async {
      final c = await open(tester, door());
      final before = later(c).room;
      await tap(tester, find.text('Open'));
      await tap(tester, find.text('Move it to another room'));
      final free = tester
          .widget<Text>(
            find.descendant(of: find.byType(ChoiceWrap<String>), matching: find.byType(Text)).first,
          )
          .data!;
      await tap(tester, find.text(free));
      await tap(tester, find.text('Move to $free'));
      expect(later(c).room, free);
      await tap(tester, find.text('Open'));
      await tap(tester, find.text('Put it back'));
      expect(later(c).room, before);
    });

    testWidgets('gets a colleague and another room, one after the other', (tester) async {
      final c = await open(tester, door());
      await tap(tester, find.text('Open'));
      await tap(tester, find.text('Let someone else take it'));
      await tap(tester, find.text('Prof. Thomas Varghese'));
      await tap(tester, find.text('Give it to Thomas'));
      expect(later(c).teacherId, 'p-thomas');
      await tap(tester, find.text('Open'));
      await tap(tester, find.text('Move it to another room'));
      await tap(tester, find.text('Seminar 2'));
      await tap(tester, find.text('Move to Seminar 2'));
      expect((later(c).teacherId, later(c).room), ('p-thomas', 'Seminar 2'));
    });

    testWidgets('is cancelled after a question', (tester) async {
      final c = await open(tester, door());
      await tap(tester, find.text('Open'));
      await tap(tester, find.text('Cancel this class'));
      expect(later(c).cancelled, isFalse);
      await tap(tester, find.text('Cancel the class'));
      expect(later(c).cancelled, isTrue);
    });
  });

  testWidgets('the alarm rings after a hold and is stood down with a slide', (tester) async {
    final c = await open(tester, const AlarmPage());
    await tap(tester, find.text('Stay inside'));
    await hold(tester, find.text('Hold to ring the alarm'), 200);
    expect(c.safety.emergency, isNull);
    await hold(tester, find.text('Hold to ring the alarm'), 3000);
    expect(c.safety.emergency!.message, startsWith('Stay where you are.'));
    expect(c.safety.emergency!.byId, Cast.admin);
    final knob = tester.getTopLeft(find.byType(SlideToAct)) + const Offset(30, 30);
    await tester.dragFrom(knob, const Offset(360, 0));
    await settle(tester, const Duration(seconds: 2));
    expect(c.safety.emergency, isNull);
  });

  testWidgets('a notice reaches the chosen roles and no others', (tester) async {
    final c = await open(tester, const NoticeForm());
    await tester.enterText(find.byType(EditableText).first, 'Marks are due on Friday');
    await settle(tester);
    await tap(tester, find.text('Next'));
    await tester.enterText(
      find.byType(EditableText).first,
      'Hand them in before 5 at the Clock Tower.',
    );
    await settle(tester);
    await tap(tester, find.text('Next'));
    await tap(tester, find.text(NoticeKind.general.label));
    await settle(tester, const Duration(seconds: 1));
    await tap(tester, find.text('Teachers'));
    await tap(tester, find.text('Done'));
    await tap(tester, find.text('Pin it up'));
    await settle(tester, const Duration(seconds: 3));
    final n = c.board.notices.firstWhere((n) => n.title == 'Marks are due on Friday');
    expect(n.audience, {Role.teacher, Role.admin});
    expect(n.pinned, isFalse);
  });

  group('people', () {
    testWidgets('a flower shows its role, the search finds a name', (tester) async {
      await open(tester, const PeoplePage(), size: const Size(390, 844));
      expect(find.text('Dr. Kavya Raman'), findsNothing);
      await tester.tap(
        find.descendant(of: find.byType(Pond), matching: find.textContaining('Teachers')),
      );
      await settle(tester);
      expect(find.text('Teachers, 5'), findsOneWidget);
      expect(find.text('Dr. Kavya Raman'), findsOneWidget);
      expect(find.text('Harpreet Singh'), findsNothing);
      // The page has scrolled to show them. The search field is at its top.
      await scrollOn(tester, find.byType(CustomScrollView), -500);
      await settle(tester);
      await tester.enterText(find.byType(EditableText), 'harpreet');
      await settle(tester, const Duration(seconds: 1));
      expect(find.byType(Pond), findsNothing);
      await tester.tap(find.text('Harpreet Singh'));
      await settle(tester, const Duration(seconds: 1));
      expect(find.byType(PersonPage), findsOneWidget);
    });

    testWidgets('a page says what somebody did lately, but never that they saw the doctor', (
      tester,
    ) async {
      final opened = <AppLink>[];
      final c = await open(
        tester,
        const PersonPage(Cast.student),
        size: const Size(390, 2600),
        onLink: (_, link) => opened.add(link),
      );
      expect(c.health.visits.where((v) => v.personId == Cast.student), isNotEmpty);
      await tester.tap(find.textContaining('Outpass to').first);
      expect(opened.single.kind, LinkKind.outpass);
      expect(find.text('Bonafide certificate'), findsOneWidget);
      expect(find.text('Fan makes a grinding noise'), findsOneWidget);
      expect(find.textContaining('are private. You cannot see them here.'), findsOneWidget);
      for (final v in c.health.visits.where((v) => v.personId == Cast.student)) {
        expect(find.textContaining(v.reason), findsNothing);
      }
    });

    testWidgets('access is paused and given back', (tester) async {
      final c = await open(tester, const PersonPage(Cast.student));
      await tap(tester, find.byType(Switch));
      expect(c.people.byId(Cast.student).active, isFalse);
      expect(find.textContaining('Paused. Ira'), findsOneWidget);
      await tap(tester, find.byType(Switch));
      expect(c.people.byId(Cast.student).active, isTrue);
    });

    testWidgets('nobody can pause themselves', (tester) async {
      final c = await open(tester, const PersonPage(Cast.admin));
      await tap(tester, find.byType(Switch));
      expect(c.people.byId(Cast.admin).active, isTrue);
    });
  });

  testWidgets('everything works with little motion on a small phone', (tester) async {
    await open(tester, const DeskPage(), calm: true, size: const Size(360, 690), scale: 1.3);
    await tester.tap(find.text('Next slip'));
    await settle(tester);
    await tester.tapAt(tester.getTopLeft(find.byType(InTray)) + const Offset(160, 120));
    await settle(tester, const Duration(seconds: 1));
    expect(
      find.byType(LeaveDeskPage).evaluate().length + find.byType(SealPage).evaluate().length,
      1,
    );
  });
}
