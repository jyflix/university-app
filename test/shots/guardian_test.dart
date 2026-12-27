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
import 'package:campus/features/guardian/records/studies_page.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shots.dart';
import '../support/stage.dart';

/// Marks the student in today's class in the slot [slot], and closes its
/// register.
void mark(Campus c, String slot, Mark m) {
  final s = c.timetable.sectionDay('CS-2A', c.clock.now).firstWhere((s) => s.slot.id == slot);
  c.attendance
    ..mark(s, Cast.student, m)
    ..submit(s);
}

/// Puts the student outside the gate since [ago], expected again in [back].
void sendOut(Campus c, {required Duration ago, required Duration back}) {
  final now = c.clock.now;
  for (final p in c.outpass.of(Cast.student).where((p) => p.active).toList()) {
    c.outpass.cancel(p.id);
  }
  final p = c.outpass.request(
    studentId: Cast.student,
    kind: PassKind.outing,
    reason: 'Dentist',
    destination: 'Old Town, Vanagiri',
    leaveAt: now.subtract(ago),
    backBy: now.add(back),
  );
  c.outpass
    ..consent(p.id)
    ..approve(p.id)
    ..punchOut(p.id);
}

/// Puts [page] on a phone and lets it come to rest.
Future<void> open(
  WidgetTester tester,
  Widget page, {
  DateTime? at,
  Size size = const Size(390, 844),
  Brightness look = Brightness.light,
  double scale = 1,
  bool calm = false,
  void Function(Campus)? set,
}) async {
  await loadFonts();
  usePhone(tester, size: size);
  final t = at == null ? testCampus(role: Role.guardian) : testCampus(role: Role.guardian, at: at);
  set?.call(t.campus);
  await tester.pumpWidget(
    stage(
      campus: t.campus,
      session: t.session,
      brightness: look,
      textScale: scale,
      calm: calm,
      child: page,
    ),
  );
  await run(tester, 5000);
}

Future<void> run(WidgetTester tester, int ms) => settle(tester, Duration(milliseconds: ms));

/// A day with one class attended, one come to late and one missed.
void aMixedDay(Campus c) {
  mark(c, 'a5', Mark.present);
  mark(c, 'a6', Mark.late);
  mark(c, 'a7', Mark.absent);
  c.hostel.setPresence(Cast.student, Presence.room);
}

