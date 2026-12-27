import 'package:campus/core/core.dart';
import 'package:campus/features/shared/requests/leave/range_calendar.dart';
import 'package:campus/features/shared/requests/requests.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shots.dart';
import '../support/stage.dart';

/// What people ask for with a slip: repairs, the doctor, leave and more.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFonts);

  /// Opens [link] and lets links lead to further requests, as the shell does.
  Future<({Campus campus, Session session, List<AppLink> followed})> open(
    WidgetTester tester,
    AppLink link, {
    Role role = Role.student,
    void Function(Campus)? before,
    bool calm = true,
    Size size = const Size(390, 844),
    double scale = 1,
  }) async {
    usePhone(tester, size: size);
    final t = testCampus(role: role);
    before?.call(t.campus);
    final followed = <AppLink>[];
    await tester.pumpWidget(
      stage(
        campus: t.campus,
        session: t.session,
        calm: calm,
        textScale: scale,
        onLink: (context, to) {
          followed.add(to);
          if (requestsPage(context, to) case final page?) {
            Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
          }
        },
        child: Builder(builder: (context) => requestsPage(context, link)!),
      ),
    );
    await settle(tester);
    return (campus: t.campus, session: t.session, followed: followed);
  }

  Future<void> tap(WidgetTester tester, String text) async {
    final target = find.text(text).last;
    await tester.ensureVisible(target);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(target);
    await settle(tester, const Duration(seconds: 1));
  }

  /// Tears the slip off and waits until it has flown.
  Future<void> tear(WidgetTester tester, String text) async {
    await tap(tester, text);
    await settle(tester, const Duration(seconds: 3));
  }

  const kinds = [
    LinkKind.job,
    LinkKind.visit,
    LinkKind.leave,
    LinkKind.visitor,
    LinkKind.parcel,
    LinkKind.outpass,
    LinkKind.order,
    LinkKind.invoice,
    LinkKind.wallet, //
    LinkKind.work,
    LinkKind.register,
    LinkKind.result,
    LinkKind.applicant,
    LinkKind.loan,
    LinkKind.paper,
    LinkKind.poll,
  ];

  testWidgets('every kind opens for every role, also when the item is gone', (tester) async {
    for (final role in Role.values) {
      for (final kind in kinds) {
        for (final id in [null, 'gone', 'gone@2026-7-14']) {
          await open(tester, AppLink(kind, id), role: role, size: const Size(360, 690), scale: 1.3);
          expect(tester.takeException(), isNull, reason: '$role $kind $id');
          if (id != null && kind != LinkKind.wallet) {
            expect(find.text('This slip is gone'), findsOneWidget, reason: '$role $kind $id');
          }
          await tester.pumpWidget(const SizedBox());
        }
      }
    }
  }, timeout: const Timeout(Duration(minutes: 4)));

  testWidgets('leaves kinds that others own alone', (tester) async {
    await open(tester, const AppLink(LinkKind.job));
    final context = tester.element(find.byType(Scaffold));
    for (final kind in [
      LinkKind.inbox,
      LinkKind.map,
      LinkKind.trip,
      LinkKind.settings,
      LinkKind.sos,
      LinkKind.notice,
      LinkKind.event,
      LinkKind.found,
      LinkKind.thread,
      LinkKind.alert,
      LinkKind.card,
    ]) {
      expect(requestsPage(context, AppLink(kind)), isNull, reason: kind);
    }
  });

  testWidgets('asking for a repair', (tester) async {
    final t = await open(tester, const AppLink(LinkKind.job));
    final before = t.campus.jobs.all.length;
    await tap(tester, 'Ask for a repair');
    await tap(tester, 'Water');
    await tap(tester, 'It drips');
    await tap(tester, 'Next');
    await tap(tester, 'Urgent');
    await tap(tester, 'Done');
    await tear(tester, 'Tear off and send');
    expect(t.campus.jobs.all.length, before + 1);
    final job = t.campus.jobs.all.first;
    expect(
      (job.kind, job.urgent, job.raisedBy, job.status),
      (JobKind.water, true, Cast.student, JobStatus.raised),
    );
    expect(t.campus.inbox.of(Cast.warden).first.link, AppLink(LinkKind.job, job.id));
    expect(find.byType(JobSlip), findsOneWidget);
  });

  testWidgets('signing a repair off with petals, or sending it back', (tester) async {
    Job finished(Campus c) {
      final j = c.jobs.raise(
        kind: JobKind.water,
        title: 'Tap drips',
        detail: '',
        place: 'Room 206',
        placeId: 'kaveri',
        by: Cast.student,
        urgent: false,
      );
      c.jobs
        ..assign(j.id, Cast.fixer)
        ..start(j.id)
        ..finish(j.id, note: 'New washer.');
      return j;
    }

    late Job good;
    late Job bad;
    final t = await open(
      tester,
      const AppLink(LinkKind.job),
      size: const Size(390, 1500),
      before: (c) {
        good = finished(c);
        bad = finished(c);
      },
    );
    tester.element(find.byType(Scaffold)).openLink(AppLink(LinkKind.job, good.id));
    await settle(tester);
    // Pull one petal off.
    await tester.tapAt(tester.getCenter(find.byType(PetalRating)) - const Offset(0, 40));
    await settle(tester, const Duration(seconds: 1));
    await tap(tester, 'It works');
    expect(good.status, JobStatus.confirmed);
    expect(good.rating, inInclusiveRange(1, 5));

    tester.element(find.byType(Scaffold).last).openLink(AppLink(LinkKind.job, bad.id));
    await settle(tester);
    await tap(tester, 'Still broken');
    expect(bad.open, isTrue);
    expect(t.campus.inbox.of(Cast.fixer).first.title, startsWith('Still broken: '));
    await settle(tester, const Duration(seconds: 5));
  });

  testWidgets('seeing the doctor, from the slip to the note', (tester) async {
    final t = await open(tester, const AppLink(LinkKind.visit), size: const Size(390, 1500));
    final health = t.campus.health;
    await tap(tester, 'See the doctor');
    await tap(tester, 'My throat');
    await tap(tester, 'Next');
    await tap(tester, 'I am coming now');
    await tap(tester, 'Done');
    await tear(tester, 'Tear off and book');
    final visit = health.of(Cast.student).firstWhere((v) => v.status == VisitStatus.booked);
    expect(visit.reason, 'Sore throat');
    expect(find.text('Token ${visit.token} is yours'), findsWidgets);

    await tap(tester, 'I am here');
    expect(visit.status, VisitStatus.waiting);
    expect(find.text('2 people before you'), findsWidgets);
    expect(find.bySemanticsLabel('You, token ${visit.token}'), findsOneWidget);

    health.callNext();
    await settle(tester);
    expect(find.text('1 person before you'), findsWidgets);
    health
      ..finish('vt-1', note: 'Rest.')
      ..callNext(visit.id);
    await settle(tester);
    expect(find.text('Go in, room 1'), findsWidgets);
    health.finish(
      visit.id,
      note: 'Viral.',
      medicines: const {'Lozenges': 'morning, noon and night'},
      restDays: 2,
    );
    await settle(tester, const Duration(seconds: 5));
    expect(find.text('Rest for 2 days'), findsWidgets);
    expect(find.byType(RestSlip), findsOneWidget);
  });

  testWidgets('dragging yourself onto the bench, and cancelling', (tester) async {
    late Visit visit;
    final t = await open(
      tester,
      const AppLink(LinkKind.visit),
      calm: false,
      size: const Size(390, 1500),
      before: (c) =>
          visit = c.health.book(personId: Cast.student, reason: 'Headache', at: c.clock.now),
    );
    // The first try stops half way and slides back.
    await tester.dragFrom(const Offset(348, 420), const Offset(-30, -4));
    await settle(tester);
    expect(visit.status, VisitStatus.booked);
    await tester.dragFrom(const Offset(348, 420), const Offset(-90, -30));
    await settle(tester);
    expect(visit.status, VisitStatus.waiting);
    await tap(tester, 'Cancel the visit');
    await tap(tester, 'Cancel it');
    expect(visit.status, VisitStatus.cancelled);
    expect(t.campus.health.queue, isNot(contains(visit)));
  });

  testWidgets('asking for leave by dragging across the days', (tester) async {
    final t = await open(
      tester,
      const AppLink(LinkKind.leave),
      role: Role.teacher,
      size: const Size(390, 1500),
    );
    await tap(tester, 'Ask for leave');
    final wed = tester.getCenter(find.text('15').first),
        fri = tester.getCenter(find.text('17').first);
    final finger = await tester.startGesture(wed);
    for (var i = 1; i <= 8; i++) {
      await finger.moveTo(Offset.lerp(wed, fri, i / 8)!);
      await tester.pump(const Duration(milliseconds: 20));
    }
    await finger.up();
    await settle(tester);
    expect(find.text('Wed 15 Jul to Fri 17 Jul'), findsWidgets);
    await tap(tester, 'Next');
    await tap(tester, 'Conference');
    await tap(tester, 'Next');
    await tap(tester, 'Dr. Anjali Shenoy');
    await tap(tester, 'Done').catchError((_) {});
    await tear(tester, 'Tear off and send');
    final leave = t.campus.leave.of(Cast.teacher).first;
    expect(
      (leave.days, leave.reason, leave.coverId, leave.status),
      (3, 'Conference', 'p-anjali', LeaveStatus.pending),
    );
    t.campus.leave.decide(leave.id, approve: true);
    await settle(tester, const Duration(seconds: 5));
    expect(find.text('Covered'), findsWidgets);
    expect(t.campus.leave.balance(Cast.teacher), 7);
  });

  testWidgets('more days than are left cannot be sent', (tester) async {
    await open(
      tester,
      const AppLink(LinkKind.leave),
      role: Role.teacher,
      size: const Size(390, 1500),
    );
    await tap(tester, 'Ask for leave');
    await tester.tap(find.text('14').first);
    await settle(tester);
    await tester.tap(find.text('30').first);
    await settle(tester);
    expect(find.text('17 days, but you have 10.'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await settle(tester);
    expect(find.text('Which days?'), findsWidgets);
  });

  testWidgets('the calendar stays where it is while days are picked', (tester) async {
    await open(
      tester,
      const AppLink(LinkKind.leave),
      role: Role.teacher,
      size: const Size(360, 690),
      scale: 1.3,
    );
    await tap(tester, 'Ask for leave');
    double top() => tester.getTopLeft(find.byType(RangeCalendar)).dy;
    final before = top();
    expect(find.text('Which days?').hitTestable(), findsOneWidget);
    for (final day in ['16', '30']) {
      await tester.tap(find.text(day).first);
      await settle(tester);
      expect(top(), closeTo(before, 2), reason: day);
    }
  });

  testWidgets('expecting a guest and throwing them the pass', (tester) async {
    final t = await open(
      tester,
      const AppLink(LinkKind.visitor),
      calm: false,
      size: const Size(390, 1500),
    );
    await tap(tester, 'Expect a visitor');
    await tester.enterText(find.byType(EditableText).first, 'Meera Nair');
    await tester.enterText(find.byType(EditableText).last, '98450 112');
    await settle(tester, const Duration(seconds: 1));
    await tester.tap(find.text('Next'));
    await settle(tester, const Duration(seconds: 1));
    expect(find.text('Who is coming?'), findsOneWidget, reason: 'the number is too short');
    await tester.enterText(find.byType(EditableText).last, '12450 11223');
    await settle(tester, const Duration(seconds: 1));
    await tap(tester, 'Next');
    await tap(tester, 'Family visit');
    await tap(tester, 'Next');
    await tap(tester, 'In half an hour');
    await tap(tester, 'Next');
    await tap(tester, 'On foot');
    await tap(tester, 'Done');
    await tear(tester, 'Tear off the pass');
    final v = t.campus.gate.visitorsOf(Cast.student).first;
    expect(
      (v.name, v.purpose, v.vehicle, v.status),
      ('Meera Nair', 'Family visit', null, VisitorStatus.expected),
    );
    expect(find.text(v.code), findsWidgets);

    await tester.tap(find.bySemanticsLabel('Throw the pass to the guest'));
    await settle(tester, const Duration(seconds: 3));
    expect(find.text('Send the pass'), findsNothing);
    t.campus.gate.checkIn(v.id);
    await settle(tester, const Duration(seconds: 3));
    expect(find.text('Meera is inside'), findsWidgets);
    t.campus.gate.checkOut(v.id);
    await settle(tester, const Duration(seconds: 5));
    expect(find.text('Meera went home'), findsWidgets);
  });

  testWidgets('late in the evening a guest and the doctor are for tomorrow', (tester) async {
    void late(Campus c) => c.clock.jumpTo(20.8);
    var t = await open(
      tester,
      const AppLink(LinkKind.visitor),
      size: const Size(390, 1500),
      before: late,
    );
    await tap(tester, 'Expect a visitor');
    await tester.enterText(find.byType(EditableText).first, 'Meera Nair');
    await tester.enterText(find.byType(EditableText).last, '12450 11223');
    await tap(tester, 'Next');
    await tap(tester, 'Friend');
    await tap(tester, 'Next');
    expect(find.text('In half an hour'), findsNothing);
    await tap(tester, '10:00\u00A0am');
    await tap(tester, 'Next');
    await tap(tester, 'On foot');
    await tap(tester, 'Done');
    await tear(tester, 'Tear off the pass');
    final v = t.campus.gate.visitorsOf(Cast.student).first;
    expect(v.expectedAt.difference(dateOnly(t.campus.clock.now)).inHours, 24 + 10);

    await tester.pumpWidget(const SizedBox());
    t = await open(
      tester,
      const AppLink(LinkKind.visit),
      size: const Size(390, 1500),
      before: late,
    );
    await tap(tester, 'See the doctor');
    await tester.enterText(find.byType(EditableText), 'Sore wrist');
    await tap(tester, 'Next');
    await tap(tester, '9:30\u00A0am');
    await tap(tester, 'Done');
    await tear(tester, 'Tear off and book');
    final visit = t.campus.health.visits.firstWhere(
      (x) => x.personId == Cast.student && x.reason == 'Sore wrist',
    );
    expect(visit.at.difference(dateOnly(t.campus.clock.now)).inMinutes, (24 + 9) * 60 + 30);
    expect(find.text('Come tomorrow'), findsWidgets);
  });

  testWidgets('a guest who is not let in', (tester) async {
    late String id;
    final t = await open(
      tester,
      const AppLink(LinkKind.visitor),
      size: const Size(390, 1500),
      before: (c) {
        final v = c.gate.invite(
          name: 'Meera Nair',
          phone: '9845011223',
          purpose: 'Friend',
          hostId: Cast.student,
          expectedAt: c.clock.now,
        );
        c.gate.turnAway(id = v.id);
      },
    );
    tester.element(find.byType(Scaffold)).openLink(AppLink(LinkKind.visitor, id));
    await settle(tester);
    expect(find.text('Turned away'), findsWidgets);
    expect(find.textContaining('Today, ${Fmt.time(t.campus.clock.now)}. Ask'), findsOneWidget);
    expect(find.text('Send the pass'), findsNothing);
    expect(find.text('Take the pass back'), findsNothing);
  });

  testWidgets('a declined leave says why and leads to other days', (tester) async {
    late String id;
    final t = await open(
      tester,
      const AppLink(LinkKind.leave),
      role: Role.teacher,
      size: const Size(390, 1500),
      before: (c) {
        final from = dateOnly(c.clock.now).add(const Duration(days: 9));
        id = c.leave.ask(personId: Cast.teacher, from: from, to: from, reason: 'Moving house').id;
        c.leave.decide(id, approve: false, reason: 'Exams start that week.');
      },
    );
    final left = t.campus.leave.balance(Cast.teacher);
    tester.element(find.byType(Scaffold)).openLink(AppLink(LinkKind.leave, id));
    await settle(tester);
    expect(find.text('Not this time'), findsWidgets);
    expect(find.textContaining('Exams start that week.'), findsOneWidget);
    expect(t.campus.leave.balance(Cast.teacher), left);
    await tap(tester, 'Ask for other days');
    expect(find.byType(SlipForm), findsOneWidget);
  });

  testWidgets('a guardian announces their own visit', (tester) async {
    final t = await open(
      tester,
      const AppLink(LinkKind.visitor),
      role: Role.guardian,
      size: const Size(390, 1500),
    );
    await tap(tester, 'I am coming to see Ira');
    await tap(tester, 'Coming to see Ira');
    await tap(tester, 'Next');
    await tap(tester, 'Tomorrow');
    await tap(tester, '10:00\u00A0am');
    await tap(tester, 'Next');
    await tap(tester, 'On foot');
    await tap(tester, 'Done');
    await tear(tester, 'Tear off the pass');
    final v = t.campus.gate.visitorsOf(Cast.student).first;
    expect(v.name, t.campus.people.byId(Cast.guardian).name);
    expect(find.text('You are expected'), findsWidgets);
    expect(find.text('Send the pass'), findsNothing);
    expect(t.campus.inbox.of(Cast.student).first.link, AppLink(LinkKind.visitor, v.id));
  });

  testWidgets('a parcel shows its code to its owner only, until it is collected', (tester) async {
    final t = await open(
      tester,
      const AppLink(LinkKind.parcel, 'pc-1'),
      size: const Size(390, 1500),
    );
    final parcel = t.campus.gate.parcel('pc-1');
    final code = find.bySemanticsLabel(RegExp('Code ${parcel.otp.split('').join(' ')}'));
    expect(code, findsOneWidget);
    t.campus.gate.handOver('pc-1', parcel.otp);
    await settle(tester);
    expect(find.text('It is yours now'), findsWidgets);
    expect(find.text('The code is used up.'), findsWidgets);

    await tester.pumpWidget(const SizedBox());
    await open(tester, const AppLink(LinkKind.parcel, 'pc-1'), role: Role.teacher);
    expect(find.text('Ira’s parcel'), findsWidgets);
    expect(find.text(parcel.otp.split('').join(' ')), findsNothing);
    expect(code, findsNothing);
  });

  testWidgets('what is wrong with somebody stays with them and the doctor', (tester) async {
    final t = await open(tester, const AppLink(LinkKind.visit, 'vt-1'), role: Role.accounts);
    expect(find.textContaining(t.campus.health.visit('vt-1').reason), findsNothing);
    expect(find.byType(Handoff), findsOneWidget);
  });

  testWidgets('a hand-off leads to the role that can act', (tester) async {
    final t = await open(tester, const AppLink(LinkKind.leave, 'lv-1'), role: Role.librarian);
    await tester.ensureVisible(find.byType(Handoff));
    await tester.tap(find.byType(Handoff));
    await settle(tester);
    expect(t.session.role, Role.admin);
  });

  testWidgets('own requests open from the lists', (tester) async {
    final t = await open(tester, const AppLink(LinkKind.parcel), size: const Size(390, 1500));
    await tester.tap(find.byType(ParcelSlip).first);
    await settle(tester);
    expect(t.followed.single.kind, LinkKind.parcel);
    expect(find.text('Parcel tag'), findsWidgets);
  });

  testWidgets('starting the campus over while a request is open', (tester) async {
    late Map<String, String> ids;
    for (final kind in [
      LinkKind.job,
      LinkKind.visit,
      LinkKind.leave,
      LinkKind.visitor,
      LinkKind.parcel,
    ]) {
      final t = await open(
        tester,
        AppLink(kind),
        role: Role.teacher,
        before: (c) {
          final now = c.clock.now;
          ids = {
            LinkKind.job: c.jobs
                .raise(
                  kind: JobKind.water,
                  title: 'Tap drips',
                  detail: '',
                  place: 'Banyan Hall',
                  placeId: 'banyan',
                  by: Cast.teacher,
                  urgent: false,
                )
                .id,
            LinkKind.visit: c.health.book(personId: Cast.teacher, reason: 'Headache', at: now).id,
            LinkKind.leave: c.leave
                .ask(personId: Cast.teacher, from: now, to: now, reason: 'Conference')
                .id,
            LinkKind.visitor: c.gate
                .invite(
                  name: 'Meera Nair',
                  phone: '9845011223',
                  purpose: 'Meeting',
                  hostId: Cast.teacher,
                  expectedAt: now,
                )
                .id,
            LinkKind.parcel: c.gate.receive(personId: Cast.teacher, carrier: 'Town Post').id,
          };
        },
      );
      tester.element(find.byType(Scaffold)).openLink(AppLink(kind, ids[kind]));
      await settle(tester);
      expect(find.text('This slip is gone'), findsNothing, reason: kind);
      t.campus.reset();
      await settle(tester, const Duration(seconds: 6));
      expect(tester.takeException(), isNull, reason: kind);
      expect(find.text('This slip is gone'), findsOneWidget, reason: kind);
      await tester.pumpWidget(const SizedBox());
    }
  });
}
