import 'package:campus/app/app.dart';
import 'package:campus/core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/journey.dart';
import '../support/shots.dart';
import '../support/stage.dart';

Future<Session> _open(WidgetTester tester, {bool welcomed = false, bool calm = false}) async {
  usePhone(tester);
  tester.platformDispatcher.accessibilityFeaturesTestValue = FakeAccessibilityFeatures(disableAnimations: calm);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  final t = testCampus();
  if (welcomed) t.session.finishWelcome();
  await tester.pumpWidget(RepaintBoundary(key: shotKey, child: CampusApp(campus: t.campus, session: t.session, alive: false)));
  await tester.pump();
  return t.session;
}

const _flower = Offset(195, 300);

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadFonts();
  });

  testWidgets('the opening can be hurried, and the next tap goes on', (tester) async {
    final session = await _open(tester);
    await settle(tester, const Duration(milliseconds: 500));
    await tester.tapAt(_flower);
    await settle(tester, const Duration(milliseconds: 600));
    expect(find.text('Meet them').hitTestable(), findsOneWidget);
    expect(session.welcomed, isFalse);
    await tester.tapAt(_flower);
    await settle(tester);
    expect(find.text('Enter as Ira').hitTestable(), findsOneWidget);
    expect(session.welcomed, isTrue);
  });

  testWidgets('the opening can be swiped away like any page of the garden', (tester) async {
    final session = await _open(tester);
    await settle(tester, const Duration(milliseconds: 4000));
    await tester.flingFrom(_flower, const Offset(-150, 0), 900);
    await settle(tester);
    expect(session.welcomed, isTrue);
    expect(find.text('Student'), findsOneWidget);
    await tester.fling(find.byType(PageView), const Offset(-250, 0), 900);
    await settle(tester);
    expect(find.text('Enter as Kavya'), findsOneWidget);
  });

  testWidgets('a flower in the row brings its role, and the big one enters', (tester) async {
    final session = await _open(tester, welcomed: true);
    await settle(tester);
    await tester.tap(find.bySemanticsLabel('Guardian'));
    await settle(tester);
    expect(find.text('Enter as Sunil'), findsOneWidget);
    await tester.tapAt(_flower);
    await settle(tester, const Duration(seconds: 4));
    expect(session.role, Role.guardian);
    expect(find.byType(PageView), findsNothing);
  });

  testWidgets('the first home says once where the other roles are', (tester) async {
    final session = await _open(tester, welcomed: true);
    await settle(tester);
    await tester.tapAt(_flower);
    await settle(tester, const Duration(seconds: 6));
    final hint = find.text('Tap to be someone else').hitTestable();
    expect(hint, findsOneWidget);
    await tester.tap(hint);
    await settle(tester);
    await tester.tap(find.text('Be someone else'));
    await settle(tester, const Duration(seconds: 3));
    expect(session.signedIn, isFalse);
    expect(find.text('Enter as Ira').hitTestable(), findsOneWidget, reason: 'the garden opens at the flower that was left');
    await tester.tapAt(_flower);
    await settle(tester, const Duration(seconds: 12));
    expect(session.signedIn, isTrue);
    expect(hint, findsNothing);
  });

  for (final calm in [false, true]) {
    testWidgets('whoever takes the phone finds nothing of the one before${calm ? ', also without motion' : ''}', (tester) async {
      final j = await Journey.begin(tester, Role.guardian, before: (c) => c.outpass.consent('op-2'));
      j.session.calm = calm;
      await j.wait();
      tester.element(find.byType(BloomNavBar)).openLink(const AppLink(LinkKind.outpass, 'op-2'));
      await j.wait();
      j.sees('Open as warden');
      final page = find.byType(OutpassSlip).evaluate().first;
      await j.tap('Open as warden', then: 0);
      while (j.session.role == Role.guardian) {
        // Somebody impatient presses the back button on the way.
        await tester.binding.handlePopRoute();
        await tester.pump(const Duration(milliseconds: 40));
      }
      await tester.pump();
      expect(page.mounted, isFalse, reason: 'a page that slides out slowly would speak to the wrong person');
      await j.wait(2000);
      j.sees('Ira asks to go out');
    });
  }

  testWidgets('without motion everything is there at once', (tester) async {
    final session = await _open(tester, calm: true);
    await tester.tap(find.text('Meet them'));
    await tester.pump();
    await tester.tap(find.bySemanticsLabel('Teacher'));
    await tester.pump();
    await tester.tap(find.text('Enter as Kavya'));
    await settle(tester, const Duration(milliseconds: 200));
    expect(session.role, Role.teacher);
  });
}
