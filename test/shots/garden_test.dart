import 'package:campus/app/app.dart';
import 'package:campus/core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shots.dart';
import '../support/stage.dart';

void main() {
  testWidgets('opening', (tester) async {
    await loadFonts();
    usePhone(tester);
    final t = testCampus();
    await tester.pumpWidget(RepaintBoundary(key: shotKey, child: CampusApp(campus: t.campus, session: t.session, alive: false)));
    var at = 0;
    for (final ms in [700, 1500, 2200, 2900, 4400]) {
      while (at < ms) {
        await tester.pump(const Duration(milliseconds: 50));
        at += 50;
      }
      await shoot(tester, 'opening_$ms', dpr: 1);
    }
    await tester.tap(find.text('Meet them'));
    for (final ms in [300, 600, 1500]) {
      for (var i = 0; i < 6; i++) {
        await tester.pump(Duration(milliseconds: ms ~/ 6));
      }
      await shoot(tester, 'opening_garden_$ms', dpr: 1);
    }
  });

  testWidgets('garden pages', (tester) async {
    await loadFonts();
    usePhone(tester);
    final t = testCampus();
    t.session.finishWelcome();
    await tester.pumpWidget(RepaintBoundary(key: shotKey, child: CampusApp(campus: t.campus, session: t.session, alive: false)));
    await settle(tester);
    for (final (i, role) in Role.values.indexed) {
      if (i > 0) {
        await tester.fling(find.byType(PageView), const Offset(-300, 0), 900);
        await settle(tester, const Duration(milliseconds: 1500));
      }
      await shoot(tester, 'garden_${i.toString().padLeft(2, '0')}_${role.name}', dpr: 1);
    }
  });

  testWidgets('garden turning', (tester) async {
    await loadFonts();
    usePhone(tester);
    final t = testCampus();
    t.session.finishWelcome();
    await tester.pumpWidget(RepaintBoundary(key: shotKey, child: CampusApp(campus: t.campus, session: t.session, alive: false)));
    await settle(tester);
    final g = await tester.startGesture(const Offset(330, 300));
    for (var i = 0; i < 5; i++) {
      for (var k = 0; k < 4; k++) {
        await g.moveBy(const Offset(-16, 0));
      }
      await tester.pump(const Duration(milliseconds: 16));
      await shoot(tester, 'turning_$i', dpr: 1);
    }
    await g.up();
  });

  testWidgets('curtain', (tester) async {
    await loadFonts();
    usePhone(tester);
    final t = testCampus();
    t.session.finishWelcome();
    await tester.pumpWidget(RepaintBoundary(key: shotKey, child: CampusApp(campus: t.campus, session: t.session, alive: false)));
    await settle(tester);
    await tester.tap(find.text('Enter as Ira'));
    var at = 0;
    for (final ms in [200, 400, 560, 800, 1250, 1450, 1650, 2600]) {
      while (at < ms) {
        await tester.pump(const Duration(milliseconds: 25));
        at += 25;
      }
      await shoot(tester, 'curtain_${ms.toString().padLeft(4, '0')}', dpr: 1);
    }
  });

  testWidgets('small phone, large text', (tester) async {
    await loadFonts();
    usePhone(tester, size: const Size(360, 640), inset: const EdgeInsets.only(top: 24));
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    final t = testCampus();
    await tester.pumpWidget(RepaintBoundary(key: shotKey, child: CampusApp(campus: t.campus, session: t.session, alive: false)));
    await settle(tester, const Duration(milliseconds: 4600));
    await shoot(tester, 'small_opening', dpr: 1);
    await tester.tap(find.text('Meet them'));
    await settle(tester);
    for (final (i, role) in Role.values.indexed) {
      if (i > 0) {
        await tester.fling(find.byType(PageView), const Offset(-300, 0), 900);
        await settle(tester, const Duration(milliseconds: 1500));
      }
      if (i % 3 == 0 || role == Role.admissions || role == Role.facilities) await shoot(tester, 'small_garden_${i.toString().padLeft(2, '0')}_${role.name}', dpr: 1);
    }
  });
}
