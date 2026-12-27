import 'package:campus/core/core.dart';
import 'package:campus/features/student/outpass/outpass_form.dart';
import 'package:campus/features/student/outpass/outpass_page.dart';
import 'package:campus/features/student/today/today_page.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shots.dart';
import '../support/stage.dart';

/// Pictures of the student's first tab.
void main() {
  for (final (name, at, b, size, scale) in [
    ('morning', DateTime(2026, 7, 14, 10, 20), Brightness.light, const Size(390, 1560), 1.0),
    ('evening', DateTime(2026, 7, 14, 18, 5), Brightness.light, const Size(390, 1560), 1.0),
    ('night', DateTime(2026, 7, 14, 22, 10), Brightness.dark, const Size(390, 1560), 1.0),
    ('sunday', DateTime(2026, 7, 12, 8, 0), Brightness.dark, const Size(390, 1560), 1.0),
    ('small', DateTime(2026, 7, 14, 12, 25), Brightness.light, const Size(360, 1560), 1.3),
  ]) {
    testWidgets('today $name', (tester) async {
      await loadFonts();
      usePhone(tester, size: size);
      final t = testCampus(role: Role.student, at: at);
      await tester.pumpWidget(
        stage(
          campus: t.campus,
          session: t.session,
          brightness: b,
          textScale: scale,
          child: const TodayPage(),
        ),
      );
      await settle(tester);
      await shoot(tester, 'today_$name', dpr: name == 'morning' ? 2.4 : 1.4);
    });
  }

  testWidgets('desk spreads', (tester) async {
    await loadFonts();
    usePhone(tester, size: const Size(390, 1200));
    final t = testCampus(role: Role.student);
    await tester.pumpWidget(stage(campus: t.campus, session: t.session, child: const TodayPage()));
    await settle(tester);
    await tester.tap(find.textContaining('Spread out all'));
    var at = 0;
    for (final ms in [180, 340, 900]) {
      while (at < ms) {
        await tester.pump(const Duration(milliseconds: 20));
        at += 20;
      }
      await shoot(tester, 'spread_$ms', dpr: 1);
    }
  });

  testWidgets('form', (tester) async {
    await loadFonts();
    usePhone(tester, size: const Size(360, 690));
    final t = testCampus(role: Role.student);
    final store = t.campus.outpass;
    for (final p in store.of(Cast.student).where((p) => p.active).toList()) {
      if (p.status != PassStatus.out) store.cancel(p.id);
    }
    await tester.pumpWidget(
      stage(campus: t.campus, session: t.session, child: const OutpassForm()),
    );
    await settle(tester);
    await shoot(tester, 'form_0', dpr: 1);
    await tester.tap(find.text('Day outing'));
    await settle(tester, const Duration(milliseconds: 1200));
    await shoot(tester, 'form_1', dpr: 1);
    await tester.tap(find.text('Civil Lines'));
    await settle(tester, const Duration(milliseconds: 600));
    await tester.tap(find.text('Next'));
    await settle(tester, const Duration(milliseconds: 900));
    await tester.tap(find.text('15'));
    await settle(tester, const Duration(milliseconds: 600));
    await shoot(tester, 'form_2', dpr: 1);
    await tester.tap(find.text('Next'));
    await settle(tester, const Duration(milliseconds: 900));
    await tester.tap(find.text('Next'));
    await settle(tester, const Duration(milliseconds: 600));
    await tester.tap(find.text('Dentist'));
    await settle(tester, const Duration(milliseconds: 600));
    await tester.tap(find.text('Done'));
    await settle(tester, const Duration(milliseconds: 900));
    await shoot(tester, 'form_3', dpr: 1);
    await tester.tap(find.text('Tear off and send'));
    var at = 0;
    for (final ms in [250, 480, 800, 1050, 1250]) {
      while (at < ms) {
        await tester.pump(const Duration(milliseconds: 25));
        at += 25;
      }
      await shoot(tester, 'tear_${ms.toString().padLeft(4, '0')}', dpr: 1);
    }
    await settle(tester);
    await shoot(tester, 'pass_1_asked', dpr: 1);
    final id = store.activeOf(Cast.student)!.id;
    store.consent(id);
    await settle(tester);
    store.approve(id);
    await settle(tester, const Duration(seconds: 6));
    await shoot(tester, 'pass_2_approved', dpr: 1);
    store.punchOut(id);
    await settle(tester, const Duration(seconds: 6));
    await shoot(tester, 'pass_3_out', dpr: 1);
    expect(find.byType(OutpassPage), findsOneWidget);
  });
}
