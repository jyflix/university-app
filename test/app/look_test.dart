import 'package:campus/app/app.dart';
import 'package:campus/app/dissolve.dart';
import 'package:campus/app/role_shell.dart';
import 'package:campus/core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shots.dart';
import '../support/stage.dart';

/// Day turns to night, and a setting changes, without building the app over
/// and over.
void main() {
  setUpAll(loadFonts);

  Future<Session> open(WidgetTester tester, {bool calm = false}) async {
    usePhone(tester, dpr: 1);
    final t = testCampus(role: Role.student);
    t.session.calm = calm;
    await tester.pumpWidget(CampusApp(campus: t.campus, session: t.session, alive: false));
    await settle(tester);
    return t.session;
  }

  /// How often the home of the student is built while [frames] go by.
  Future<int> built(WidgetTester tester, int frames) async {
    var homes = 0;
    debugOnRebuildDirtyWidget = (e, _) {
      if (e.widget is SceneHome) homes++;
    };
    for (var i = 0; i < frames; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    debugOnRebuildDirtyWidget = null;
    return homes;
  }

  Finder before() => find.descendant(of: find.byType(Dissolve), matching: find.byType(RawImage));
  bool dark(WidgetTester tester) => tester.element(find.byType(RoleShell)).hues.dark;

  testWidgets('the old look melts away over the new one, which is built once', (tester) async {
    final session = await open(tester);
    expect(dark(tester), isFalse);
    session.look = ThemeMode.dark;
    expect(await built(tester, 10), 1);
    expect(dark(tester), isTrue);
    expect(before(), findsOneWidget);
    // Back to the light look before the change is over.
    session.look = ThemeMode.light;
    expect(await built(tester, 60), 1);
    expect(dark(tester), isFalse);
    expect(before(), findsNothing);
  });

  testWidgets('nothing melts when motion is turned down', (tester) async {
    final session = await open(tester, calm: true);
    session.look = ThemeMode.dark;
    await tester.pump();
    await tester.pump();
    expect(dark(tester), isTrue);
    expect(before(), findsNothing);
  });

  testWidgets('a phone that asks for less motion is heard, whichever phone it is', (tester) async {
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await open(tester);
    bool calm() => tester.element(find.byType(RoleShell)).calm;
    expect(calm(), isFalse);
    for (final asks in const [
      FakeAccessibilityFeatures(disableAnimations: true),
      FakeAccessibilityFeatures(reduceMotion: true),
    ]) {
      tester.platformDispatcher.accessibilityFeaturesTestValue = asks;
      await tester.pump();
      expect(calm(), isTrue);
      tester.platformDispatcher.clearAccessibilityFeaturesTestValue();
      await tester.pump();
    }
  });

  testWidgets('a setting that is not to be seen builds no page again', (tester) async {
    final session = await open(tester);
    session.haptics = !session.haptics;
    expect(await built(tester, 10), 0);
  });
}
