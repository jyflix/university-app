import 'package:campus/core/core.dart';
import 'package:campus/features/security/alerts/alert_view.dart';
import 'package:campus/features/security/alerts/broadcast_page.dart';
import 'package:campus/features/security/gate/book_page.dart';
import 'package:campus/features/security/gate/callers.dart';
import 'package:campus/features/security/gate/gate_page.dart';
import 'package:campus/features/security/gate/pass_page.dart';
import 'package:campus/features/security/gate/read_page.dart';
import 'package:campus/features/security/gate/scene/gate_scene.dart';
import 'package:campus/features/security/parcels/parcel_page.dart';
import 'package:campus/features/security/parcels/receive_form.dart';
import 'package:campus/features/security/parcels/shelf_page.dart';
import 'package:campus/features/security/rounds/report_form.dart';
import 'package:campus/features/security/rounds/rounds_page.dart';
import 'package:campus/features/security/visitors/ask_host_form.dart';
import 'package:campus/features/security/visitors/guest_page.dart';
import 'package:campus/features/security/visitors/visitors_page.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shots.dart';
import '../support/stage.dart';

/// Renders [page] on a phone and saves it. [small] is a short phone with large
/// text, the hardest case.
Future<void> snap(
  WidgetTester tester,
  String name,
  Widget page, {
  int hour = 10,
  int minute = 20,
  bool dark = false,
  bool small = false,
  bool tall = false,
  void Function(Campus c)? before,
  Future<void> Function(Campus c)? after,
}) async {
  usePhone(
    tester,
    size: small ? const Size(360, 640) : (tall ? const Size(390, 1700) : const Size(390, 844)),
  );
  final t = testCampus(role: Role.security, at: DateTime(2026, 7, 14, hour, minute));
  before?.call(t.campus);
  await tester.pumpWidget(
    stage(
      campus: t.campus,
      session: t.session,
      brightness: dark ? Brightness.dark : Brightness.light,
      textScale: small ? 1.3 : 1,
      child: page,
    ),
  );
  await settle(tester, const Duration(seconds: 1));
  await after?.call(t.campus);
  await shoot(tester, name, dpr: 2);
  await tester.pumpWidget(const SizedBox());
}