/// Pictures of the guardian's pages.
void main() {
  DateTime at(int hour, int minute, {int day = 14}) => DateTime(2026, 7, day, hour, minute);

  // The sky over the roof at different hours, and the kite wherever it can be.
  for (final (name, time, look, size, scale, set)
      in <(String, DateTime, Brightness, Size, double, void Function(Campus)?)>[
        ('dawn', at(6, 10), Brightness.light, const Size(390, 844), 1, null),
        ('class', at(10, 20), Brightness.light, const Size(390, 844), 1, null),
        ('free', at(13, 10), Brightness.light, const Size(390, 844), 1, aMixedDay),
        ('small', at(14, 25), Brightness.light, const Size(360, 690), 1.3, null),
        (
          'library',
          at(16, 40),
          Brightness.light,
          const Size(390, 844),
          1,
          (c) => c.library.sit(c.library.seatOf(Cast.student) ?? 40, Cast.student),
        ),
        (
          'clinic',
          at(16, 40),
          Brightness.dark,
          const Size(390, 844),
          1,
          (c) => c.health.arrive(
            c.health.book(personId: Cast.student, reason: 'Headache', at: c.clock.now).id,
          ),
        ),
        (
          'out',
          at(17, 20),
          Brightness.light,
          const Size(390, 844),
          1,
          (c) => sendOut(c, ago: const Duration(hours: 1), back: const Duration(minutes: 100)),
        ),
        ('dusk', at(18, 10), Brightness.light, const Size(390, 844), 1, null),
        (
          'late',
          at(19, 0),
          Brightness.dark,
          const Size(390, 844),
          1,
          (c) => sendOut(c, ago: const Duration(hours: 3), back: const Duration(minutes: -50)),
        ),
        (
          'night',
          at(22, 10),
          Brightness.dark,
          const Size(390, 844),
          1,
          (c) => c.hostel.setPresence(Cast.student, Presence.room),
        ),
        ('sunday', at(11, 0, day: 19), Brightness.light, const Size(390, 844), 1, null),
      ]) {
    testWidgets('scene $name', (tester) async {
      await open(tester, const IraPage(), at: time, size: size, look: look, scale: scale, set: set);
      await shoot(tester, 'scene_$name', dpr: 2);
    });
  }

  // Every page from top to bottom.
  final pages = <String, (double, Widget)>{
    'ira': (1500, const IraPage()),
    'studies': (1000, const StudiesPage()),
    'money': (2300, const MoneyPage()),
    'wallet': (2100, const WalletPage()),
    'bill': (980, const BillPage('iv-2')),
    'receipt': (1200, const BillPage('iv-1')),
    'bills': (900, const BillList()),
    'sign': (980, const PassPage('op-2')),
    'back': (900, const PassPage('op-1')),
    'passes': (800, const PassList()),
    'attendance': (1500, const AttendancePage()),
    'missed': (900, const MissedPage('a7@2026-7-14')),
    'doctor': (900, const DoctorPage('vt-7')),
    'visits': (500, const DoctorList()),
    'results': (900, const ResultsPage()),
    'sealed': (900, const ResultsPage(termId: 't3')),
  };
  for (final MapEntry(key: name, value: (height, page)) in pages.entries) {
    for (final (look, b, width, scale) in [
      ('light', Brightness.light, 390.0, 1.0),
      ('dark', Brightness.dark, 390.0, 1.0),
      ('small', Brightness.light, 360.0, 1.3),
    ]) {
      testWidgets('page $name $look', (tester) async {
        await open(
          tester,
          page,
          at: at(13, 10),
          size: Size(width, scale > 1 ? height * 1.25 : height),
          look: b,
          scale: scale,
          set: aMixedDay,
        );
        await shoot(tester, '${name}_$look', dpr: 1.4);
      });
    }
  }

  // What the hand can do, once in motion and once with motion switched off.
  for (final calm in [false, true]) {
    final way = calm ? 'calm' : 'moving';

    testWidgets('kite $way', (tester) async {
      await open(
        tester,
        const IraPage(),
        at: at(15, 20),
        calm: calm,
        set: (c) => mark(c, 'a7', Mark.absent),
      );
      for (final o in const [
        Offset(314, 254),
        Offset(330, 262),
        Offset(322, 246),
        Offset(338, 280),
      ]) {
        await tester.tapAt(o);
        await run(tester, 500);
        if (find.textContaining('Missed, ').evaluate().isNotEmpty) break;
      }
      await shoot(tester, 'kite_${way}_bow');
      await run(tester, 6000);
      final g = await tester.startGesture(const Offset(290, 215));
      for (var i = 0; i < 12; i++) {
        await g.moveBy(const Offset(-6, 9));
        await run(tester, 16);
      }
      await shoot(tester, 'kite_${way}_pulled');
      await g.up();
      await run(tester, 900);
      await shoot(tester, 'kite_${way}_thought');
    });

    testWidgets('pot $way', (tester) async {
      await open(tester, const MoneyPage(), calm: calm);
      final g = await tester.startGesture(const Offset(195, 430));
      for (var i = 0; i < 10; i++) {
        await g.moveBy(const Offset(4, -14));
        await run(tester, 16);
      }
      await shoot(tester, 'pot_${way}_note');
      await g.up();
      await run(tester, 520);
      await shoot(tester, 'pot_${way}_dropped');
    });

    testWidgets('sign $way', (tester) async {
      await open(tester, const PassPage('op-2'), calm: calm);
      await sign(tester);
      await shoot(tester, 'sign_${way}_written');
      await tester.tap(find.text('Sign'));
      await run(tester, 1250);
      await shoot(tester, 'sign_${way}_sent');
      await run(tester, 2500);
      await shoot(tester, 'sign_${way}_done');
    });

    testWidgets('pay $way', (tester) async {
      await open(tester, const BillPage('iv-2'), calm: calm);
      await tester.drag(find.byIcon(Icons.currency_rupee_rounded), const Offset(330, 0));
      await run(tester, 600);
      await shoot(tester, 'pay_${way}_asking');
      await run(tester, 2300);
      await shoot(tester, 'pay_${way}_stamped');
      await run(tester, 2500);
      await shoot(tester, 'pay_${way}_receipt');
    });
  }

  testWidgets('pot at night and on a small phone', (tester) async {
    await open(tester, const MoneyPage(), at: at(21, 30), look: Brightness.dark);
    await shoot(tester, 'pot_night');
    await open(tester, const MoneyPage(), size: const Size(360, 690), scale: 1.3);
    await shoot(tester, 'pot_small');
  });

  testWidgets('a visit that is agreed', (tester) async {
    await open(
      tester,
      const IraPage(),
      set: (c) => c.gate.invite(
        name: c.people.byId(Cast.guardian).name,
        phone: '9845012345',
        purpose: 'Coming to see Ira',
        hostId: Cast.student,
        expectedAt: at(11, 0, day: 18),
        by: Cast.guardian,
      ),
    );
    await shoot(tester, 'visit');
  });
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
    final loop = t < .25
        ? .5 - .34 * math.cos(t * 4 * math.pi)
        : .52 - .2 * math.sin(t * 34) * (1.2 - t);
    await g.moveTo(
      at(.2 + t * .55 - (t < .25 ? .06 * math.sin(t * 4 * math.pi) : 0), loop),
      timeStamp: when,
    );
  }
  await g.up();
  await settle(tester, const Duration(milliseconds: 400));
}
