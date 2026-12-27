import 'package:campus/app/app.dart';
import 'package:campus/app/registry.dart';
import 'package:campus/app/role_shell.dart';
import 'package:campus/core/core.dart';
import 'package:campus/features/shared/shared_module.dart';
import 'package:flutter/services.dart';

import '../support/shots.dart';
import '../support/stage.dart';
import '../support/tests.dart';

/// The phone draws its own icons over the app: the clock on top, and on many
/// Android phones three buttons at the bottom. The app says which of them have
/// to be dark and which light.
void main() {
  setUpAll(loadFonts);

  for (final look in Brightness.values) {
    testWidgets('the buttons of an Android phone can be seen in the ${look.name} look', (
      tester,
    ) async {
      usePhone(tester, dpr: 1);
      tester.platformDispatcher.platformBrightnessTestValue = look;
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      final t = testCampus(role: Role.teacher);
      await tester.pumpWidget(CampusApp(campus: t.campus, session: t.session, alive: false));
      await settle(tester);

      final icons = look == Brightness.light ? Brightness.dark : Brightness.light;
      void see(String where) {
        final style = SystemChrome.latestStyle!;
        expect(style.systemNavigationBarIconBrightness, icons, reason: where);
        // Or Android 15 would put a strip behind them.
        expect(style.systemNavigationBarContrastEnforced, isFalse, reason: where);
      }

      for (final tab in [...moduleFor(Role.teacher).tabs, campusTab]) {
        await tester.tap(
          find.descendant(of: find.byType(BloomNavBar), matching: find.text(tab.label)),
        );
        await settle(tester, const Duration(milliseconds: 800));
        see(tab.label);
      }
      final shell = tester.element(find.byType(RoleShell));
      for (final kind in [LinkKind.inbox, LinkKind.job, LinkKind.trip, LinkKind.person]) {
        shell.openLink(AppLink(kind, kind == LinkKind.person ? Cast.warden : null));
        await settle(tester, const Duration(milliseconds: 800));
        see(kind);
        Navigator.of(shell).pop();
        await settle(tester, const Duration(milliseconds: 600));
      }
    }, variant: onAndroid);
  }

  testWidgets('the clock on top follows the scene, not the page below it', (tester) async {
    usePhone(tester, dpr: 1);
    final t = testCampus(role: Role.teacher);
    await tester.pumpWidget(CampusApp(campus: t.campus, session: t.session, alive: false));
    await settle(tester);
    final style = SystemChrome.latestStyle!;
    // A dark blackboard over a light page. Android asks for the brightness of
    // the icons, an iPhone for that of the ground.
    expect(
      (style.statusBarIconBrightness, style.statusBarBrightness),
      (Brightness.light, Brightness.dark),
    );
    expect(
      style.systemNavigationBarIconBrightness,
      looks.contains('iphone') ? isNull : Brightness.dark,
    );
  });
}
