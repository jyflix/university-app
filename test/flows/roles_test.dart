import 'package:campus/app/app.dart';
import 'package:campus/app/curtain.dart';
import 'package:campus/app/welcome/bouquet.dart';
import 'package:campus/core/core.dart';
import 'package:campus/features/shared/me/roles/role_list.dart';
import 'package:campus/features/shared/me/roles/switch_page.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/journey.dart';
import '../support/shots.dart';
import '../support/stage.dart';

/// Opens the app with nobody signed in. [last] is the role that was signed in
/// before, or null on the very first start.
Future<Session> _open(
  WidgetTester tester, {
  Role? last,
  bool calm = false,
  Size size = const Size(390, 844),
  double text = 1,
}) async {
  usePhone(tester, size: size);
  tester.platformDispatcher
    ..accessibilityFeaturesTestValue = FakeAccessibilityFeatures(disableAnimations: calm)
    ..textScaleFactorTestValue = text;
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  final t = testCampus();
  if (last != null) {
    t.session
      ..enter(last)
      ..leave();
  }
  await tester.pumpWidget(
    RepaintBoundary(
      key: shotKey,
      child: CampusApp(campus: t.campus, session: t.session, alive: false),
    ),
  );
  await tester.pump();
  return t.session;
}

Future<void> _travelled(WidgetTester tester) async {
  final curtain = tester.state<CurtainState>(find.byType(Curtain));
  do {
    await settle(tester, const Duration(milliseconds: 200));
  } while (curtain.travelling);
  await settle(tester);
}

/// Brings the row of [role] into sight and presses it.
Future<void> _pick(WidgetTester tester, Role role) async {
  final row = find.descendant(of: find.byType(RoleList), matching: find.text(role.label));
  await Scrollable.ensureVisible(tester.element(row), alignment: .5);
  await tester.pump();
  await tester.tap(row);
  await tester.pump();
}

