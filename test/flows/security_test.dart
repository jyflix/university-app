import 'package:campus/app/app.dart';
import 'package:campus/core/core.dart';
import 'package:campus/features/security/alerts/broadcast_page.dart';
import 'package:campus/features/security/gate/callers.dart';
import 'package:campus/features/security/gate/gate_page.dart';
import 'package:campus/features/security/gate/pass_page.dart';
import 'package:campus/features/security/gate/read_page.dart';
import 'package:campus/features/security/parcels/parcel_page.dart';
import 'package:campus/features/security/rounds/rounds_page.dart';
import 'package:campus/features/security/visitors/guest_page.dart';
import 'package:campus/features/security/visitors/visitors_page.dart';

import '../support/shots.dart';
import '../support/stage.dart';
import '../support/tests.dart';

/// The guard at the gate: passes, codes, visitors, parcels and rounds.
void main() {
  setUpAll(loadFonts);

  Future<Campus> open(
    WidgetTester tester,
    Widget page, {
    bool calm = false,
    Size size = const Size(390, 1500),
    void Function(Campus c)? before,
  }) async {
    usePhone(tester, size: size);
    final t = testCampus(role: Role.security);
    before?.call(t.campus);
    await tester.pumpWidget(stage(campus: t.campus, session: t.session, calm: calm, child: page));
    await settle(tester, const Duration(seconds: 1));
    return t.campus;
  }

  Finder said(String label) => find.bySemanticsLabel(label);

  testWidgets('a push on the punch lets the next one out', (tester) async {
    final campus = await open(tester, const GatePage(), before: (c) => c.gate.visitors.clear());
    final first = callersNow(campus).first;
    expect(find.text('${first.short} is leaving'), findsWidgets);
    await tester.drag(said('Punch ${first.name} out'), const Offset(0, -90));
    await settle(tester, const Duration(seconds: 1));
    expect(campus.outpass.byId(first.link.id!).status, PassStatus.out);
    expect(find.text('${first.short} is off'), findsWidgets);
    // The barrier comes down and the next person steps up.
    await settle(tester, const Duration(seconds: 5));
    expect(find.text('${callersNow(campus).first.short} is early'), findsWidgets);
    // The punch does not let anybody out before their time.
    final next = callersNow(campus).first;
    await tester.tap(said('Punch ${next.name} out'));
    await settle(tester);
    expect(campus.outpass.byId(next.link.id!).status, PassStatus.approved);
  }, moves: true);

  testWidgets('calm: no walk, same result', (tester) async {
    final campus = await open(
      tester,
      const GatePage(),
      calm: true,
      before: (c) => c.gate.visitors.clear(),
    );
    final first = callersNow(campus).first;
    await tester.tap(said('Punch ${first.name} out'));
    await settle(tester, const Duration(milliseconds: 300));
    expect(campus.outpass.byId(first.link.id!).status, PassStatus.out);
    expect(find.text('${callersNow(campus).first.short} is early'), findsWidgets);
    expect(find.textContaining('${first.short} is off. '), findsOneWidget);
    await settle(tester, const Duration(seconds: 3));
  });

  testWidgets('calm on a small phone: a punch further down shows the gate again', (tester) async {
    final campus = await open(tester, const GatePage(), calm: true, size: const Size(360, 640));
    final first = callersNow(campus).first;
    await tester.dragFrom(const Offset(180, 420), const Offset(0, -110));
    await settle(tester, const Duration(milliseconds: 600));
    final page = tester.state<ScrollableState>(find.byType(Scrollable).first).position;
    expect(page.pixels, greaterThan(40));
    await tester.tap(said('Punch ${first.name} out'));
    await settle(tester, const Duration(milliseconds: 300));
    expect(campus.outpass.byId(first.link.id!).status, PassStatus.out);
    expect(page.pixels, 0);
  });

  testWidgets('somebody late is punched in and the warden hears of it', (tester) async {
    final campus = await open(tester, const PassPage('op-8', here: true));
    final pass = campus.outpass.byId('op-8');
    await tester.tap(find.text('Punch in and open'));
    await settle(tester, const Duration(seconds: 5));
    expect(pass.status, PassStatus.returned);
    expect(campus.inbox.of(Cast.warden).first.title, contains('is back, '));
    expect(campus.inbox.of(Cast.warden).first.link, const AppLink(LinkKind.outpass, 'op-8'));
    expect(find.textContaining('late'), findsWidgets);
  });

  testWidgets('a pass without a stamp stays shut', (tester) async {
    final campus = await open(tester, const PassPage('op-3'));
    expect(find.text('No stamp yet'), findsWidgets);
    expect(find.text('Punch out and open'), findsNothing);
    expect(campus.outpass.byId('op-3').status, PassStatus.consented);
  });

  testWidgets('early out needs a long press', (tester) async {
    final campus = await open(tester, const PassPage('op-6'));
    final g = await tester.startGesture(tester.getCenter(find.textContaining('Hold to let')));
    await settle(tester, const Duration(milliseconds: 1400));
    await g.up();
    await settle(tester, const Duration(seconds: 5));
    expect(campus.outpass.byId('op-6').status, PassStatus.out);
  });

  testWidgets('a code opens its pass, a wrong one does not', (tester) async {
    final campus = await open(tester, const ReadPage());
    Future<void> type(String code) async {
      for (final d in code.split('')) {
        await tester.tap(said(d).last);
        await settle(tester, const Duration(milliseconds: 200));
      }
      await settle(tester, const Duration(seconds: 1));
    }

    await type('0000');
    expect(find.textContaining('No pass has 0000'), findsOneWidget);
    await type(campus.gate.visitor('vs-1').code.substring(3));
    expect(find.byType(GuestPage), findsOneWidget);
  });

  testWidgets('a guest is let in, seen out, and another turned away', (tester) async {
    final campus = await open(tester, const GuestPage('vs-1'));
    await tester.tap(find.text('Let Dr. Menon in'));
    await settle(tester, const Duration(seconds: 6));
    expect(campus.gate.visitor('vs-1').status, VisitorStatus.inside);
    await tester.tap(find.text('See Dr. Menon out'));
    await settle(tester, const Duration(seconds: 6));
    expect(campus.gate.visitor('vs-1').status, VisitorStatus.left);

    final other = await open(tester, const GuestPage('vs-2'));
    await tester.tap(find.text('Turn away'));
    await settle(tester, const Duration(seconds: 1));
    await tester.tap(find.text('Turn away').last);
    await settle(tester, const Duration(seconds: 3));
    expect(other.gate.visitor('vs-2').status, VisitorStatus.turnedAway);
  });

  testWidgets(
    'more people than the picture holds: the note shows them all, a tap calls one to the bar',
    (tester) async {
      final campus = await open(
        tester,
        const GatePage(),
        before: (c) {
          for (final name in ['Asha Rane', 'Bina Sheth', 'Chetan Lal', 'Dev Anand']) {
            c.gate.invite(
              name: name,
              phone: '12450 55500',
              purpose: 'Meeting',
              hostId: Cast.warden,
              expectedAt: c.clock.now.subtract(const Duration(minutes: 30)),
            );
          }
        },
      );
      final all = callersNow(campus);
      await tester.tap(said('${all.length - 3} more people wait at the gate'));
      await settle(tester, const Duration(seconds: 1));
      for (final c in all) {
        expect(find.text(c.name), findsWidgets, reason: c.name);
      }
      final last = all.last;
      await tester.tap(find.text(last.name).last);
      await settle(tester, const Duration(seconds: 3));
      expect(find.text('Tap someone to call them to the bar.'), findsNothing);
      expect(find.textContaining('${last.short} is'), findsWidgets);
    },
  );

  testWidgets('the list of visitors sees a guest out by itself', (tester) async {
    final campus = await open(tester, const VisitorsPage());
    final inside = campus.gate.visitorsWith(VisitorStatus.inside);
    await tester.tap(find.text('See out').first);
    await settle(tester, const Duration(seconds: 1));
    final gone = [
      for (final v in inside)
        if (v.status == VisitorStatus.left) v,
    ];
    expect(gone, hasLength(1));
    expect(gone.single.outAt, campus.clock.now);
    await settle(tester, const Duration(seconds: 5));
  });

  testWidgets('a pass pulled off its hook lets the guest in', (tester) async {
    final campus = await open(tester, const VisitorsPage());
    await tester.drag(find.text('Suresh'), const Offset(0, 90));
    await settle(tester);
    expect(campus.gate.visitor('vs-2').status, VisitorStatus.inside);
    expect(find.text('2 guests to come'), findsWidgets);
  });

  testWidgets('a parcel needs the right four digits', (tester) async {
    final campus = await open(tester, const ParcelPage('pc-1'));
    final otp = campus.gate.parcel('pc-1').otp;
    Future<void> type(String code) async {
      for (final d in code.split('')) {
        await tester.tap(said(d).last);
        await settle(tester, const Duration(milliseconds: 200));
      }
      await settle(tester, const Duration(seconds: 1));
    }

    await type(otp == '1111' ? '2222' : '1111');
    expect(campus.gate.parcel('pc-1').waiting, isTrue);
    expect(find.textContaining('That is not the code'), findsOneWidget);
    await type(otp);
    expect(campus.gate.parcel('pc-1').waiting, isFalse);
  });

  testWidgets('light held on a checkpoint tags it', (tester) async {
    usePhone(tester);
    final t = testCampus(role: Role.security);
    await tester.pumpWidget(stage(campus: t.campus, session: t.session, child: const RoundsPage()));
    await settle(tester, const Duration(seconds: 1));
    expect(t.campus.safety.patrolDone, 2);
    final g = await tester.startGesture(const Offset(300, 305));
    await settle(tester, const Duration(milliseconds: 1200));
    await g.up();
    await settle(tester);
    expect(t.campus.safety.patrol.firstWhere((c) => c.id == 'library').taggedAt, isNotNull);
    await tester.tap(find.text('Tag Banyan Block'));
    await settle(tester);
    expect(t.campus.safety.patrolDone, 4);
  });

  testWidgets('an SOS takes over the round until it is sorted', (tester) async {
    final campus = await open(
      tester,
      const RoundsPage(),
      before: (c) => c.safety.raise(personId: Cast.student, place: 'Peepal Library'),
    );
    expect(find.text('Ira needs help'), findsWidgets);
    await tester.tap(find.text('I am on my way'));
    await settle(tester);
    expect(campus.safety.alerts.first.responderId, Cast.guard);
    final g = await tester.startGesture(tester.getCenter(find.text('Ira is safe now')));
    await settle(tester, const Duration(milliseconds: 1400));
    await g.up();
    await settle(tester);
    expect(campus.safety.openAlerts, isEmpty);
    expect(find.text('Banyan Block next'), findsWidgets);
  });

  testWidgets('an SOS from a place that is not on the plan says what to do', (tester) async {
    await open(
      tester,
      const RoundsPage(),
      before: (c) => c.safety.raise(personId: Cast.student, place: 'Station Road, by the pharmacy'),
    );
    expect(find.text('Ira needs help'), findsWidgets);
    expect(find.text('Station Road, by the pharmacy'), findsWidgets);
    expect(find.text('This is not on the plan. Call Ira and ask for the way.'), findsOneWidget);
    expect(find.text('I am on my way'), findsOneWidget);
  });

  testWidgets('the alarm rings after a hold and is stood down', (tester) async {
    final campus = await open(tester, const BroadcastPage());
    await tester.tap(find.text('Storm'));
    await settle(tester, const Duration(milliseconds: 400));
    final g = await tester.startGesture(tester.getCenter(find.text('Hold to ring the alarm')));
    await settle(tester, const Duration(milliseconds: 1800));
    await g.up();
    await settle(tester);
    expect(campus.safety.emergency?.message, startsWith('Storm'));
    await tester.tap(find.text('Stand down'));
    await settle(tester, const Duration(seconds: 1));
    await tester.tap(find.text('Stand down').last);
    await settle(tester);
    expect(campus.safety.emergency, isNull);
  });

  testWidgets('people from the book walk by and the tabs carry badges', (tester) async {
    usePhone(tester);
    final t = testCampus(role: Role.security);
    await tester.pumpWidget(CampusApp(campus: t.campus, session: t.session, alive: false));
    await settle(tester);
    for (var i = 0; i < 5; i++) {
      t.campus.gate.log(personId: 's-${20 + i}', into: i.isEven);
      await settle(tester, const Duration(milliseconds: 900));
    }
    t.campus.safety.raise(personId: Cast.student, place: 'Bus Bay');
    await settle(tester, const Duration(seconds: 8));
    expect(find.text('SOS from Ira Sen'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
