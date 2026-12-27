import 'package:campus/app/app.dart';
import 'package:campus/app/role_shell.dart';
import 'package:campus/core/core.dart';
import 'package:campus/features/student/outpass/outpass_form.dart';
import 'package:flutter/services.dart';

import '../support/shots.dart';
import '../support/stage.dart';
import '../support/tests.dart';

/// The way back: Android's button and gesture, the swipe from the edge on an
/// iPhone, and what must not get lost on it.
void main() {
  setUpAll(loadFonts);

  /// Whether the app has told Android that it handles the next press of the back
  /// button itself. Otherwise Android leaves the app, with its own animation.
  late bool ours;

  Future<({Campus campus, Session session, BuildContext shell})> open(
    WidgetTester tester, {
    Role role = Role.student,
  }) async {
    usePhone(tester, dpr: 1);
    ours = false;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (
      call,
    ) async {
      if (call.method == 'SystemNavigator.setFrameworkHandlesBack') ours = call.arguments as bool;
      return null;
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    final t = testCampus(role: role);
    await tester.pumpWidget(CampusApp(campus: t.campus, session: t.session, alive: false));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await settle(tester);
    return (campus: t.campus, session: t.session, shell: tester.element(find.byType(RoleShell)));
  }

  Future<void> back(WidgetTester tester) async {
    expect(ours, isTrue, reason: 'Android would leave the app');
    // ignore: invalid_use_of_protected_member
    await tester.binding.handlePopRoute();
    await settle(tester, const Duration(milliseconds: 800));
  }

  Finder tab(String name) =>
      find.descendant(of: find.byType(BloomNavBar), matching: find.text(name));

  testWidgets('back closes what lies on top, then goes to the first tab, then out of the app', (
    tester,
  ) async {
    final (:shell, campus: _, session: _) = await open(tester);
    expect(ours, isFalse);
    await tester.tap(tab('Study'));
    await settle(tester, const Duration(milliseconds: 800));
    shell.openLink(const AppLink(LinkKind.inbox));
    await settle(tester, const Duration(milliseconds: 800));
    shell.openLink(const AppLink(LinkKind.person, Cast.warden));
    await settle(tester, const Duration(milliseconds: 800));
    expect(find.byType(BottomSheet), findsOneWidget);
    await back(tester);
    expect(find.byType(BottomSheet), findsNothing);
    await back(tester);
    expect(Navigator.of(shell).canPop(), isFalse);
    expect(tester.widget<BloomNavBar>(find.byType(BloomNavBar)).index, 1);
    await back(tester);
    expect(tester.widget<BloomNavBar>(find.byType(BloomNavBar)).index, 0);
    expect(ours, isFalse);
  }, variant: onAndroid);

  Future<void> fill(WidgetTester tester, BuildContext shell) async {
    shell.push(const OutpassForm()).ignore();
    await settle(tester, const Duration(milliseconds: 1200));
    await tester.tap(find.text(PassKind.outing.label));
    await settle(tester, const Duration(milliseconds: 1200));
    await tester.ensureVisible(find.text('Old Town'));
    await tester.tap(find.text('Old Town'));
    await settle(tester, const Duration(milliseconds: 600));
  }

  testWidgets('a half-filled slip is not thrown away without a word', (tester) async {
    final (:shell, campus: _, session: _) = await open(tester);
    shell.push(const OutpassForm()).ignore();
    await settle(tester, const Duration(milliseconds: 1200));
    await back(tester);
    expect(find.byType(OutpassForm), findsNothing, reason: 'nothing was written on it');

    await fill(tester, shell);
    await back(tester);
    expect(find.text('Leave this slip?'), findsOneWidget);
    await tester.tap(find.text('Keep writing'));
    await settle(tester, const Duration(milliseconds: 800));
    expect(find.text('Old Town'), findsWidgets);
    await back(tester);
    await tester.tap(find.text('Throw it away'));
    await settle(tester, const Duration(milliseconds: 1200));
    expect(find.byType(OutpassForm), findsNothing);
  }, variant: onAndroid);

  testWidgets('a slip in the air arrives, whatever is pressed', (tester) async {
    final (:shell, :campus, session: _) = await open(tester);
    final before = campus.outpass.all.length;
    await fill(tester, shell);
    for (var i = 0; i < 8 && find.text('Tear off and send').evaluate().isEmpty; i++) {
      final reason = find.text('Shopping');
      if (reason.evaluate().isNotEmpty) {
        await tester.ensureVisible(reason.first);
        await tester.tap(reason.first);
        await settle(tester, const Duration(milliseconds: 500));
      }
      final next = find.text('Next').evaluate().isEmpty ? find.text('Done') : find.text('Next');
      await tester.tap(next);
      await settle(tester, const Duration(milliseconds: 900));
    }
    await tester.tap(find.text('Tear off and send'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await back(tester);
    expect(find.text('Leave this slip?'), findsNothing);
    await settle(tester);
    expect(campus.outpass.all.length, before + 1);
  }, variant: onAndroid);

  testWidgets('a paper plane in the air lands when somebody goes back', (tester) async {
    final (:shell, :campus, :session) = await open(tester);
    final work = campus.work, me = session.me.id;
    final a = work.byId('w-2');
    shell.openLink(AppLink(LinkKind.work, a.id));
    await settle(tester, const Duration(milliseconds: 1200));
    await tester.tap(find.text('Hand it in'));
    await settle(tester);
    await tester.tap(find.text('stack_machine_ira.pdf'));
    await settle(tester, const Duration(milliseconds: 400));
    await tester.tap(find.text('Fold it and send'));
    await settle(tester, const Duration(milliseconds: 900));
    expect(work.stateOf(a, me), WorkState.open);
    await back(tester);
    expect(work.stateOf(a, me), isNot(WorkState.open));
    expect(Navigator.of(shell).canPop(), isTrue);
    await back(tester);
    expect(Navigator.of(shell).canPop(), isFalse);
  }, variant: onAndroid);

  testWidgets('the alarm keeps the back button to itself', (tester) async {
    final (shell: _, :campus, :session) = await open(tester);
    expect(ours, isFalse);
    campus.safety.broadcast('Fire in the library. Go to Palash Grounds.', Cast.guard);
    await settle(tester);
    await back(tester);
    expect(campus.safety.emergency, isNotNull);
    campus.safety.markSafe(session.me.id);
    await settle(tester);
    await back(tester);
    expect(ours, isFalse, reason: 'it has stepped aside');
  }, variant: onAndroid);

  testWidgets('a swipe from the edge of an iPhone puts a sheet of paper back', (tester) async {
    final (:shell, campus: _, session: _) = await open(tester);
    final slip = tester.element(find.byType(OutpassSlip).first);
    slip.pushPaper<void>(const CampusPage(title: 'The slip'), paper: Paper.canary).ignore();
    await settle(tester, const Duration(milliseconds: 800));
    expect(find.text('The slip'), findsOneWidget);
    await tester.flingFrom(const Offset(4, 400), const Offset(260, 0), 900);
    await settle(tester, const Duration(milliseconds: 800));
    expect(find.text('The slip'), findsNothing);
    expect(Navigator.of(shell).canPop(), isFalse);

    await fill(tester, shell);
    await tester.flingFrom(const Offset(4, 400), const Offset(260, 0), 900);
    await settle(tester, const Duration(milliseconds: 800));
    expect(find.byType(OutpassForm), findsOneWidget, reason: 'a half-filled slip stays');
  }, variant: onIPhone);
}