/// The start with its flowers, the list of roles, and the way from one role to
/// another.
void main() {
  setUpAll(loadFonts);

  test('every role has one place in the list', () {
    expect(RoleList.order.toSet(), Role.values.toSet());
    expect(RoleList.order.length, Role.values.length);
  });

  testWidgets(
    'the first picture is the launch screen, and the list needs no tap and hardly any time',
    (tester) async {
      final session = await _open(tester);
      final flower = find.byWidgetPredicate(
        (w) => w is Blossom && w.spec == Flowers.gulmohar && w.size == Bouquet.flower,
      );
      final first = tester.element(flower);
      // Android and iOS show it 192 wide in the middle of the screen.
      expect(
        tester.getRect(flower),
        rectMoreOrLessEquals(
          Rect.fromCenter(center: const Offset(195, 422), width: 192, height: 192),
          epsilon: .5,
        ),
      );
      await settle(tester, const Duration(milliseconds: 200));
      expect(
        tester.element(flower),
        same(first),
        reason: 'the list comes without a new start for the flowers',
      );
      await settle(tester, const Duration(milliseconds: 800));
      expect(find.text('Student').hitTestable(), findsOneWidget);
      await settle(tester, const Duration(milliseconds: 300));
      expect(find.byType(Bouquet), findsNothing);
      for (final role in RoleList.order) {
        expect(find.text(role.label), findsOneWidget);
        expect(find.text(role.line), findsOneWidget);
      }
      expect(find.byType(MeButton), findsNothing);
      expect(find.bySemanticsLabel('Back'), findsNothing);
      expect(session.signedIn, isFalse);
    },
  );

  testWidgets('a touch hurries the flowers, and picks nobody who is not to be seen yet', (
    tester,
  ) async {
    final session = await _open(tester);
    await settle(tester, const Duration(milliseconds: 200));
    await tester.tapAt(const Offset(195, 420));
    await settle(tester, const Duration(milliseconds: 300));
    expect(find.byType(Bouquet), findsNothing);
    expect(session.signedIn, isFalse);
    expect(find.text('Choose your role').hitTestable(), findsOneWidget);
  });

  testWidgets('one tap on a row is enough, from the first to the last', (tester) async {
    final session = await _open(tester);
    await settle(tester);
    for (final role in RoleList.order) {
      await _pick(tester, role);
      await _travelled(tester);
      expect(session.role, role);
      expect(find.byType(RoleList), findsNothing);
      tester.element(find.byType(BloomNavBar)).signOut();
      await _travelled(tester);
      expect(session.signedIn, isFalse);
      expect(
        find.text(role.label).hitTestable(),
        findsOneWidget,
        reason: 'the list opens where you left',
      );
    }
  });

  testWidgets('the first home says once where the other roles are', (tester) async {
    final session = await _open(tester);
    await settle(tester);
    await _pick(tester, Role.student);
    await settle(tester, const Duration(seconds: 6));
    final hint = find.text('Tap to switch role').hitTestable();
    expect(hint, findsOneWidget);
    await tester.tap(hint);
    await settle(tester);
    await tester.tap(find.text('Switch role'));
    await settle(tester);
    expect(find.byType(SwitchPage), findsOneWidget);
    await _pick(tester, Role.guardian);
    await settle(tester, const Duration(seconds: 12));
    expect(session.role, Role.guardian);
    expect(find.byType(SwitchPage), findsNothing);
    expect(hint, findsNothing);
  });

  testWidgets('in the list you find yourself ticked, and a tap on that goes back', (tester) async {
    final reader = tester.ensureSemantics();
    final j = await Journey.begin(tester, Role.accounts);
    tester.element(find.byType(BloomNavBar)).openLink(const AppLink(LinkKind.settings));
    await j.wait();
    await j.tap('Switch role');
    SemanticsNode row(Role role) =>
        tester.getSemantics(find.bySemanticsLabel(RegExp('^${role.label}, ')));
    expect(find.text('Accounts').hitTestable(), findsOneWidget, reason: 'the last row of the list');
    expect(row(Role.accounts), isSemantics(isSelected: true));
    expect(row(Role.admin), isSemantics(isSelected: false));
    await j.tap('Accounts');
    expect(j.session.role, Role.accounts);
    expect(find.byType(SwitchPage), findsNothing);
    j.sees('Switch role');
    reader.dispose();
  });

  testWidgets('signing out is in the settings', (tester) async {
    final j = await Journey.begin(tester, Role.warden);
    tester.element(find.byType(BloomNavBar)).openLink(const AppLink(LinkKind.settings));
    await j.wait();
    await j.tap('Sign out');
    await _travelled(tester);
    expect(j.session.signedIn, isFalse);
    j.sees('Choose your role');
  });

  for (final calm in [false, true]) {
    testWidgets(
      'whoever takes the phone finds nothing of the one before${calm ? ', also without motion' : ''}',
      (tester) async {
        final j = await Journey.begin(
          tester,
          Role.guardian,
          before: (c) => c.outpass.consent('op-2'),
        );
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
        expect(
          page.mounted,
          isFalse,
          reason: 'a page that slides out slowly would speak to the wrong person',
        );
        await j.wait(2000);
        j.sees('Ira asks to go out');
      },
    );
  }

  testWidgets(
    'what opens behind the curtain is there when it opens, and leaves like any other page',
    (tester) async {
      final j = await Journey.begin(tester, Role.student);
      tester
          .element(find.byType(BloomNavBar))
          .switchTo(Role.guardian, open: const AppLink(LinkKind.outpass, 'op-2'));
      while (find.text('Ira asks to go out').evaluate().isEmpty) {
        await tester.pump(const Duration(milliseconds: 20));
      }
      final page = ModalRoute.of(tester.element(find.text('Ira asks to go out')))!;
      expect(tester.state<CurtainState>(find.byType(Curtain)).travelling, isTrue);
      expect(page.animation!.value, 1);
      await j.wait(1500);
      await j.back();
      expect(find.text('Ira asks to go out'), findsNothing);
      expect(page.animation!.value, 0);
    },
  );

  testWidgets('without motion everything is there at once', (tester) async {
    final session = await _open(tester, calm: true);
    expect(find.byType(Bouquet), findsNothing);
    await tester.tap(find.text('Teacher'));
    await settle(tester, const Duration(milliseconds: 200));
    expect(session.role, Role.teacher);
    tester.element(find.byType(BloomNavBar)).signOut();
    await settle(tester, const Duration(milliseconds: 200));
    expect(find.text('Teacher').hitTestable(), findsOneWidget);
  });

  testWidgets('on a common phone every role takes two lines', (tester) async {
    await _open(tester, size: const Size(360, 800));
    await settle(tester);
    final one = tester.getSize(find.text(Role.student.line)).height;
    for (final role in Role.values) {
      expect(tester.getSize(find.text(role.line)).height, one, reason: role.line);
    }
  });

  testWidgets('it can be read out, and with large letters on a small phone', (tester) async {
    final reader = tester.ensureSemantics();
    await _open(tester, size: const Size(320, 568), text: 1.4);
    await settle(tester);
    expect(find.bySemanticsLabel('Student, Ira Sen. Classes, food and hostel'), findsOneWidget);
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    reader.dispose();
  });
}
