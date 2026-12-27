import 'package:campus/app/app.dart';
import 'package:campus/app/registry.dart';
import 'package:campus/app/role_shell.dart';
import 'package:campus/core/core.dart';
import 'package:campus/features/shared/shared_module.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/journey.dart';
import '../support/shots.dart';
import '../support/stage.dart';

const _line = 'A new day on campus. Everything starts afresh.';
final _late = DateTime(2026, 7, 14, 23, 52);

/// Midnight passes while somebody holds the phone. The example day begins
/// again, but never while they are in the middle of something, and one line on
/// the screen says so.
void main() {
  setUpAll(loadFonts);

  for (final role in Role.values) {
    testWidgets('${role.name}: midnight on every tab', (tester) async {
      final j = await Journey.begin(tester, role, at: _late);
      for (final (i, tab) in [...moduleFor(role).tabs, campusTab].indexed) {
        await j.tab(tab.label);
        // Things made today that are gone tomorrow.
        final made = _made(j.campus);
        await j.wait(15000);
        j.misses(_line);
        await j.later(const Duration(minutes: 10));
        j.sees(_line, times: 1);
        expect(j.campus.over, isFalse);
        expect(made.any(j.campus.has), isFalse);
        expect(j.campus.clock.today, DateTime(2026, 7, 15 + i));
        expect(
          tester.widget<BloomNavBar>(find.byType(BloomNavBar)).index,
          i,
          reason: 'nobody is sent to another tab',
        );
        await j.later(const Duration(hours: 23, minutes: 50));
      }
    });
  }

  testWidgets('what somebody writes stays, can be sent, and only then the day begins', (
    tester,
  ) async {
    final j = await Journey.begin(tester, Role.student, at: _late);
    await j.lookUp('Ask for a repair');
    await j.tap('Door or other');
    await j.type('It hums all night', into: 'In your own words');
    await j.later(const Duration(minutes: 10));
    j
      ..misses(_line)
      ..sees('It hums all night');
    expect(j.campus.over, isTrue);
    await j.back();
    j.misses(_line);
    await j.back();
    j.sees(_line);
    expect(j.campus.over, isFalse);
  });

  testWidgets('it begins once the last page is out of sight', (tester) async {
    final j = await Journey.begin(tester, Role.student, at: _late);
    final order = j.campus.canteen.place(Cast.student, {'coffee': 1})!;
    tester.element(find.byType(RoleShell)).openLink(AppLink(LinkKind.order, order.id));
    await j.wait();
    j.campus.canteen.cancel(order.id);
    await j.later(const Duration(minutes: 10));
    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    // Another minute begins while the page slides out.
    j.campus.clock.shift += const Duration(minutes: 1);
    await tester.pump(const Duration(milliseconds: 16));
    j.sees('Nothing was cooked');
    expect(j.campus.over, isTrue);
    await j.wait(1200);
    j.sees(_line);
    expect(j.campus.over, isFalse);
  });

  testWidgets('a bus on the road drives to the end of its day', (tester) async {
    final j = await Journey.begin(
      tester,
      Role.transport,
      at: _late,
      before: (c) => c.transit.start('r-lake'),
    );
    await j.later(const Duration(minutes: 10));
    j.misses(_line);
    final stops = TransitStore.routes.first.stops.length;
    for (var i = 0; i < stops; i++) {
      j.campus.transit
        ..roll('r-lake', 1)
        ..arrive('r-lake');
    }
    expect(j.campus.transit.trip('r-lake').status, TripStatus.finished);
    await j.later(const Duration(minutes: 1));
    j.sees(_line);
  });

  testWidgets('food and a tree are waited for, and so is the word where to go', (tester) async {
    final j = await Journey.begin(tester, Role.student, at: _late);
    final c = j.campus, order = c.canteen.place(Cast.student, {'coffee': 1})!;
    c.grove.begin(25, 'CS201');
    c.safety.broadcast('Stay inside.', Cast.guard);
    await j.later(const Duration(minutes: 10));
    c.safety.standDown();
    await j.later(const Duration(minutes: 1));
    for (var i = 0; i < 3; i++) {
      j.misses(_line);
      c.canteen.advance(order.id);
    }
    await j.later(const Duration(minutes: 1));
    j.misses(_line);
    await j.later(const Duration(minutes: 20));
    c.grove.ripen();
    await j.later(const Duration(minutes: 1));
    // The line waits until the message about the food has gone.
    await j.wait(6000);
    j.sees(_line);
    expect(c.canteen.liveOrderOf(Cast.student), isNull);
  });

  testWidgets('what was just on its way out is there again afresh', (tester) async {
    final j = await Journey.begin(tester, Role.facilities, at: _late);
    j.campus.jobs.finish('jb-4');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    await j.later(const Duration(minutes: 10));
    j.sees(_line);
    expect(j.campus.jobs.byId('jb-4').open, isTrue);
  });

  testWidgets('while nobody is signed in, nobody hears about it', (tester) async {
    usePhone(tester);
    final t = testCampus(at: _late);
    await tester.pumpWidget(CampusApp(campus: t.campus, session: t.session, alive: false));
    await settle(tester);
    t.campus.clock.shift += const Duration(minutes: 10);
    await settle(tester);
    expect(t.campus.over, isFalse);
    expect(find.text(_line), findsNothing);
  });

  group('coming back', () {
    Future<Campus> open(
      WidgetTester tester,
      Role role, {
      bool newDay = false,
      void Function(Campus)? before,
    }) async {
      usePhone(tester);
      final t = testCampus(at: _late, role: role);
      before?.call(t.campus);
      await tester.pumpWidget(CampusApp(campus: t.campus, session: t.session, newDay: newDay));
      await settle(tester);
      return t.campus;
    }

    Future<void> away(WidgetTester tester, Campus c, Duration by) async {
      void go(AppLifecycleState to) => tester.binding.handleAppLifecycleStateChanged(to);
      [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused].forEach(go);
      await tester.pump(const Duration(milliseconds: 100));
      c.clock.shift += by;
      [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed].forEach(go);
      await settle(tester);
    }

    bool canPop(WidgetTester tester) =>
        Navigator.of(tester.element(find.byType(RoleShell, skipOffstage: false))).canPop();

    testWidgets('after midnight says so, and so does opening the app the next day', (tester) async {
      final c = await open(tester, Role.guardian);
      await away(tester, c, const Duration(hours: 9));
      expect(find.text(_line), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await open(tester, Role.guardian, newDay: true);
      expect(find.text(_line), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await open(tester, Role.guardian);
      expect(find.text(_line), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('after a few minutes finds the page still open, the next morning the tabs', (
      tester,
    ) async {
      final c = await open(tester, Role.student);
      tester.element(find.byType(RoleShell)).openLink(const AppLink(LinkKind.outpass, 'op-2'));
      await settle(tester);
      await away(tester, c, const Duration(minutes: 20));
      expect((c.over, canPop(tester)), (true, true));
      expect(find.text(_line), findsNothing);
      await away(tester, c, const Duration(hours: 8));
      expect((c.over, canPop(tester)), (false, false));
      expect(find.text(_line), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('the next morning nothing is waited for', (tester) async {
      final c = await open(tester, Role.transport, before: (c) => c.transit.start('r-lake'));
      await away(tester, c, const Duration(hours: 8));
      expect(c.over, isFalse);
      expect(c.transit.trip('r-lake').status, isNot(TripStatus.running));
      await tester.pumpWidget(const SizedBox());
    });
  });

  for (final role in Role.values) {
    testWidgets('${role.name}: pages about things of yesterday say that they are gone', (
      tester,
    ) async {
      final j = await Journey.begin(tester, role);
      for (var i = 0; i < _made(j.campus).length; i++) {
        final link = _made(j.campus)[i];
        tester.element(find.byType(RoleShell)).openLink(link);
        await j.wait(700);
        j.campus.reset();
        await j.wait(400);
        expect(tester.takeException(), isNull, reason: 'looking at $link');
        await j.home();
      }
    });
  }
}

/// Makes one new thing of every kind, none of them part of the example day, and
/// returns the links to them.
List<AppLink> _made(Campus c) {
  final now = c.clock.now, me = Cast.student;
  return [
    AppLink(
      LinkKind.outpass,
      c.outpass
          .request(
            studentId: me,
            kind: PassKind.outing,
            reason: 'Tea',
            destination: 'Old Town',
            leaveAt: now,
            backBy: now.add(const Duration(minutes: 5)),
          )
          .id,
    ),
    AppLink(LinkKind.order, c.canteen.walkIn(c.people.section('CS-2A')[3].id, {'coffee': 1}).id),
    AppLink(
      LinkKind.work,
      c.work
          .post(
            code: 'CS201',
            section: 'CS-2A',
            title: 'Queues',
            brief: 'Two pages',
            due: now,
            points: 20,
          )
          .id,
    ),
    AppLink(
      LinkKind.invoice,
      c.finance
          .raise(
            studentId: me,
            title: 'Lab coat',
            lines: const [InvoiceLine('Coat', 450)],
            due: now,
          )
          .id,
    ),
    AppLink(
      LinkKind.visitor,
      c.gate
          .invite(
            name: 'Asha Rao',
            phone: '12450 55501',
            purpose: 'Tea',
            hostId: me,
            expectedAt: now,
          )
          .id,
    ),
    AppLink(LinkKind.parcel, c.gate.receive(personId: me, carrier: 'Redstart').id),
    AppLink(LinkKind.alert, c.safety.raise(personId: me, place: 'Kaveri House').id),
    AppLink(
      LinkKind.job,
      c.jobs
          .raise(
            kind: JobKind.power,
            title: 'The fan hums',
            detail: '',
            place: 'Kaveri 206',
            by: me,
          )
          .id,
    ),
    AppLink(
      LinkKind.applicant,
      c.admissions
          .enquire(
            name: 'Asmi Rana',
            programmeId: AdmissionStore.programmes.first.id,
            city: 'Leh',
            phone: '13120 55512',
            source: 'Website',
          )
          .id,
    ),
    AppLink(
      LinkKind.loan,
      [
        me,
        for (final p in c.people.section('CS-2B')) p.id,
      ].map((id) => c.library.issue('b12', id)).nonNulls.first.id,
    ),
    AppLink(LinkKind.visit, c.health.book(personId: me, reason: 'Cough', at: now).id),
    AppLink(
      LinkKind.notice,
      c.board
          .post(
            title: 'Kite day',
            body: 'Bring string.',
            byId: Cast.admin,
            kind: NoticeKind.general,
          )
          .id,
    ),
    AppLink(
      LinkKind.event,
      c.board
          .announce(
            title: 'Kite day',
            host: 'Sports Council',
            about: 'Bring string.',
            place: 'Palash Grounds',
            start: now,
            by: Cast.admin,
          )
          .id,
    ),
    AppLink(
      LinkKind.leave,
      c.leave.ask(personId: Cast.teacher, from: now, to: now, reason: 'A wedding').id,
    ),
    AppLink(LinkKind.paper, c.papers.ask(me, PaperKind.values.first, 'For the bank').id),
    AppLink(LinkKind.found, c.board.reportFound(what: 'Umbrella', place: 'Bus Bay', byId: me).id),
    AppLink(LinkKind.bed, c.hostel.askForBed(me, why: 'It is loud at night').id),
    AppLink(
      LinkKind.poll,
      c.polls
          .ask(
            byId: Cast.teacher,
            section: 'CS-2A',
            question: 'Which week?',
            options: const ['This', 'Next'],
          )
          .id,
    ),
  ];
}
