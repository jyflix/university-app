import 'package:campus/core/core.dart';
import 'package:campus/features/facilities/jobs/jobs_page.dart';
import 'package:campus/features/facilities/mains/mains_page.dart';
import 'package:campus/features/student/living/room/room_scene.dart';
import 'package:campus/features/student/living/tab/living_home.dart';
import 'package:campus/features/warden/house/house_page.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shots.dart';
import '../support/stage.dart';

Future<Campus> _open(
  WidgetTester tester,
  Widget page,
  Role role, {
  void Function(Campus c)? before,
  bool calm = false,
}) async {
  usePhone(tester);
  final t = testCampus(role: role);
  before?.call(t.campus);
  await tester.pumpWidget(stage(campus: t.campus, session: t.session, calm: calm, child: page));
  await settle(tester);
  return t.campus;
}

Future<void> _tap(WidgetTester tester, Finder it) async {
  await tester.tap(it.last);
  await settle(tester);
}

void _powerCut(Campus c) => c.outages.switchOff(
  Supply.power,
  'kaveri',
  until: c.clock.now.add(const Duration(hours: 1)),
  why: 'The fuse box is being changed',
  byId: Cast.fixer,
);

/// The technician switches water or power off for a while, and everybody it
/// concerns hears of it.
void main() {
  setUpAll(loadFonts);

  for (final calm in [false, true]) {
    testWidgets(
      'water is switched off and on again, and everyone there hears it${calm ? ', calm' : ''}',
      (tester) async {
        final c = await _open(tester, const MainsPage(), Role.facilities, calm: calm);
        expect(find.text('Everything runs'), findsWidgets);
        await _tap(tester, find.bySemanticsLabel('Water, on'));
        await _tap(tester, find.text('2 hours'));
        await _tap(tester, find.text('A pipe has burst'));
        await _tap(tester, find.text('Switch the water off'));
        expect(find.text('No water'), findsWidgets);
        final o = c.outages.off(Supply.water, 'kaveri')!;
        expect(o.until, DateTime(2026, 7, 14, 12, 20));
        for (final who in [Cast.student, Cast.warden]) {
          expect(c.inbox.of(who).first.title, 'No water in Kaveri House');
          expect(c.inbox.of(who).first.body, 'A pipe has burst. It is back at 12:20\u00A0pm.');
        }
        expect(
          c.board.noticesFor(c.people.byId(Cast.student)).any((n) => n.id == o.noticeId),
          isTrue,
        );
        // The librarian has nothing to do with it and gets no message.
        expect(c.inbox.of(Cast.librarian).any((m) => m.title.startsWith('No water')), isFalse);

        await _tap(tester, find.text('30 min more'));
        expect(o.until, DateTime(2026, 7, 14, 12, 50));
        expect(c.inbox.of(Cast.student).first.title, 'No water until 12:50\u00A0pm');
        expect(c.board.notice(o.noticeId!).body, 'A pipe has burst. It is back at 12:50\u00A0pm.');

        await _tap(tester, find.bySemanticsLabel('Water, off'));
        expect(c.outages.off(Supply.water, 'kaveri'), isNull);
        expect(c.inbox.of(Cast.student).first.title, 'Water is back');
        expect(c.board.notices.any((n) => n.id == o.noticeId), isFalse);
        await tester.pump(const Duration(seconds: 6));
      },
    );
  }

  testWidgets('what is planned can be called off', (tester) async {
    final c = await _open(tester, const MainsPage(), Role.facilities);
    expect(c.outages.open.single.isAhead(c.clock.now), isTrue);
    await _tap(tester, find.text('Call off'));
    expect(c.outages.open, isEmpty);
    expect(c.inbox.of(Cast.student).first.title, 'Water stays on');
  });

  testWidgets('without power it is dark in the room, and the headline says until when', (
    tester,
  ) async {
    final c = await _open(tester, const LivingHome(), Role.student, before: _powerCut);
    expect(find.text('No power until 11:20'), findsWidgets);
    expect(tester.widget<RoomScene>(find.byType(RoomScene)).lamp, isFalse);
    c.outages.switchOn(c.outages.off(Supply.power, 'kaveri')!.id);
    await settle(tester);
    expect(find.text('No power until 11:20'), findsNothing);
    expect(tester.widget<RoomScene>(find.byType(RoomScene)).lamp, isTrue);
  });

  testWidgets('the warden reads it on the first tab, and it goes when the time is over', (
    tester,
  ) async {
    final c = await _open(tester, const HousePage(), Role.warden, before: _powerCut);
    expect(find.text('No power until 11:20\u00A0am'), findsOneWidget);
    c.outages.off(Supply.power, 'kaveri')!.until = c.clock.now;
    expect(c.outages.offAt('kaveri'), isEmpty);
  });

  testWidgets('the jobs lead to the switches', (tester) async {
    await _open(tester, const JobsPage(), Role.facilities);
    for (var i = 0; i < 8 && find.text('Switches').evaluate().isEmpty; i++) {
      await tester.drag(find.byType(CustomScrollView).last, const Offset(0, -260));
      await tester.pump(const Duration(milliseconds: 400));
    }
    await Scrollable.ensureVisible(tester.element(find.text('Switches')), alignment: .5);
    await settle(tester);
    expect(find.text('No water in Kaveri House'), findsOneWidget);
    await _tap(tester, find.text('Switches'));
    expect(find.byType(MainsPage), findsOneWidget);
  });

  test('what comes back at the promised hour takes its notice along', () {
    final c = testCampus().campus;
    _powerCut(c);
    final id = c.outages.off(Supply.power, 'kaveri')!.noticeId;
    c.outages.runOut();
    expect(c.board.notices.any((n) => n.id == id), isTrue);
    c.clock.jumpTo(12);
    expect(c.outages.offAt('kaveri'), isEmpty);
    expect(c.board.notices.any((n) => n.id == id), isFalse);
    // The notice about the water tomorrow is still on the board.
    expect(c.board.notices.any((n) => n.id == 'nt-2'), isTrue);
  });

  test('an outage is saved, and nothing is switched off twice', () {
    final a = testCampus().campus;
    _powerCut(a);
    _powerCut(a);
    expect(a.outages.offAt('kaveri'), hasLength(1));
    final b = Campus(clock: a.clock, persist: false);
    expect(b.decode(a.encode()), isTrue);
    expect(
      [for (final o in b.outages.all) (o.supply, o.placeId, o.why, o.until)],
      [for (final o in a.outages.all) (o.supply, o.placeId, o.why, o.until)],
    );
  });
}
