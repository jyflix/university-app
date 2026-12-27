import 'package:campus/app/app.dart';
import 'package:campus/core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shots.dart';
import '../support/stage.dart';

/// Pictures of the whole app on a tablet, where flowers stand beside it.
void main() {
  setUpAll(loadFonts);

  for (final (name, size, role) in [
    ('tablet', const Size(820, 1180), Role.student),
    ('tablet_wide', const Size(1180, 820), Role.guardian),
    ('tablet_roles', const Size(1180, 820), null),
  ]) {
    testWidgets(name, (tester) async {
      usePhone(tester, size: size, dpr: 1);
      final t = testCampus(role: role);
      await tester.pumpWidget(
        RepaintBoundary(
          key: shotKey,
          child: CampusApp(campus: t.campus, session: t.session, alive: false),
        ),
      );
      await settle(tester);
      await shoot(tester, name);
    });
  }

  testWidgets('the flowers beside the app are those of whoever holds it', (tester) async {
    usePhone(tester, size: const Size(1180, 820), dpr: 1);
    final t = testCampus();
    await tester.pumpWidget(
      RepaintBoundary(
        key: shotKey,
        child: CampusApp(campus: t.campus, session: t.session, alive: false),
      ),
    );
    await settle(tester);
    await tester.tap(find.text('Teacher'));
    await settle(tester, const Duration(milliseconds: 200));
    await shoot(tester, 'tablet_turning');
    await settle(tester, const Duration(seconds: 3));
    await shoot(tester, 'tablet_teacher');
  });
}
