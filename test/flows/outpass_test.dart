import 'package:campus/core/core.dart';
import 'package:campus/features/student/outpass/outpass_form.dart';
import 'package:campus/features/student/outpass/outpass_page.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shots.dart';
import '../support/stage.dart';

/// A student asks for an outpass.
void main() {
  setUpAll(loadFonts);

  Future<Outpass> ask(WidgetTester tester, DateTime at, {String kind = 'Day outing'}) async {
    usePhone(tester);
    final t = testCampus(role: Role.student, at: at);
    final store = t.campus.outpass;
    for (final p in store.of(Cast.student).where((p) => p.active && p.status != PassStatus.out).toList()) {
      store.cancel(p.id);
    }
    await tester.pumpWidget(stage(campus: t.campus, session: t.session, child: const OutpassForm()));
    await settle(tester);
    for (final (tap, wait) in [(kind, 1200), ('Civil Lines', 400), ('Next', 900), ('Next', 900), ('Next', 900), ('Dentist', 400), ('Done', 900), ('Tear off and send', 2600)]) {
      await tester.ensureVisible(find.text(tap).last);
      await tester.tap(find.text(tap).last);
      await settle(tester, Duration(milliseconds: wait));
    }
    expect(find.byType(OutpassPage), findsOneWidget);
    return store.activeOf(Cast.student)!;
  }

  for (final (now, leaves, back) in [
    (DateTime(2026, 7, 14, 10, 20), DateTime(2026, 7, 14, 10, 30), DateTime(2026, 7, 14, 19)),
    (DateTime(2026, 7, 14, 18, 35), DateTime(2026, 7, 14, 18, 45), DateTime(2026, 7, 14, 20, 45)),
    (DateTime(2026, 7, 14, 23, 30), DateTime(2026, 7, 15, 9), DateTime(2026, 7, 15, 19)),
    (DateTime(2026, 7, 14, 1), DateTime(2026, 7, 14, 6), DateTime(2026, 7, 14, 19)),
  ]) {
    testWidgets('at ${Fmt.time(now)} the times on the slip make sense untouched', (tester) async {
      final p = await ask(tester, now);
      expect((p.leaveAt, p.backBy), (leaves, back));
    });
  }

  testWidgets('going home is two nights unless changed', (tester) async {
    final p = await ask(tester, DateTime(2026, 7, 14, 10, 20), kind: 'Going home');
    expect(p.backBy, DateTime(2026, 7, 16, 19));
  });
}
