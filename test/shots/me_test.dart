import 'package:campus/app/app.dart';
import 'package:campus/core/core.dart';
import 'package:campus/features/shared/me/me.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shots.dart';
import '../support/stage.dart';

const _small = Size(360, 690);

typedef _T = ({Campus campus, Session session});

/// Opens the page for [link] with another page under it, so that it has its
/// back button.
Future<_T> _open(
  WidgetTester tester,
  AppLink link, {
  Role role = Role.student,
  Brightness look = Brightness.light,
  Size size = const Size(390, 844),
  double scale = 1,
  bool calm = false,
  DateTime? at,
  void Function(Campus)? before,
  Duration wait = const Duration(seconds: 2),
}) async {
  await loadFonts();
  usePhone(tester, size: size);
  final t = testCampus(role: role, at: at);
  before?.call(t.campus);
  await tester.pumpWidget(
    stage(
      campus: t.campus,
      session: t.session,
      brightness: look,
      textScale: scale,
      calm: calm,
      child: Builder(builder: (context) => mePage(context, link)!),
    ),
  );
  await settle(tester, wait);
  return t;
}

/// The whole app, for what happens above every page.
Future<_T> _app(
  WidgetTester tester, {
  Role role = Role.student,
  ThemeMode look = ThemeMode.light,
  Size size = const Size(390, 844),
  double scale = 1,
  bool calm = false,
}) async {
  await loadFonts();
  usePhone(tester, size: size);
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final t = testCampus(role: role);
  t.session
    ..look = look
    ..calm = calm;
  await tester.pumpWidget(
    RepaintBoundary(
      key: shotKey,
      child: CampusApp(campus: t.campus, session: t.session, alive: false),
    ),
  );
  await settle(tester);
  return t;
}

/// Marks another [n] people safe.
void _others(Campus campus, int n) {
  final e = campus.safety.emergency!;
  for (final p in campus.people.all.where((p) => !e.safe.contains(p.id)).take(n).toList()) {
    campus.safety.markSafe(p.id);
  }
}

Future<void> _run(WidgetTester tester, int ms) async {
  for (var t = 0; t < ms; t += 20) {
    await tester.pump(const Duration(milliseconds: 20));
  }
}

