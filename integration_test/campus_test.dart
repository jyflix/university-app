import 'package:campus/app/app.dart';
import 'package:campus/app/registry.dart';
import 'package:campus/core/core.dart';
import 'package:campus/features/guardian/passes/pen_ink.dart';
import 'package:campus/features/shared/me/roles/role_list.dart';
import 'package:campus/features/shared/shared_module.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Uses the whole app on a real phone, a simulator or an emulator:
///
///     flutter test integration_test
///
/// The tests in `test/` go into the details, on the computer and with a clock
/// that stands still. This one finds out whether the app starts, draws and
/// reacts on the device: with its real screen, fonts, storage and gestures.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('one slip passes through four hands', (tester) async {
    final phone = await _Phone.open(
      tester,
      before: (campus) {
        // Only the slip of this test is on its way.
        for (final p in campus.outpass.of(Cast.student).toList()) {
          if (p.active && p.status != PassStatus.out) campus.outpass.cancel(p.id);
        }
      },
    );
    PassStatus? status() =>
        phone.campus.outpass.of(Cast.student).where((p) => p.active).firstOrNull?.status;

    await phone.tap(find.text('Student'));
    await phone.see(find.byType(BloomNavBar));
    await phone.tap(find.text('Outpass'), last: true);
    await phone.tap(find.text('Day outing'));
    await phone.tap(find.text('Civil Lines'));
    for (var i = 0; i < 3; i++) {
      await phone.tap(find.text('Next'));
    }
    await phone.tap(find.text('Dentist'));
    await phone.tap(find.text('Done'));
    await phone.tap(find.text('Tear off and send'));
    await phone.until(() => status() == PassStatus.requested, 'The slip is on its way');

    // The guardian signs with a finger, in the same app: one tap on the slip
    // changes the role.
    await phone.handOver();
    await phone.sign(find.byType(SignLine));
    await phone.tap(find.text('Sign'));
    await phone.until(() => status() == PassStatus.consented, 'The guardian has signed');

    await phone.handOver();
    await phone.tap(find.text('Stamp it'));
    await phone.until(() => status() == PassStatus.approved, 'The warden has stamped the slip');

    await phone.handOver();
    await phone.tap(find.text('Punch out and open'));
    await phone.until(() => status() == PassStatus.out, 'The gate has opened');
    // On a phone that asks for less motion she does not walk, and is out at once.
    await phone.until(
      () => find.textContaining(RegExp('^Ira is (off|out)')).evaluate().isNotEmpty,
      'The gate says who has left',
    );
    // The bar goes up, she walks through, and it comes down again.
    await phone.wait(3200);
    await phone.close();
  });

  testWidgets('every role opens every tab', (tester) async {
    final phone = await _Phone.open(tester);
    await phone.tap(find.text(RoleList.order.first.label));
    for (final role in RoleList.order) {
      if (role != RoleList.order.first) await phone.switchTo(role);
      await phone.until(() => phone.session.role == role, 'The ${role.label} is signed in');
      for (final tab in [...moduleFor(role).tabs, campusTab]) {
        await phone.tap(
          find.descendant(of: find.byType(BloomNavBar), matching: find.text(tab.label)),
        );
        await phone.wait(900);
        await phone.scroll(-420);
        await phone.scroll(420);
      }
    }
    await phone.close();
  });

  testWidgets('the dark look, and what was done is still there after a new start', (tester) async {
    final phone = await _Phone.open(tester);
    await phone.tap(find.text('Student'));
    await phone.see(find.byType(BloomNavBar));
    phone.session.look = ThemeMode.dark;
    phone.campus.outpass.consent('op-2');
    await phone.wait(1500);
    await phone.campus.saveNow();
    await phone.close();

    final again = await _Phone.open(tester, fresh: false);
    await again.see(find.byType(BloomNavBar));
    expect(again.session.role, Role.student);
    expect(again.session.look, ThemeMode.dark);
    expect(again.campus.outpass.byId('op-2').status, PassStatus.consented);
    await again.close();
  });
}

