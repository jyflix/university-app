import 'package:campus/core/core.dart';
import 'package:campus/features/student/outpass/outpass_form.dart';
import 'package:campus/features/student/outpass/outpass_page.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shots.dart';
import '../support/stage.dart';

/// A phone to take pictures of: the name for the file, light or dark, the size
/// of the screen and the scale of the text.
typedef Look = (String name, Brightness brightness, Size size, double scale);

/// Pictures of the outpass, a yellow slip: from the empty form to the punch of
/// the guard on the way back in.
void main() {
  setUpAll(loadFonts);
  final day = DateTime(2026, 7, 14, 10, 20);
  const looks = <Look>[
    ('day', Brightness.light, Size(390, 844), 1),
    ('dark', Brightness.dark, Size(390, 844), 1),
    ('small', Brightness.light, Size(360, 640), 1.3),
  ];

  /// A trip today, from half past ten until seven.
  Outpass ask(Campus c) {
    final old = c.outpass.activeOf(Cast.student);
    if (old != null) c.outpass.cancel(old.id);
    return c.outpass.request(
      studentId: Cast.student,
      kind: PassKind.outing,
      reason: 'Dentist',
      destination: 'Civil Lines',
      leaveAt: day.add(const Duration(minutes: 10)),
      backBy: day.add(const Duration(hours: 8, minutes: 40)),
    );
  }

  Future<Campus> open(
    WidgetTester tester,
    Look look,
    Widget Function(Campus) page, {
    bool calm = false,
  }) async {
    usePhone(tester, size: look.$3);
    final t = testCampus(role: Role.student, at: day);
    final child = page(t.campus);
    await tester.pumpWidget(
      stage(
        campus: t.campus,
        session: t.session,
        brightness: look.$2,
        textScale: look.$4,
        calm: calm,
        child: child,
      ),
    );
    return t.campus;
  }

  for (final look in looks) {
    testWidgets('states ${look.$1}', (tester) async {
      final states = <String, void Function(OutpassStore s, String id)>{
        '0_asked': (s, id) {},
        '1_signed': (s, id) => s.consent(id),
        '2_ready': (s, id) => s
          ..consent(id)
          ..approve(id),
        '3_out': (s, id) => s
          ..consent(id)
          ..approve(id)
          ..punchOut(id),
        '4_back': (s, id) => s
          ..consent(id)
          ..approve(id)
          ..punchOut(id)
          ..punchIn(id),
        '5_no_guardian': (s, id) =>
            s.decline(id, by: Role.guardian, reason: 'Your exam is on Monday. Go next week.'),
        '6_no_warden': (s, id) => s
          ..consent(id)
          ..decline(id, by: Role.warden, reason: 'The lake road is closed today.'),
        '7_taken_back': (s, id) => s.cancel(id),
      };
      for (final MapEntry(key: name, value: make) in states.entries) {
        await open(tester, look, (c) {
          final pass = ask(c);
          make(c.outpass, pass.id);
          return OutpassPage(pass.id);
        });
        await settle(tester, const Duration(seconds: 7));
        await shoot(tester, 'pass_${look.$1}_$name', dpr: 1.4);
        await tester.pumpWidget(const SizedBox());
      }
      // Late, and a pass for another day.
      await open(tester, look, (c) {
        final late = Outpass(
          id: 'op-late',
          studentId: Cast.student,
          kind: PassKind.outing,
          reason: 'Dentist',
          destination: 'Civil Lines',
          leaveAt: day.subtract(const Duration(hours: 5)),
          backBy: day.subtract(const Duration(minutes: 35)),
          requestedAt: day.subtract(const Duration(hours: 9)),
          consentAt: day.subtract(const Duration(hours: 8)),
          approvedAt: day.subtract(const Duration(hours: 7)),
          outAt: day.subtract(const Duration(hours: 5)),
          status: PassStatus.out,
        );
        c.outpass.all.insert(0, late);
        return const OutpassPage('op-late');
      });
      await settle(tester, const Duration(seconds: 3));
      await shoot(tester, 'pass_${look.$1}_8_late', dpr: 1.4);
      await tester.pumpWidget(const SizedBox());
      await open(tester, look, (c) {
        final id = c.outpass.activeOf(Cast.student)!.id;
        c.outpass
          ..consent(id)
          ..approve(id);
        return OutpassPage(id);
      });
      await settle(tester, const Duration(seconds: 5));
      await shoot(tester, 'pass_${look.$1}_9_saturday', dpr: 1.4);
    });

    testWidgets('form ${look.$1}', (tester) async {
      for (final (kind, place, reason) in const [
        ('Going home', 'Old Town, Vanagiri', 'A family function'),
        ('Urgent', 'Railway station', 'I need a doctor'),
      ]) {
        final n = '${look.$1}_${kind.split(' ').first.toLowerCase()}';
        await open(tester, look, (_) => const OutpassForm());
        await settle(tester);
        await shoot(tester, 'form_${n}_0', dpr: 1.4);
        var step = 1;
        for (final (tap, wait) in [
          (kind, 1400),
          (place, 600),
          ('Next', 1200),
          ('Next', 1200),
          ('Next', 1200),
          (reason, 600),
          ('Done', 1200),
        ]) {
          await tester.ensureVisible(find.text(tap).last);
          await tester.pump(const Duration(milliseconds: 50));
          await tester.tap(find.text(tap).last);
          await settle(tester, Duration(milliseconds: wait));
          if (tap != place) await shoot(tester, 'form_${n}_${step++}', dpr: 1.4);
        }
        await tester.pumpWidget(const SizedBox());
      }
    });
  }
}