/// Pictures of what everybody has: the card, the inbox and the other pages about
/// oneself.
void main() {
  group('card', () {
    const link = AppLink(LinkKind.card);
    for (final (role, look) in [
      (Role.student, Brightness.light),
      (Role.warden, Brightness.light),
      (Role.guardian, Brightness.light),
      (Role.teacher, Brightness.dark),
      (Role.health, Brightness.dark),
    ]) {
      testWidgets('front ${role.name}', (tester) async {
        await _open(tester, link, role: role, look: look, wait: const Duration(seconds: 8));
        await shoot(tester, 'card_${role.name}', dpr: 1.5);
      });
    }

    testWidgets('moves', (tester) async {
      await _open(tester, link, wait: Duration.zero);
      await _run(tester, 160);
      await shoot(tester, 'card_m0', dpr: 1);
      await _run(tester, 6000);
      final g = await tester.startGesture(const Offset(195, 420));
      for (var i = 0; i < 12; i++) {
        await g.moveBy(const Offset(9, -7));
        await tester.pump(const Duration(milliseconds: 30));
      }
      await shoot(tester, 'card_m1', dpr: 1);
      await g.up();
      await _run(tester, 240);
      await shoot(tester, 'card_m2', dpr: 1);
      await _run(tester, 5000);
      await tester.tapAt(const Offset(195, 420));
      await _run(tester, 160);
      await shoot(tester, 'card_m3', dpr: 1);
      await _run(tester, 4000);
      await shoot(tester, 'card_back', dpr: 1.5);
      final p = await tester.startGesture(const Offset(195, 420));
      for (var i = 0; i < 10; i++) {
        await p.moveBy(const Offset(1, 11));
        await tester.pump(const Duration(milliseconds: 20));
      }
      await shoot(tester, 'card_m4', dpr: 1);
      for (var i = 0; i < 6; i++) {
        await p.moveBy(const Offset(1, 9));
        await tester.pump(const Duration(milliseconds: 20));
      }
      await p.up();
      await _run(tester, 100);
      await shoot(tester, 'card_m5', dpr: 1);
      await _run(tester, 900);
      await shoot(tester, 'card_gate', dpr: 1.5);
    });

    testWidgets('small', (tester) async {
      await _open(tester, link, size: _small, scale: 1.3, role: Role.admin, calm: true);
      await shoot(tester, 'card_small', dpr: 1.5);
      await tester.tap(find.text('Show at the gate'));
      await settle(tester);
      await shoot(tester, 'card_small_gate', dpr: 1.5);
    });
  });

  group('inbox', () {
    const link = AppLink(LinkKind.inbox);
    void fill(Campus c) {
      final i = c.inbox;
      i.send(
        to: Cast.student,
        title: 'Token 47 is ready',
        body: 'Pick it up at the counter while it is hot.',
        glyph: InboxGlyph.food,
      );
      i.send(
        to: Cast.student,
        title: 'Outpass approved',
        body: 'Show GP-9735 at Banyan Gate.',
        glyph: InboxGlyph.pass,
      );
      i.send(
        to: Cast.student,
        title: 'Mess fee is due in 6 days',
        body: '₹9,800 for this quarter.',
        glyph: InboxGlyph.money,
      );
    }

    for (final (name, look, size, scale) in [
      ('light', Brightness.light, const Size(390, 844), 1.0),
      ('dark', Brightness.dark, const Size(390, 844), 1.0),
      ('small', Brightness.light, _small, 1.3),
    ]) {
      testWidgets(name, (tester) async {
        await _open(tester, link, look: look, size: size, scale: scale, before: fill);
        await shoot(tester, 'inbox_$name', dpr: 1.5);
      });
    }
    testWidgets('moves', (tester) async {
      final t = await _open(tester, link, before: fill);
      final g = await tester.startGesture(tester.getCenter(find.text('Outpass approved')));
      for (var i = 0; i < 14; i++) {
        await g.moveBy(const Offset(9, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await shoot(tester, 'inbox_m0', dpr: 1);
      await g.up();
      await _run(tester, 160);
      await shoot(tester, 'inbox_m1', dpr: 1);
      await _run(tester, 1500);
      await tester.tap(find.text('Read all'));
      await _run(tester, 360);
      await shoot(tester, 'inbox_m2', dpr: 1);
      await _run(tester, 400);
      await shoot(tester, 'inbox_m3', dpr: 1);
      await _run(tester, 2500);
      await shoot(tester, 'inbox_m4', dpr: 1);
      expect(t.campus.inbox.unread(Cast.student), 0);
    });
    testWidgets('empty', (tester) async {
      await _open(tester, link, role: Role.transport, before: (c) => c.inbox.fromJson({'all': []}));
      await shoot(tester, 'inbox_empty', dpr: 1);
    });
  });

  group('messages', () {
    testWidgets('list', (tester) async {
      final t = await _open(tester, const AppLink(LinkKind.thread), role: Role.warden);
      t.campus.chat.setTyping('ch-6', Cast.cook, on: true);
      await settle(tester);
      await shoot(tester, 'talks_warden', dpr: 1.5);
      await tester.tap(find.text('Write to someone'));
      await settle(tester);
      await shoot(tester, 'talks_pick', dpr: 1);
    });
    testWidgets('list small', (tester) async {
      await _open(
        tester,
        const AppLink(LinkKind.thread),
        look: Brightness.dark,
        size: _small,
        scale: 1.3,
      );
      await shoot(tester, 'talks_small', dpr: 1.5);
    });
    testWidgets('one', (tester) async {
      final t = await _open(tester, const AppLink(LinkKind.thread, 'ch-1'), role: Role.guardian);
      await shoot(tester, 'chat_0', dpr: 1.5);
      await tester.enterText(
        find.byType(TextField),
        'We tried the ten minutes last night. It went well, thank you.',
      );
      await settle(tester);
      await shoot(tester, 'chat_1', dpr: 1);
      await tester.tap(find.bySemanticsLabel('Send'));
      await tester.pump();
      for (final ms in [40, 80, 100, 140]) {
        await _run(tester, ms);
        await shoot(tester, 'chat_fly_$ms', dpr: 1);
      }
      t.campus.chat.setTyping('ch-1', Cast.teacher, on: true);
      await settle(tester);
      await shoot(tester, 'chat_2', dpr: 1.5);
      t.campus.chat.send('ch-1', Cast.teacher, 'Good. Show me in the next class.');
      await tester.pump();
      await _run(tester, 120);
      await shoot(tester, 'chat_3', dpr: 1);
      await settle(tester, const Duration(seconds: 7));
      await tester.tap(find.text('How is the attendance?'));
      await tester.pump();
      await _run(tester, 100);
      await shoot(tester, 'chat_4', dpr: 1);
      await settle(tester);
      await shoot(tester, 'chat_5', dpr: 1);
    });
    testWidgets('one small', (tester) async {
      await _open(
        tester,
        const AppLink(LinkKind.thread, 'ch-4'),
        role: Role.warden,
        look: Brightness.dark,
        size: _small,
        scale: 1.3,
      );
      await shoot(tester, 'chat_small', dpr: 1.5);
    });
  });

  group('settings', () {
    const link = AppLink(LinkKind.settings);
    for (final (name, role, look, at, size, scale) in [
      (
        'morning',
        Role.student,
        Brightness.light,
        DateTime(2026, 7, 14, 10, 20),
        const Size(390, 1640),
        1.0,
      ),
      (
        'evening',
        Role.transport,
        Brightness.light,
        DateTime(2026, 7, 14, 18, 20),
        const Size(390, 844),
        1.0,
      ),
      (
        'night',
        Role.librarian,
        Brightness.dark,
        DateTime(2026, 7, 14, 23, 10),
        const Size(390, 1640),
        1.0,
      ),
      ('small', Role.admin, Brightness.light, DateTime(2026, 7, 14, 14, 0), _small, 1.3),
    ]) {
      testWidgets(name, (tester) async {
        await _open(tester, link, role: role, look: look, at: at, size: size, scale: scale);
        await shoot(tester, 'set_$name', dpr: 1.5);
      });
    }
    testWidgets('moves', (tester) async {
      final t = await _open(tester, link);
      await tester.tap(find.text('Sunset'));
      await _run(tester, 500);
      await shoot(tester, 'set_m0', dpr: 1);
      await _run(tester, 2000);
      await shoot(tester, 'set_m1', dpr: 1);
      expect(t.campus.clock.hour, closeTo(18.3, .02));
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -620));
      await _run(tester, 1500);
      await shoot(tester, 'set_m2', dpr: 1);
    });
  });

  group('help', () {
    const link = AppLink(LinkKind.sos);
    testWidgets('sos', (tester) async {
      final t = await _open(tester, link);
      await shoot(tester, 'sos_0', dpr: 1.5);
      final at = tester.getCenter(find.text('Hold'));
      final slip = await tester.startGesture(at);
      await _run(tester, 900);
      await shoot(tester, 'sos_1', dpr: 1);
      await slip.up();
      await _run(tester, 700);
      await shoot(tester, 'sos_2', dpr: 1);
      await tester.startGesture(at);
      await _run(tester, 2500);
      await shoot(tester, 'sos_3', dpr: 1);
      await _run(tester, 960);
      await shoot(tester, 'sos_4', dpr: 1);
      await _run(tester, 1500);
      await shoot(tester, 'alert_0', dpr: 1.5);
      final a = t.campus.safety.alerts.first;
      t.campus.safety.respond(a.id, Cast.guard);
      await _run(tester, 14000);
      await shoot(tester, 'alert_1', dpr: 1.5);
      await tester.tap(find.text('I am safe now'));
      await _run(tester, 4000);
      await shoot(tester, 'alert_2', dpr: 1.5);
    });
    testWidgets('sos small', (tester) async {
      await _open(
        tester,
        link,
        role: Role.warden,
        look: Brightness.dark,
        size: _small,
        scale: 1.3,
        at: DateTime(2026, 7, 14, 22, 5),
      );
      await shoot(tester, 'sos_small', dpr: 1.5);
      await tester.drag(find.text('Get help'), const Offset(0, -400), warnIfMissed: false);
      await _run(tester, 600);
      await shoot(tester, 'sos_small2', dpr: 1.5);
    });
    for (final (name, role, look, hour, place, size, scale) in [
      ('warden', Role.warden, Brightness.dark, 23, 'Kaveri House', const Size(390, 844), 1.0),
      ('small', Role.warden, Brightness.light, 17, 'Clock Tower', _small, 1.3),
    ]) {
      testWidgets('alert $name', (tester) async {
        final t = await _open(
          tester,
          const AppLink(LinkKind.alert, 'so-1'),
          role: role,
          look: look,
          size: size,
          scale: scale,
          at: DateTime(2026, 7, 14, hour, 20),
          before: (c) {
            c.safety.alerts.clear();
            c.safety.alerts.add(
              SosAlert(
                id: 'so-1',
                personId: Cast.student,
                place: place,
                what: 'I feel unsafe',
                at: c.clock.now,
              ),
            );
          },
        );
        await shoot(tester, 'alert_${name}_0', dpr: 1.5);
        await tester.tap(find.text('I am on my way'));
        await _run(tester, 9000);
        await shoot(tester, 'alert_${name}_1', dpr: 1.5);
        expect(t.campus.safety.alert('so-1').responderId, Cast.warden);
      });
    }
    testWidgets('call', (tester) async {
      await _open(tester, link, role: Role.guardian);
      await tester.tap(find.text('Clinic'));
      await _run(tester, 1500);
      await shoot(tester, 'call_0', dpr: 1.5);
      await _run(tester, 3500);
      await shoot(tester, 'call_1', dpr: 1.5);
      await tester.tap(find.text('Hang up'));
      await _run(tester, 1000);
      expect(find.text('Get help'), findsOneWidget);
    });
  });

  group('takeover', () {
    testWidgets('all', (tester) async {
      final t = await _app(tester);
      final safety = t.campus.safety
        ..broadcast('Leave Banyan Block now. Smoke on the second floor.', Cast.guard);
      await tester.pump();
      await _run(tester, 240);
      await shoot(tester, 'em_0', dpr: 1);
      await _run(tester, 200);
      await shoot(tester, 'em_1', dpr: 1);
      await _run(tester, 1500);
      await shoot(tester, 'em_2', dpr: 1.5);
      _others(t.campus, 31);
      await tester.drag(find.text('I am safe'), const Offset(330, 0));
      await _run(tester, 700);
      await shoot(tester, 'em_3', dpr: 1);
      await _run(tester, 3000);
      await shoot(tester, 'em_4', dpr: 1.5);
      await tester.tap(find.text('Put it aside'));
      await _run(tester, 220);
      await shoot(tester, 'em_5', dpr: 1);
      await _run(tester, 900);
      await shoot(tester, 'em_6', dpr: 1.5);
      safety.standDown();
      await _run(tester, 900);
      await shoot(tester, 'em_7', dpr: 1);
      await _run(tester, 3000);
      await shoot(tester, 'em_8', dpr: 1);
    });
    testWidgets('small', (tester) async {
      final t = await _app(
        tester,
        role: Role.guardian,
        look: ThemeMode.dark,
        size: _small,
        scale: 1.4,
      );
      t.campus.safety.broadcast(
        'Stay indoors and away from the windows. A storm is crossing the campus and Lake Road is closed until further notice.',
        Cast.admin,
      );
      await _run(tester, 2500);
      await shoot(tester, 'em_small_0', dpr: 1.5);
      await tester.drag(find.text('I am safe'), const Offset(320, 0));
      _others(t.campus, 12);
      await _run(tester, 3000);
      await shoot(tester, 'em_small_1', dpr: 1.5);
      await tester.tap(find.text('Put it aside'));
      await _run(tester, 1200);
      await shoot(tester, 'em_small_2', dpr: 1.5);
      await _run(tester, 4000);
      await shoot(tester, 'em_small_3', dpr: 1.5);
      t.session.calm = true;
      await _run(tester, 400);
      await shoot(tester, 'em_small_4', dpr: 1.5);
      t.campus.safety.standDown();
      await _run(tester, 1500);
      await shoot(tester, 'em_small_5', dpr: 1.5);
    });
    testWidgets('sender', (tester) async {
      final t = await _app(tester, role: Role.admin);
      t.campus.safety.broadcast('Leave Banyan Block now.', Cast.admin);
      await _run(tester, 2500);
      _others(t.campus, 24);
      await _run(tester, 2500);
      await shoot(tester, 'em_sender', dpr: 1.5);
    });
  });
}
