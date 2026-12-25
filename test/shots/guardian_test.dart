import 'dart:math' as math;

import 'package:campus/core/core.dart';
import 'package:campus/features/guardian/ira/ira_page.dart';
import 'package:campus/features/guardian/money/bill_page.dart';
import 'package:campus/features/guardian/money/money_page.dart';
import 'package:campus/features/guardian/passes/pass_page.dart';
import 'package:campus/features/guardian/passes/pen_ink.dart';
import 'package:campus/features/guardian/records/doctor_page.dart';
import 'package:campus/features/guardian/records/missed_page.dart';
import 'package:campus/features/guardian/records/results_page.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shots.dart';
import '../support/stage.dart';

/// Marks a class of today and closes its register.
void mark(Campus c, String slot, Mark m) {
  final s = c.timetable.sectionDay('CS-2A', c.clock.now).firstWhere((s) => s.slot.id == slot);
  c.attendance
    ..mark(s, Cast.student, m)
    ..submit(s);
}

/// Puts Ira outside the gate.
void sendOut(Campus c, {required Duration ago, required Duration back}) {
  final now = c.clock.now;
  for (final p in c.outpass.of(Cast.student).where((p) => p.active).toList()) {
    c.outpass.cancel(p.id);
  }
  final p = c.outpass.request(studentId: Cast.student, kind: PassKind.outing, reason: 'Dentist', destination: 'Old Town, Vanagiri', leaveAt: now.subtract(ago), backBy: now.add(back));
  c.outpass
    ..consent(p.id)
    ..approve(p.id)
    ..punchOut(p.id);
}

