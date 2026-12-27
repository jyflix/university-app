import 'package:campus/app/app.dart';
import 'package:campus/app/registry.dart';
import 'package:campus/app/role_shell.dart';
import 'package:campus/core/core.dart';
import 'package:campus/features/shared/shared_module.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shots.dart';
import '../support/stage.dart';

/// Opens every tab of every role on phones of different sizes and with
/// different settings, and scrolls through it. Anything that overflows or
/// throws fails the test.
void main() {
  setUpAll(loadFonts);
  const phones = [
    (name: 'light', size: Size(390, 844), scale: 1.0, dark: false, calm: false, hour: 10),
    (
      name: 'small phone, large text',
      size: Size(360, 640),
      scale: 1.3,
      dark: true,
      calm: false,
      hour: 21,
    ),
    (name: 'large phone, calm', size: Size(430, 932), scale: .9, dark: false, calm: true, hour: 6),
  ];
  for (final role in Role.values) {
    for (final p in phones) {
      testWidgets('${role.name}, ${p.name}', (tester) async {
        usePhone(tester, size: p.size, dpr: 1);
        tester.platformDispatcher
          ..textScaleFactorTestValue = p.scale
          ..platformBrightnessTestValue = p.dark ? Brightness.dark : Brightness.light;
        addTearDown(tester.platformDispatcher.clearAllTestValues);
        final t = testCampus(role: role, at: DateTime(2026, 7, 14, p.hour, 20));
        t.session.calm = p.calm;
        await tester.pumpWidget(CampusApp(campus: t.campus, session: t.session, alive: false));
        await settle(tester, const Duration(milliseconds: 900));
        for (final tab in [...moduleFor(role).tabs, campusTab]) {
          await tester.tap(
            find.descendant(of: find.byType(BloomNavBar), matching: find.text(tab.label)),
          );
          await settle(tester, const Duration(milliseconds: 900));
          final page = find
              .descendant(of: find.byType(RoleShell), matching: find.byType(CustomScrollView))
              .hitTestable();
          if (page.evaluate().isEmpty) continue;
          for (var i = 0; i < 5; i++) {
            await scrollOn(tester, page.first, 420);
            await settle(tester, const Duration(milliseconds: 200));
          }
        }
      });
    }
  }
}