/// Pictures of the guard's pages.
void main() {
  setUpAll(loadFonts);
  testWidgets('gate tab', (tester) async {
    await snap(tester, 'gate_day', const GatePage());
    await snap(tester, 'gate_small', const GatePage(), small: true, hour: 23, dark: true);
    await snap(tester, 'gate_long', const GatePage(), tall: true);
    await snap(tester, 'gate_long_dark', const GatePage(), tall: true, hour: 21, dark: true);
  });
  testWidgets('passes', (tester) async {
    await snap(tester, 'pass_go', const PassPage('op-5'));
    await snap(tester, 'pass_early', const PassPage('op-2'));
    await snap(tester, 'pass_late', const PassPage('op-8', here: true), hour: 22, dark: true);
    await snap(tester, 'pass_small', const PassPage('op-5'), small: true);
    await snap(tester, 'pass_long', const PassPage('op-3'), tall: true);
  });
  testWidgets('codes', (tester) async {
    await snap(tester, 'code', const ReadPage());
    await snap(tester, 'code_small', const ReadPage(), small: true, dark: true);
    await snap(tester, 'scan', const ReadPage(scan: true));
    await snap(tester, 'book', const BookPage());
    await snap(tester, 'book_dark', const BookPage(), dark: true, small: true);
  });
  testWidgets('visitors tab', (tester) async {
    await snap(tester, 'visitors', const VisitorsPage());
    await snap(tester, 'visitors_small', const VisitorsPage(), small: true, dark: true, hour: 21);
    await snap(tester, 'visitors_long', const VisitorsPage(), tall: true);
    await snap(tester, 'guest', const GuestPage('vs-1'));
    await snap(tester, 'guest_in', const GuestPage('vs-4'), dark: true, hour: 19);
    await snap(tester, 'guest_small', const GuestPage('vs-1'), small: true);
    await snap(tester, 'ask', const AskHostForm());
  });
  testWidgets('parcels', (tester) async {
    await snap(tester, 'shelf', const ShelfPage());
    await snap(tester, 'parcel', const ParcelPage('pc-1'));
    await snap(tester, 'parcel_done', const ParcelPage('pc-5'), dark: true);
    await snap(
      tester,
      'parcel_small',
      const ParcelPage('pc-2'),
      small: true,
      after: (_) async {
        // A wrong code: the reason has to be in sight above the keys.
        for (final d in '0000'.split('')) {
          await tester.tap(find.bySemanticsLabel(d).last);
          await settle(tester, const Duration(milliseconds: 200));
        }
        await settle(tester, const Duration(seconds: 1));
      },
    );
    await snap(tester, 'receive', const ReceiveForm());
  });
  testWidgets('rounds', (tester) async {
    await snap(tester, 'round_night', const RoundsPage(), hour: 23, dark: true);
    await snap(tester, 'round_day', const RoundsPage());
    await snap(tester, 'round_small', const RoundsPage(), small: true, hour: 21, dark: true);
    await snap(tester, 'round_long', const RoundsPage(), tall: true, hour: 23, dark: true);
    await snap(
      tester,
      'rounds_done',
      const RoundsPage(),
      hour: 23,
      before: (c) {
        for (final p in c.safety.patrol) {
          c.safety.tag(p.id);
        }
      },
    );
    await snap(
      tester,
      'round_finger',
      const RoundsPage(),
      hour: 23,
      dark: true,
      after: (_) async {
        final g = await tester.startGesture(const Offset(300, 260));
        await tester.pump(const Duration(milliseconds: 50));
        await g.moveTo(const Offset(275, 285));
        await tester.pump(const Duration(milliseconds: 50));
      },
    );
  });
  testWidgets('alerts', (tester) async {
    void sos(Campus c) =>
        c.safety.raise(personId: 's-14', place: 'Peepal Library', what: 'Feels unwell');
    await snap(tester, 'sos', const RoundsPage(), before: sos);
    await snap(
      tester,
      'sos_small',
      const RoundsPage(),
      before: sos,
      small: true,
      dark: true,
      hour: 22,
    );
    await snap(
      tester,
      'sos_way',
      const RoundsPage(),
      hour: 22,
      before: (c) {
        sos(c);
        c.safety.respond(c.safety.alerts.first.id, Cast.guard);
      },
    );
    await snap(tester, 'sos_old', const AlertPage('so-1'));
    void away(Campus c) => c.safety.raise(
      personId: 's-14',
      place: 'Station Road, by the pharmacy',
      what: 'I feel unsafe',
    );
    await snap(tester, 'sos_off_plan', const RoundsPage(), before: away);
    await snap(
      tester,
      'sos_off_plan_way',
      const RoundsPage(),
      small: true,
      dark: true,
      hour: 22,
      before: (c) {
        away(c);
        c.safety.respond(c.safety.alerts.first.id, Cast.guard);
      },
    );
    await snap(tester, 'sos_gate', const GatePage(), before: sos);
    await snap(tester, 'warn', const BroadcastPage());
    await snap(tester, 'warn_small', const BroadcastPage(), small: true, dark: true);
    await snap(
      tester,
      'warn_live',
      const BroadcastPage(),
      before: (c) {
        c.safety.broadcast('Storm coming. Go indoors and stay away from the trees.', Cast.guard);
        for (final p in c.people.all.take(47)) {
          c.safety.markSafe(p.id);
        }
      },
    );
    await snap(tester, 'report', const ReportForm());
  });
  testWidgets('quiet', (tester) async {
    void nobody(Campus c) {
      for (final p in c.outpass.withStatus(PassStatus.approved)) {
        c.outpass
          ..punchOut(p.id)
          ..punchIn(p.id);
      }
      for (final p in c.outpass.withStatus(PassStatus.out)) {
        c.outpass.punchIn(p.id);
      }
      for (final v in c.gate.visitorsWith(VisitorStatus.expected)) {
        c.gate.turnAway(v.id);
      }
      for (final p in c.gate.waitingParcels) {
        c.gate.handOver(p.id, p.otp);
      }
      c.gate.book.clear();
    }

    await snap(tester, 'quiet_gate', const GatePage(), before: nobody, tall: true);
    await snap(tester, 'quiet_visitors', const VisitorsPage(), before: nobody, tall: true);
    await snap(tester, 'quiet_book', const BookPage(), before: nobody);
    await snap(
      tester,
      'quiet_dawn',
      const GatePage(),
      before: nobody,
      hour: 6,
      minute: 30,
      small: true,
    );
    await snap(
      tester,
      'busy',
      const VisitorsPage(),
      before: (c) {
        for (var i = 0; i < 5; i++) {
          c.gate.invite(
            name: 'Venkataraghavan Subramaniam $i',
            phone: '12450 55500',
            purpose: 'Meeting',
            hostId: Cast.warden,
            expectedAt: c.clock.now.add(Duration(minutes: 5 * i)),
          );
          c.gate.receive(personId: 's-${30 + i}', carrier: 'Town Post', note: 'Small box');
        }
      },
      tall: true,
    );
    void crowded(Campus c) {
      for (var i = 0; i < 5; i++) {
        c.gate.invite(
          name: 'Venkataraghavan Subramaniam $i',
          phone: '12450 55500',
          purpose: 'Meeting',
          hostId: Cast.warden,
          expectedAt: c.clock.now.subtract(Duration(minutes: 25 + i)),
        );
      }
    }

    await snap(tester, 'busy_gate', const GatePage(), before: crowded);
    for (final small in [false, true]) {
      await snap(
        tester,
        'queue${small ? '_small' : ''}',
        const GatePage(),
        small: small,
        dark: small,
        before: crowded,
        after: (_) async {
          await tester.tap(find.bySemanticsLabel('5 more people wait at the gate'));
          await settle(tester, const Duration(seconds: 1));
        },
      );
    }
  });
  testWidgets('traffic', (tester) async {
    for (final (name, hour) in [('traffic_night', 22), ('traffic_noon', 12)]) {
      await snap(
        tester,
        name,
        const GatePage(),
        hour: hour,
        after: (_) => settle(tester, const Duration(milliseconds: 7600)),
      );
    }
    await snap(
      tester,
      'traffic_later',
      const GatePage(),
      hour: 22,
      after: (_) => settle(tester, const Duration(milliseconds: 26900)),
    );
  });
  testWidgets('moves', (tester) async {
    usePhone(tester);
    Future<void> play(String name, Widget page, Finder tap, List<int> at) async {
      final t = testCampus(role: Role.security, at: DateTime(2026, 7, 14, 18, 20));
      await tester.pumpWidget(stage(campus: t.campus, session: t.session, child: page));
      await settle(tester, const Duration(seconds: 1));
      await tester.tap(tap);
      var now = 0;
      for (final ms in at) {
        while (now < ms) {
          await tester.pump(const Duration(milliseconds: 20));
          now += 20;
        }
        await shoot(tester, '${name}_$ms', dpr: 1.6);
      }
      await settle(tester, const Duration(seconds: 4));
      await tester.pumpWidget(const SizedBox());
    }

    await play('punch', const GatePage(), find.bySemanticsLabel(RegExp('^Punch Diya')), const [
      200,
      420,
      700,
      1400,
      2600,
      4400,
    ]);
    await play('let', const GuestPage('vs-1'), find.text('Let Dr. Menon in'), const [
      600,
      1500,
      2600,
    ]);
    await play('tag', const RoundsPage(), find.text('Tag Banyan Block'), const [500, 1100, 1900]);
    await play('box', const ParcelPage('pc-1'), find.bySemanticsLabel('4'), const [200]);
  });
  testWidgets('scene', (tester) async {
    usePhone(tester, size: const Size(390, 844));
    for (final (name, h, m, b) in [
      ('0700', 7, 0, Brightness.light),
      ('1200', 12, 0, Brightness.light),
      ('1820', 18, 20, Brightness.light),
      ('2300', 23, 0, Brightness.dark),
    ]) {
      final t = testCampus(role: Role.security, at: DateTime(2026, 7, 14, h, m));
      await tester.pumpWidget(
        stage(
          campus: t.campus,
          session: t.session,
          brightness: b,
          child: SceneHome(
            title: 'Gate',
            height: 455,
            ink: const Color(0xFFFFF4E2),
            headline: const SceneTitle(
              'Vihaan is leaving',
              above: 'Banyan Gate',
              below: 'Back by 2:20 pm',
              ink: Color(0xFFFFF4E2),
            ),
            scene: Builder(
              builder: (c) => GateScene(clear: 200, callers: callersNow(t.campus), alarm: h == 18),
            ),
            children: const [],
          ),
        ),
      );
      await settle(tester, const Duration(seconds: 1));
      await shoot(tester, 'scene_$name');
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('lift', (tester) async {
    usePhone(tester);
    final t = testCampus(role: Role.security, at: DateTime(2026, 7, 14, 21, 30));
    final all = callersNow(t.campus);
    Widget scene(Caller? passing) => stage(
      campus: t.campus,
      session: t.session,
      child: SceneHome(
        title: 'Gate',
        height: 455,
        ink: const Color(0xFFFFF4E2),
        headline: const SceneTitle(
          'Vihaan is leaving',
          above: 'Banyan Gate',
          below: 'Back by 2:20 pm',
          ink: Color(0xFFFFF4E2),
        ),
        scene: GateScene(
          clear: 200,
          callers: passing == null ? all : all.sublist(1),
          passing: passing,
          entry: t.campus.gate.book.first,
        ),
        children: const [],
      ),
    );
    await tester.pumpWidget(scene(null));
    await settle(tester, const Duration(milliseconds: 400));
    t.campus.gate.log(personId: 's-9', into: true);
    await tester.pumpWidget(scene(all.first));
    var at = 0;
    for (final ms in [240, 480, 900, 1700, 2600, 3400]) {
      while (at < ms) {
        await tester.pump(const Duration(milliseconds: 20));
        at += 20;
      }
      await shoot(tester, 'lift_$ms', dpr: 1.4);
    }
  });
}