void main() {
  for (final (name, at, b, size, scale, set) in <(String, DateTime, Brightness, Size, double, void Function(Campus)?)>[
    ('class', DateTime(2026, 7, 14, 10, 20), Brightness.light, const Size(390, 844), 1.0, null),
    ('free', DateTime(2026, 7, 14, 13, 10), Brightness.light, const Size(390, 844), 1.0, (c) {
      mark(c, 'a5', Mark.present);
      mark(c, 'a6', Mark.late);
      mark(c, 'a7', Mark.absent);
      c.hostel.setPresence(Cast.student, Presence.room);
    }),
    ('out', DateTime(2026, 7, 14, 17, 20), Brightness.light, const Size(390, 844), 1.0, (c) => sendOut(c, ago: const Duration(hours: 1), back: const Duration(minutes: 100))),
    ('late', DateTime(2026, 7, 14, 19, 0), Brightness.dark, const Size(390, 844), 1.0, (c) => sendOut(c, ago: const Duration(hours: 3), back: const Duration(minutes: -50))),
    ('night', DateTime(2026, 7, 14, 22, 10), Brightness.dark, const Size(390, 844), 1.0, (c) => c.hostel.setPresence(Cast.student, Presence.room)),
    ('small', DateTime(2026, 7, 14, 14, 25), Brightness.light, const Size(360, 690), 1.3, null),
  ]) {
    testWidgets('scene $name', (tester) async {
      await loadFonts();
      usePhone(tester, size: size);
      final t = testCampus(role: Role.guardian, at: at);
      set?.call(t.campus);
      await tester.pumpWidget(stage(campus: t.campus, session: t.session, brightness: b, textScale: scale, child: const IraPage()));
      await settle(tester, const Duration(seconds: 6));
      await shoot(tester, 'scene_$name', dpr: 2);
    });
  }

  for (final (name, b, size, scale) in [('light', Brightness.light, const Size(390, 2300), 1.0), ('dark', Brightness.dark, const Size(390, 2300), 1.0), ('small', Brightness.light, const Size(360, 2300), 1.3)]) {
    testWidgets('ira $name', (tester) async {
      await loadFonts();
      usePhone(tester, size: size);
      final t = testCampus(role: Role.guardian, at: DateTime(2026, 7, 14, 13, 10));
      mark(t.campus, 'a5', Mark.present);
      mark(t.campus, 'a6', Mark.late);
      mark(t.campus, 'a7', Mark.absent);
      await tester.pumpWidget(stage(campus: t.campus, session: t.session, brightness: b, textScale: scale, child: const IraPage()));
      await settle(tester, const Duration(seconds: 6));
      await shoot(tester, 'ira_$name', dpr: 1.4);
    });
  }

  const looks = [('light', Brightness.light, 390.0, 1.0), ('dark', Brightness.dark, 390.0, 1.0), ('small', Brightness.light, 360.0, 1.3)];
  final pages = <String, (double, Widget Function())>{
    'money': (2300, () => const MoneyPage()),
    'wallet': (2100, () => const WalletPage()),
    'bill': (980, () => const BillPage('iv-2')),
    'receipt': (1200, () => const BillPage('iv-1')),
    'bills': (900, () => const BillList()),
    'sign': (980, () => const PassPage('op-2')),
    'back': (900, () => const PassPage('op-1')),
    'passes': (800, () => const PassList()),
    'attendance': (1500, () => const AttendancePage()),
    'doctor': (900, () => const DoctorPage('vt-7')),
    'visits': (500, () => const DoctorList()),
    'results': (900, () => const ResultsPage()),
    'sealed': (900, () => const ResultsPage(termId: 't3')),
  };
  for (final MapEntry(key: name, value: (height, page)) in pages.entries) {
    for (final (look, b, width, scale) in looks) {
      testWidgets('page $name $look', (tester) async {
        await loadFonts();
        usePhone(tester, size: Size(width, scale > 1 ? height * 1.25 : height));
        final t = testCampus(role: Role.guardian);
        await tester.pumpWidget(stage(campus: t.campus, session: t.session, brightness: b, textScale: scale, child: page()));
        await settle(tester, const Duration(seconds: 4));
        await shoot(tester, '${name}_$look', dpr: 1.4);
      });
    }
  }

  Future<Campus> open(WidgetTester tester, Widget page, {DateTime? at, Size size = const Size(390, 844), Brightness b = Brightness.light, double scale = 1, bool calm = false, void Function(Campus)? set}) async {
    await loadFonts();
    usePhone(tester, size: size);
    final t = at == null ? testCampus(role: Role.guardian) : testCampus(role: Role.guardian, at: at);
    set?.call(t.campus);
    await tester.pumpWidget(stage(campus: t.campus, session: t.session, brightness: b, textScale: scale, calm: calm, child: page));
    await settle(tester, const Duration(seconds: 4));
    return t.campus;
  }

  Future<void> run(WidgetTester tester, int ms) => settle(tester, Duration(milliseconds: ms));

  for (final (name, at, set) in <(String, DateTime, void Function(Campus)?)>[
    ('sunday', DateTime(2026, 7, 19, 11), null),
    ('early', DateTime(2026, 7, 14, 6, 10), null),
    ('library', DateTime(2026, 7, 14, 16, 40), (c) => c.library.sit(c.library.seatOf(Cast.student) ?? 40, Cast.student)),
    ('clinic', DateTime(2026, 7, 14, 16, 40), (c) => c.health.arrive(c.health.book(personId: Cast.student, reason: 'Headache', at: c.clock.now).id)),
    ('pulled', DateTime(2026, 7, 14, 10, 20), null),
  ]) {
    testWidgets('more $name', (tester) async {
      await open(tester, const IraPage(), at: at, set: set);
      if (name == 'pulled') {
        final g = await tester.startGesture(const Offset(120, 600));
        await g.moveBy(const Offset(0, 40));
        await g.moveBy(const Offset(0, 160));
        await run(tester, 1500);
      }
      await shoot(tester, 'more_$name', dpr: 1.4);
    });
  }

  testWidgets('act tug', (tester) async {
    await open(tester, const IraPage(), at: DateTime(2026, 7, 14, 15, 20), set: (c) => mark(c, 'a7', Mark.absent));
    final g = await tester.startGesture(const Offset(290, 215));
    for (var i = 0; i < 12; i++) {
      await g.moveBy(const Offset(-6, 9));
      await run(tester, 16);
    }
    await shoot(tester, 'act_tug1');
    await g.up();
    await run(tester, 900);
    await shoot(tester, 'act_tug2');
    await run(tester, 700);
    await shoot(tester, 'act_tug3');
  });

  testWidgets('calm', (tester) async {
    await open(tester, const IraPage(), calm: true);
    final g = await tester.startGesture(const Offset(278, 160));
    for (var i = 0; i < 12; i++) {
      await g.moveBy(const Offset(-6, 9));
      await run(tester, 16);
    }
    await shoot(tester, 'calm_kite1');
    await g.up();
    await run(tester, 16);
    await shoot(tester, 'calm_kite2');
    await run(tester, 1000);
    await shoot(tester, 'calm_kite3');
    await run(tester, 6000);
    await open(tester, const PassPage('op-2'), calm: true);
    await tester.tap(find.text('Sign for me'));
    await run(tester, 200);
    await shoot(tester, 'calm_sign1');
    await tester.tap(find.text('Sign'));
    await run(tester, 16);
    await shoot(tester, 'calm_sign2');
    await open(tester, const BillPage('iv-2'), calm: true);
    await tester.drag(find.byIcon(Icons.currency_rupee_rounded), const Offset(330, 0));
    await run(tester, 300);
    await shoot(tester, 'calm_pay');
    await open(tester, const MoneyPage(), calm: true);
    await tester.tapAt(const Offset(195, 430));
    await run(tester, 16);
    await shoot(tester, 'calm_pot');
  });

  testWidgets('visit', (tester) async {
    await open(tester, const IraPage(), set: (c) => c.gate.invite(name: c.people.byId(Cast.guardian).name, phone: '9845012345', purpose: 'Coming to see Ira', hostId: Cast.student, expectedAt: DateTime(2026, 7, 18, 11), by: Cast.guardian));
    await shoot(tester, 'visit');
  });

  testWidgets('act bow', (tester) async {
    await open(tester, const IraPage(), at: DateTime(2026, 7, 14, 15, 20), set: (c) => mark(c, 'a7', Mark.absent));
    for (final o in const [Offset(314, 254), Offset(330, 262), Offset(322, 246), Offset(338, 280)]) {
      await tester.tapAt(o);
      await run(tester, 500);
      if (find.textContaining('Missed, ').evaluate().isNotEmpty) break;
    }
    await shoot(tester, 'act_bow');
  });

  testWidgets('act money', (tester) async {
    await open(tester, const MoneyPage());
    final g = await tester.startGesture(const Offset(195, 430));
    for (var i = 0; i < 10; i++) {
      await g.moveBy(const Offset(4, -14));
      await run(tester, 16);
    }
    await shoot(tester, 'act_money1');
    await g.moveTo(const Offset(280, 280));
    await run(tester, 200);
    await g.up();
    await run(tester, 520);
    await shoot(tester, 'act_money2');
    await run(tester, 600);
    await tester.tapAt(const Offset(45, 360));
    await run(tester, 1400);
    await shoot(tester, 'act_money3');
  });

  testWidgets('act night money', (tester) async {
    await open(tester, const MoneyPage(), at: DateTime(2026, 7, 14, 21, 30), b: Brightness.dark);
    await shoot(tester, 'act_night');
  });
  testWidgets('act small money', (tester) async {
    await open(tester, const MoneyPage(), size: const Size(360, 690), scale: 1.3);
    await shoot(tester, 'act_smallmoney');
  });

  testWidgets('act sign', (tester) async {
    await open(tester, const PassPage('op-2'));
    await sign(tester);
    await shoot(tester, 'act_sign1');
    await tester.tap(find.text('Sign'));
    await run(tester, 1250);
    await shoot(tester, 'act_sign2');
    await run(tester, 2500);
    await shoot(tester, 'act_sign3');
  });

  testWidgets('act pay', (tester) async {
    await open(tester, const BillPage('iv-2'));
    await tester.drag(find.byIcon(Icons.currency_rupee_rounded), const Offset(330, 0));
    await run(tester, 1250);
    await shoot(tester, 'act_pay1');
    await run(tester, 1700);
    await shoot(tester, 'act_pay2');
    await run(tester, 2500);
    await shoot(tester, 'act_pay3');
  });

  for (final (name, m) in [('missed', Mark.absent), ('there', Mark.present), ('open', null)]) {
    testWidgets('act register $name', (tester) async {
      late String id;
      final c = testCampus(role: Role.guardian, at: DateTime(2026, 7, 14, 13, 10));
      if (m != null) mark(c.campus, 'a7', m);
      id = c.campus.timetable.sectionDay('CS-2A', c.campus.clock.now).firstWhere((s) => s.slot.id == 'a7').id;
      await loadFonts();
      usePhone(tester);
      await tester.pumpWidget(stage(campus: c.campus, session: c.session, brightness: m == null ? Brightness.dark : Brightness.light, child: MissedPage(id)));
      await run(tester, 2500);
      await shoot(tester, 'reg_$name');
    });
  }
}

/// Writes something like a name on the line.
Future<void> sign(WidgetTester tester) async {
  final box = tester.getRect(find.byType(SignLine));
  Offset at(double x, double y) => box.topLeft + Offset(box.width * x, box.height * y);
  final g = await tester.startGesture(at(.2, .3));
  var when = Duration.zero;
  for (var i = 1; i <= 90; i++) {
    final t = i / 90;
    when += const Duration(milliseconds: 12);
    final loop = t < .25 ? .5 - .34 * math.cos(t * 4 * math.pi) : .52 - .2 * math.sin(t * 34) * (1.2 - t);
    await g.moveTo(at(.2 + t * .55 - (t < .25 ? .06 * math.sin(t * 4 * math.pi) : 0), loop), timeStamp: when);
  }
  await g.up();
  await settle(tester, const Duration(milliseconds: 400));
}
