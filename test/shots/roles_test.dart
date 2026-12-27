import 'package:campus/app/app.dart';
import 'package:campus/core/core.dart';
import 'package:campus/features/shared/me/roles/switch_page.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shots.dart';
import '../support/stage.dart';

/// Pictures of the start, the list of roles and the change between two of them.
void main() {
  setUpAll(loadFonts);

  Future<Session> open(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    EdgeInsets inset = const EdgeInsets.only(top: 47, bottom: 34),
    double text = 1,
    bool dark = false,
  }) async {
    usePhone(tester, size: size, inset: inset);
    tester.platformDispatcher
      ..textScaleFactorTestValue = text
      ..platformBrightnessTestValue = dark ? Brightness.dark : Brightness.light;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    final t = testCampus();
    await tester.pumpWidget(
      RepaintBoundary(
        key: shotKey,
        child: CampusApp(campus: t.campus, session: t.session, alive: false),
      ),
    );
    return t.session;
  }

  Future<void> film(WidgetTester tester, String name, List<int> moments) async {
    var now = 0;
    for (final ms in moments) {
      for (; now < ms; now += 20) {
        await tester.pump(const Duration(milliseconds: 20));
      }
      await shoot(tester, '${name}_${ms.toString().padLeft(4, '0')}', dpr: 1);
    }
  }

  for (final dark in [false, true]) {
    testWidgets('start${dark ? ' at night' : ''}', (tester) async {
      await open(tester, dark: dark);
      await film(tester, dark ? 'start_night' : 'start', [
        0,
        140,
        300,
        480,
        600,
        700,
        800,
        900,
        1000,
        1300,
      ]);
    });
  }

  testWidgets('curtain', (tester) async {
    final session = await open(tester);
    await settle(tester);
    await tester.tap(find.text('Warden'));
    await film(tester, 'curtain', [60, 160, 240, 320, 400, 560, 780, 900, 1000, 1300]);
    expect(session.role, Role.warden);
    tester.element(find.byType(BloomNavBar)).signOut();
    await film(tester, 'curtain_back', [100, 300, 440, 540, 640, 740, 900, 1100]);
  });

  testWidgets('small phone, large text', (tester) async {
    await open(
      tester,
      size: const Size(360, 640),
      inset: const EdgeInsets.only(top: 24),
      text: 1.3,
    );
    await settle(tester);
    await shoot(tester, 'roles_small');
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -1200));
    await settle(tester);
    await shoot(tester, 'roles_small_end');
  });

  for (final brightness in Brightness.values) {
    testWidgets('switch ${brightness.name}', (tester) async {
      usePhone(tester);
      final t = testCampus(role: Role.librarian);
      await tester.pumpWidget(
        stage(
          campus: t.campus,
          session: t.session,
          brightness: brightness,
          child: const SwitchPage(),
        ),
      );
      await settle(tester);
      await shoot(tester, 'switch_${brightness.name}');
    });
  }
}
