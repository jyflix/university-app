import 'package:campus/app/app.dart';
import 'package:campus/app/registry.dart';
import 'package:campus/app/role_shell.dart';
import 'package:campus/core/core.dart';
import 'package:campus/features/shared/shared_module.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shots.dart';
import '../support/stage.dart';

/// Whatever can be touched on the tabs has a name to read out.
void main() {
  setUpAll(loadFonts);

  for (final role in Role.values) {
    testWidgets('as ${role.name}', (tester) async {
      final reader = tester.ensureSemantics();
      usePhone(tester);
      final t = testCampus(role: role);
      await tester.pumpWidget(CampusApp(campus: t.campus, session: t.session, alive: false));
      await settle(tester, const Duration(milliseconds: 1500));
      for (final tab in [...moduleFor(role).tabs, campusTab]) {
        await tester.tap(find.descendant(of: find.byType(BloomNavBar), matching: find.text(tab.label)));
        await settle(tester, const Duration(milliseconds: 1200));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline), reason: tab.label);
        final page = find.descendant(of: find.byType(RoleShell), matching: find.byType(CustomScrollView)).hitTestable();
        if (page.evaluate().isEmpty) continue;
        await tester.drag(page.first, const Offset(0, -500), warnIfMissed: false);
        await settle(tester, const Duration(milliseconds: 600));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline), reason: '${tab.label}, further down');
      }
      reader.dispose();
    });
  }
}
