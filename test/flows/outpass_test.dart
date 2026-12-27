import 'package:campus/core/core.dart';
import 'package:campus/features/student/outpass/outpass_form.dart';
import 'package:campus/features/student/outpass/outpass_page.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shots.dart';
import '../support/stage.dart';

/// A student asks for an outpass, and follows it.
void main() {
  setUpAll(loadFonts);
  final tuesday = DateTime(2026, 7, 14, 10, 20);

  Future<Campus> show(
    WidgetTester tester,
    Widget Function(Campus) page, {
    DateTime? at,
    bool calm = false,
  }) async {
    usePhone(tester);
    final t = testCampus(role: Role.student, at: at ?? tuesday);
    final child = page(t.campus);
    await tester.pumpWidget(stage(campus: t.campus, session: t.session, calm: calm, child: child));
    return t.campus;
  }

  Future<void> tapAll(WidgetTester tester, List<(String, int)> steps) async {
    for (final (tap, wait) in steps) {
      await tester.ensureVisible(find.text(tap).last);
      await tester.tap(find.text(tap).last);
      await settle(tester, Duration(milliseconds: wait));
    }
  }

  Future<Outpass> ask(
    WidgetTester tester,
    DateTime at, {
    String kind = 'Day outing',
    String place = 'Civil Lines',
    String reason = 'Dentist',
    bool calm = false,
  }) async {
    final campus = await show(tester, at: at, calm: calm, (c) {
      for (final p
          in c.outpass
              .of(Cast.student)
              .where((p) => p.active && p.status != PassStatus.out)
              .toList()) {
        c.outpass.cancel(p.id);
      }
      return const OutpassForm();
    });
    await settle(tester);
    await tapAll(tester, [
      (kind, 1200),
      (place, 400),
      ('Next', 900),
      ('Next', 900),
      ('Next', 900),
      (reason, 400),
      ('Done', 900),
      ('Tear off and send', 2600),
    ]);
    expect(find.byType(OutpassPage), findsOneWidget);
    return campus.outpass.activeOf(Cast.student)!;
  }

  bool signed(WidgetTester tester) => tester.widget<Signature>(find.byType(Signature)).signed;
  // The slip has two [Stamped]. The first is for a pass that was taken back, so
  // the last one is the warden's.
  bool stamped(WidgetTester tester) => tester
      .widget<Stamped>(
        find.descendant(of: find.byType(OutpassSlip), matching: find.byType(Stamped)).last,
      )
      .down;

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

  testWidgets('going home is two nights unless changed, and home is known', (tester) async {
    final p = await ask(
      tester,
      tuesday,
      kind: 'Going home',
      place: 'Old Town, Vanagiri',
      reason: 'A family function',
    );
    expect(p.backBy, DateTime(2026, 7, 16, 19));
    expect(
      (p.kind, p.destination, p.reason),
      (PassKind.home, 'Old Town, Vanagiri', 'A family function'),
    );
  });

  testWidgets('without motion the slip is sent just the same', (tester) async {
    final p = await ask(tester, tuesday, calm: true);
    expect(p.status, PassStatus.requested);
  });

  testWidgets('the page knows which pass it shows, so its own news is not dropped over it', (
    tester,
  ) async {
    final p = await ask(tester, tuesday);
    expect(
      ModalRoute.of(tester.element(find.byType(OutpassPage)))!.settings.name,
      '${AppLink(LinkKind.outpass, p.id)}',
    );
  });

  testWidgets('marks made while the student looked elsewhere are made in front of them', (
    tester,
  ) async {
    late String id;
    await show(tester, (c) {
      id = c.outpass.activeOf(Cast.student)!.id;
      c.outpass
        ..consent(id)
        ..approve(id);
      return OutpassPage(id);
    });
    await tester.pump(const Duration(milliseconds: 100));
    // What the gate needs is there at once.
    expect(find.text('Show this at the gate'), findsOneWidget);
    expect((signed(tester), stamped(tester)), (false, false));
    await settle(tester, const Duration(milliseconds: 900));
    expect((signed(tester), stamped(tester)), (true, false));
    await settle(tester, const Duration(milliseconds: 1500));
    expect((signed(tester), stamped(tester)), (true, true));
  });

  testWidgets('with the page open every mark is made as it happens, down to the last punch', (
    tester,
  ) async {
    for (final calm in [false, true]) {
      late String id;
      final campus = await show(
        tester,
        calm: calm,
        (c) => OutpassPage(id = c.outpass.activeOf(Cast.student)!.id),
      );
      await settle(tester);
      for (final (make, title, below) in <(void Function(String), String, String)>[
        (campus.outpass.consent, 'Waiting for the stamp', 'Open as warden'),
        (campus.outpass.approve, 'Ready for Saturday', 'Show this at the gate'),
        (campus.outpass.punchOut, 'Out and about', '5 days left'),
        (campus.outpass.punchIn, 'Back on campus', 'Same trip again'),
      ]) {
        make(id);
        await tester.pump(const Duration(milliseconds: 60));
        expect(find.text(title), findsOneWidget);
        await settle(tester);
        expect(find.text(below), findsOneWidget);
      }
      expect((signed(tester), stamped(tester)), (true, true));
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('old marks and quiet motion show the pass as it is', (tester) async {
    await show(tester, (_) => const OutpassPage('op-1'));
    await tester.pump(const Duration(milliseconds: 100));
    expect((signed(tester), stamped(tester)), (true, true));
    await tester.pumpWidget(const SizedBox());

    await show(tester, calm: true, (c) {
      final id = c.outpass.activeOf(Cast.student)!.id;
      c.outpass
        ..consent(id)
        ..approve(id);
      return OutpassPage(id);
    });
    await tester.pump(const Duration(milliseconds: 100));
    expect((signed(tester), stamped(tester)), (true, true));
  });

  testWidgets('the same trip again keeps the place, the reason and the times', (tester) async {
    final campus = await show(tester, (c) {
      c.outpass.cancel(c.outpass.activeOf(Cast.student)!.id);
      return const OutpassPage('op-1');
    });
    await settle(tester);
    await tapAll(tester, [
      ('Same trip again', 1200),
      ('Next', 900),
      ('Next', 900),
      ('Done', 900),
      ('Tear off and send', 2600),
    ]);
    final p = campus.outpass.activeOf(Cast.student)!;
    expect((p.destination, p.reason), ('Civil Lines', 'Dentist'));
    expect((p.leaveAt, p.backBy), (DateTime(2026, 7, 14, 15), DateTime(2026, 7, 14, 19)));
  });

  testWidgets('a pass that is refused is copied with its times', (tester) async {
    final campus = await show(tester, (c) {
      final id = c.outpass.activeOf(Cast.student)!.id;
      c.outpass.decline(id, by: Role.guardian, reason: 'Your exam is on Monday.');
      return OutpassPage(id);
    });
    await settle(tester);
    await tapAll(tester, [('Write a new one', 1200), ('Done', 900), ('Tear off and send', 2600)]);
    final p = campus.outpass.activeOf(Cast.student)!;
    expect((p.leaveAt, p.backBy), (DateTime(2026, 7, 18, 14), DateTime(2026, 7, 19, 20)));
  });

  testWidgets('taking it back asks first', (tester) async {
    late String id;
    final campus = await show(
      tester,
      (c) => OutpassPage(id = c.outpass.activeOf(Cast.student)!.id),
    );
    await settle(tester);
    await tapAll(tester, [('Take it back', 800), ('Take it back', 1200)]);
    expect(campus.outpass.byId(id).status, PassStatus.cancelled);
    expect(find.text('Taken back'), findsOneWidget);
    expect(find.byType(Hands).hitTestable(), findsNothing);
  });

  testWidgets('a pass that is gone says so', (tester) async {
    await show(tester, (_) => const OutpassPage('op-nowhere'));
    await settle(tester);
    expect(find.text('This pass is not in the book any more.'), findsOneWidget);
  });
}
