import 'package:campus/app/app.dart';
import 'package:campus/app/registry.dart';
import 'package:campus/app/role_shell.dart';
import 'package:campus/core/core.dart';
import 'package:campus/features/shared/shared_module.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shots.dart';
import '../support/stage.dart';

/// What cannot be seen does not run: no frames are asked for under a page
/// that covers the tabs, with motion turned down, or in the background.
void main() {
  setUpAll(loadFonts);

  Future<void> open(WidgetTester tester, Role role, {bool calm = false, bool alive = false}) async {
    usePhone(tester, dpr: 1);
    final t = testCampus(role: role);
    t.session.calm = calm;
    await tester.pumpWidget(CampusApp(campus: t.campus, session: t.session, alive: alive));
    await settle(tester);
  }

  Future<void> everyTab(
    WidgetTester tester,
    Role role, [
    Future<void> Function(String tab)? then,
  ]) async {
    for (final tab in [...moduleFor(role).tabs, campusTab]) {
      await tester.tap(
        find.descendant(of: find.byType(BloomNavBar), matching: find.text(tab.label)),
      );
      await settle(tester, const Duration(seconds: 4));
      await then?.call(tab.label);
    }
  }

  /// Whether the app comes to rest within four seconds, so that no frame is asked
  /// for. Faces blink now and then, so one quiet moment is enough.
  Future<bool> stops(WidgetTester tester) async {
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      if (tester.binding.transientCallbackCount == 0 && !tester.binding.hasScheduledFrame) {
        return true;
      }
    }
    return false;
  }

  /// How many widgets of the tabs and pages are built again when every store
  /// tells its listeners that something has changed.
  Future<int> builtByNews(WidgetTester tester, Campus campus) async {
    var built = 0;
    debugOnRebuildDirtyWidget = (e, _) {
      if (e.findAncestorWidgetOfExactType<SceneHome>() != null ||
          e.findAncestorWidgetOfExactType<CampusPage>() != null) {
        built++;
      }
    };
    for (final store in <ChangeNotifier>[campus.clock, ...campus.stores]) {
      // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
      store.notifyListeners();
    }
    await tester.pump(const Duration(milliseconds: 16));
    debugOnRebuildDirtyWidget = null;
    return built;
  }

  for (final role in Role.values) {
    testWidgets('${role.name}: tabs stand still under a page', (tester) async {
      await open(tester, role);
      await everyTab(tester, role);
      final shell = tester.element(find.byType(RoleShell));
      expect(
        await builtByNews(tester, shell.campus),
        greaterThan(0),
        reason: 'the tab on the screen hears them',
      );
      await settle(tester);
      await everyTab(tester, role, (tab) async {
        Navigator.of(shell)
            .push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('A page'))));
        await settle(tester);
        expect(
          (tester.binding.transientCallbackCount, tester.binding.hasScheduledFrame),
          (0, false),
          reason: 'under a page on top of $tab',
        );
        expect(
          await builtByNews(tester, shell.campus),
          0,
          reason: 'news for $tab while nobody sees it',
        );
        Navigator.of(shell).pop();
        await settle(tester, const Duration(milliseconds: 600));
      });
    });

    testWidgets('${role.name}: nothing moves when motion is turned down', (tester) async {
      await open(tester, role, calm: true);
      await everyTab(tester, role, (tab) async => expect(await stops(tester), isTrue, reason: tab));
    });
  }

  testWidgets('nothing happens in the background', (tester) async {
    await open(tester, Role.student, alive: true);
    void turn(List<AppLifecycleState> states) =>
        states.forEach(tester.binding.handleAppLifecycleStateChanged);
    turn([AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]);
    final campus = tester.element(find.byType(RoleShell)).campus;
    var heard = 0;
    void hear() => heard++;
    for (final store in [campus.clock, campus.canteen, campus.inbox, campus.gate, campus.outpass]) {
      store.addListener(hear);
    }
    await tester.pump(const Duration(minutes: 30));
    expect((heard, tester.binding.hasScheduledFrame), (0, false));
    turn([AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]);
    await settle(tester);
    expect(tester.binding.transientCallbackCount, greaterThan(0), reason: 'the tree sways again');
  });
}