/// Works the app on the device. It waits for things the way people do, because
/// on a device every animation takes its real time. `Journey` in
/// `test/support/journey.dart` does the same for the tests on the computer.
class _Phone {
  _Phone._(this.tester, this.campus, this.session);
  final WidgetTester tester;
  final Campus campus;
  final Session session;

  /// Starts the app the way `main` does, at twenty past ten in the morning.
  /// [fresh] forgets what an earlier test has saved.
  static Future<_Phone> open(
    WidgetTester tester, {
    bool fresh = true,
    void Function(Campus campus)? before,
  }) async {
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    if (fresh) await (await SharedPreferences.getInstance()).clear();
    final campus = Campus(), session = Session(campus);
    await campus.open();
    await session.open();
    campus.clock.jumpTo(10 + 1 / 3);
    // Nobody else acts, or a message could drop in front of what is tapped.
    session.live = false;
    before?.call(campus);
    await tester.pumpWidget(CampusApp(campus: campus, session: session));
    final phone = _Phone._(tester, campus, session);
    await phone.wait(1600);
    return phone;
  }

  /// Puts the app away.
  Future<void> close() async {
    await tester.pumpWidget(const SizedBox());
    await wait(200);
    campus.dispose();
  }

  /// Lets the app run for [ms].
  Future<void> wait(int ms) async {
    for (var t = 0; t < ms; t += 50) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  /// Waits until [done], at most fifteen seconds.
  Future<void> until(bool Function() done, String what) async {
    for (var i = 0; i < 300 && !done(); i++) {
      await wait(50);
    }
    expect(done(), isTrue, reason: what);
  }

  /// Waits until [what] is on the screen.
  Future<void> see(Finder what) =>
      until(() => what.hitTestable().evaluate().isNotEmpty, '$what is on the screen');

  /// Taps [what] when it is there, and brings it into view first if it lies
  /// further down.
  Future<void> tap(Finder what, {bool last = false}) async {
    await until(() => what.evaluate().isNotEmpty, '$what is there');
    if (last || what.hitTestable().evaluate().isEmpty) {
      await Scrollable.ensureVisible(
        last ? what.evaluate().last : what.evaluate().first,
        alignment: .5,
      );
      await wait(400);
    }
    await see(what);
    await tester.tap(last ? what.hitTestable().last : what.hitTestable().first);
    await wait(700);
  }

  /// Drags the page in front by [by] pixels, up when it is negative.
  Future<void> scroll(double by) async {
    final page = find.byType(CustomScrollView).hitTestable();
    if (page.evaluate().isEmpty) return;
    final box = tester.getRect(page.first);
    // Near the lower edge, because a scene may want the finger for itself.
    await tester.timedDragFrom(
      Offset(box.center.dx, box.bottom - 60 - (by > 0 ? by : 0)),
      Offset(0, by),
      const Duration(milliseconds: 260),
    );
    await wait(500);
  }

  /// Writes a wave across [line].
  Future<void> sign(Finder line) async {
    await see(line);
    final box = tester.getRect(line),
        finger = await tester.startGesture(box.centerLeft + Offset(box.width * .15, 0));
    for (var i = 1; i <= 24; i++) {
      await finger.moveBy(Offset(box.width * .026, i.isEven ? 14 : -14));
      await wait(50);
    }
    await finger.up();
    await wait(600);
  }

  /// Taps the button that changes to the role of whoever has to act next.
  Future<void> handOver() async {
    await tap(find.byType(Handoff));
    await wait(2200);
  }

  /// Changes to [role] the way everybody does: a tap on the face, on the button
  /// under the card, and on the role in the list.
  Future<void> switchTo(Role role) async {
    await tap(find.byType(MeButton));
    await tap(find.text('Switch role'));
    await wait(600);
    await tap(find.descendant(of: find.byType(RoleList), matching: find.text(role.label)));
    await wait(2000);
  }
}
