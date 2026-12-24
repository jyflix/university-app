import 'package:campus/app/app.dart';
import 'package:campus/core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shots.dart';
import '../support/stage.dart';

void main() {
  setUpAll(loadFonts);

  for (final (name, size, role) in [
    ('tablet', const Size(820, 1180), Role.student),
    ('tablet_wide', const Size(1180, 820), Role.guardian),
    ('tablet_garden', const Size(1180, 820), null),
  ]) {
    testWidgets(name, (tester) async {
      usePhone(tester, size: size, dpr: 1);
      final t = testCampus(role: role);
      t.session.finishWelcome();
      await tester.pumpWidget(RepaintBoundary(key: shotKey, child: CampusApp(campus: t.campus, session: t.session, alive: false)));
      await settle(tester);
      await shoot(tester, name);
    });
  }

  testWidgets('the flowers beside the app follow the garden', (tester) async {
    usePhone(tester, size: const Size(1180, 820), dpr: 1);
    final t = testCampus();
    t.session.finishWelcome();
    await tester.pumpWidget(RepaintBoundary(key: shotKey, child: CampusApp(campus: t.campus, session: t.session, alive: false)));
    await settle(tester);
    await tester.fling(find.byType(PageView), const Offset(-300, 0), 900);
    await settle(tester, const Duration(milliseconds: 500));
    await shoot(tester, 'tablet_turning');
    await settle(tester);
    await shoot(tester, 'tablet_teacher');
  });
}
