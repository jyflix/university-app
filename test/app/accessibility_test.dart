import 'package:campus/app/app.dart';
import 'package:campus/app/registry.dart';
import 'package:campus/app/role_shell.dart';
import 'package:campus/core/core.dart';
import 'package:campus/features/shared/shared_module.dart';
import 'package:flutter/services.dart';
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
        await tester.tap(
          find.descendant(of: find.byType(BloomNavBar), matching: find.text(tab.label)),
        );
        await settle(tester, const Duration(milliseconds: 1200));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline), reason: tab.label);
        final page = find
            .descendant(of: find.byType(RoleShell), matching: find.byType(CustomScrollView))
            .hitTestable();
        if (page.evaluate().isEmpty) continue;
        await scrollOn(tester, page.first, 500);
        await settle(tester, const Duration(milliseconds: 600));
        await expectLater(
          tester,
          meetsGuideline(labeledTapTargetGuideline),
          reason: '${tab.label}, further down',
        );
      }
      reader.dispose();
    });
  }

  testWidgets('keys pass by what cannot be seen: other tabs, and slips under the top one', (
    tester,
  ) async {
    usePhone(tester);
    final t = testCampus(role: Role.student);
    await tester.pumpWidget(CampusApp(campus: t.campus, session: t.session, alive: false));
    await settle(tester);
    for (final tab in ['Study', 'Today']) {
      await tester.tap(find.descendant(of: find.byType(BloomNavBar), matching: find.text(tab)));
      await settle(tester);
    }
    final passed = <String>{};
    for (var i = 0; i < 60; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      final at = FocusManager.instance.primaryFocus!.context!;
      expect(at.findAncestorWidgetOfExactType<Offstage>()?.offstage, isNot(true));
      if (at.findAncestorWidgetOfExactType<OutpassSlip>() != null ||
          at.findAncestorWidgetOfExactType<LoanSlip>() != null) {
        passed.add('a covered slip');
      }
      if (at.findAncestorWidgetOfExactType<BloomNavBar>() != null) passed.add('the tabs');
    }
    expect(passed, {'the tabs'});
  });
}
