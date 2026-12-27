import 'package:campus/app/app.dart';
import 'package:campus/core/core.dart';
import 'package:campus/features/cafeteria/cafeteria_module.dart';
import 'package:campus/features/cafeteria/day/day_page.dart';
import 'package:campus/features/cafeteria/menu/menu_board.dart';
import 'package:campus/features/cafeteria/mess/mess_page.dart';
import 'package:campus/features/cafeteria/rail/order_page.dart';
import 'package:campus/features/cafeteria/rail/rail_page.dart';
import 'package:campus/features/cafeteria/rail/token_page.dart';
import 'package:campus/features/cafeteria/rail/walk_in_page.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shots.dart';
import '../support/stage.dart';

/// Pictures of the kitchen's pages, and of the tickets on their way.
void main() {
  setUpAll(loadFonts);

  const looks = [
    (name: 'morning', hour: 7, minute: 40, dark: false, size: Size(390, 844), scale: 1.0),
    (name: 'noon', hour: 12, minute: 10, dark: false, size: Size(390, 844), scale: 1.0),
    (name: 'dusk', hour: 18, minute: 20, dark: false, size: Size(390, 844), scale: 1.0),
    (name: 'night', hour: 21, minute: 5, dark: true, size: Size(390, 844), scale: 1.0),
    (name: 'small', hour: 12, minute: 10, dark: false, size: Size(360, 690), scale: 1.3),
    (name: 'small_night', hour: 23, minute: 0, dark: true, size: Size(360, 690), scale: 1.3),
    (name: 'short', hour: 12, minute: 10, dark: false, size: Size(360, 640), scale: 1.3),
  ];
  final pages = <String, Widget Function()>{
    'rail': RailPage.new,
    'menu': MenuBoard.new,
    'day': DayPage.new,
    'mess': MessPage.new,
    'order': () => const OrderPage('or-l45'),
    'walkin': WalkInPage.new,
  };

  Future<({Campus campus, Session session})> open(
    WidgetTester tester,
    Widget page, {
    DateTime? at,
    bool dark = false,
    bool calm = false,
    Size size = const Size(390, 844),
    double scale = 1,
  }) async {
    usePhone(tester, size: size);
    final t = testCampus(role: Role.cafeteria, at: at ?? DateTime(2026, 7, 14, 12, 10));
    // Nothing stays of the page before, not even how far it was scrolled.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      stage(
        campus: t.campus,
        session: t.session,
        brightness: dark ? Brightness.dark : Brightness.light,
        calm: calm,
        textScale: scale,
        child: page,
      ),
    );
    await settle(tester);
    return t;
  }

  for (final MapEntry(key: name, value: page) in pages.entries) {
    for (final l in looks) {
      testWidgets('look $name ${l.name}', (tester) async {
        await open(
          tester,
          page(),
          at: DateTime(2026, 7, 14, l.hour, l.minute),
          dark: l.dark,
          size: l.size,
          scale: l.scale,
        );
        await shoot(tester, '${name}_${l.name}', dpr: 1.5);
        final list = find.byType(CustomScrollView).first;
        for (var i = 1; i < 4; i++) {
          await tester.drag(list, Offset(0, -l.size.height * .62), warnIfMissed: false);
          await settle(tester, const Duration(milliseconds: 900));
          await shoot(tester, '${name}_${l.name}_$i', dpr: 1.5);
        }
      });
    }
  }

  Future<void> beat(WidgetTester tester, int ms) async {
    for (var t = 0; t < ms; t += 16) {
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  /// Where a ticket hangs, from what a screen reader is told.
  Offset spot(WidgetTester tester, int token) => tester.getCenter(
    find
        .byWidgetPredicate(
          (w) => w is Semantics && (w.properties.label ?? '').startsWith('Token $token.'),
        )
        .first,
  );

  Future<TestGesture> pull(WidgetTester tester, Offset from, Offset by, {int steps = 12}) async {
    final g = await tester.startGesture(from);
    for (var i = 0; i < steps; i++) {
      await g.moveBy(by / steps.toDouble());
      await tester.pump(const Duration(milliseconds: 16));
    }
    return g;
  }

  for (final (name, size, scale, dark) in const [
    ('phone', Size(390, 844), 1.0, false),
    ('tiny', Size(360, 690), 1.3, true),
  ]) {
    testWidgets('motion $name', (tester) async {
      await open(tester, const RailPage(), size: size, scale: scale, dark: dark);
      var n = 0;
      Future<void> frame(String what) =>
          shoot(tester, 'motion_${name}_${'${n++}'.padLeft(2, '0')}_$what', dpr: 1.5);
      var g = await pull(tester, spot(tester, 45), const Offset(8, 34));
      await frame('stretch');
      await g.moveBy(const Offset(10, 26));
      await beat(tester, 50);
      await frame('loose');
      for (var i = 0; i < 6; i++) {
        await g.moveBy(const Offset(14, 8));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await frame('carried');
      await g.up();
      await beat(tester, 110);
      await frame('drop');
      await beat(tester, 330);
      await frame('flare');
      await settle(tester);
      await frame('cooking');
      g = await pull(tester, spot(tester, 45), const Offset(0, 40));
      await frame('off_stove');
      await g.up();
      await beat(tester, 300);
      await frame('to_counter');
      await beat(tester, 200);
      await frame('bell');
      await settle(tester);
      g = await pull(tester, spot(tester, 42), const Offset(4, 34));
      await g.up();
      await beat(tester, 260);
      await frame('tear');
      await beat(tester, 330);
      await frame('spike');
      await settle(tester);
      g = await pull(tester, spot(tester, 46), const Offset(90, 0), steps: 6);
      await frame('flick');
      await g.up();
      await beat(tester, 160);
      await frame('flung');
      await settle(tester, const Duration(seconds: 4));
    });
  }

  testWidgets('motion arrival', (tester) async {
    final t = await open(tester, const RailPage());
    t.campus.canteen.walkIn('st-0', {'dosa': 1, 'chai': 2});
    await beat(tester, 260);
    await shoot(tester, 'arrival_0', dpr: 1.5);
    await beat(tester, 300);
    await shoot(tester, 'arrival_1', dpr: 1.5);
    for (var i = 0; i < 5; i++) {
      t.campus.canteen.walkIn('walk-in', {
        t.campus.canteen.menu[i * 2].id: 1 + i % 2,
        t.campus.canteen.menu[i + 5].id: 1,
      });
    }
    await settle(tester, const Duration(seconds: 3));
    await shoot(tester, 'arrival_many', dpr: 1.5);
    final g = await pull(tester, spot(tester, 46), const Offset(-250, 0));
    await g.up();
    await settle(tester, const Duration(seconds: 3));
    await shoot(tester, 'arrival_pushed', dpr: 1.5);
  });

  for (final dark in const [false, true]) {
    final look = dark ? 'dark' : 'light';

    testWidgets('state rail $look', (tester) async {
      final t = await open(tester, const RailPage(), dark: dark);
      await tester.tapAt(spot(tester, 45));
      await settle(tester);
      await shoot(tester, 'state_sheet_$look', dpr: 1.5);
      await tester.tap(find.text('Cancel token 45'));
      await settle(tester);
      await shoot(tester, 'state_cancel_$look', dpr: 1.5);
      await tester.tap(find.text('We cannot make it in time'));
      await settle(tester, const Duration(milliseconds: 500));
      await shoot(tester, 'state_cancelled_$look', dpr: 1.5);
      while (t.campus.canteen.rail.isNotEmpty) {
        t.campus.canteen.advance(t.campus.canteen.rail.first.id);
      }
      await settle(tester, const Duration(seconds: 4));
      await shoot(tester, 'state_empty_$look', dpr: 1.5);
    });

    testWidgets('state old $look', (tester) async {
      usePhone(tester);
      final t = testCampus(role: Role.cafeteria, at: DateTime(2026, 7, 14, 13, 5));
      final canteen = t.campus.canteen;
      for (final (i, o) in canteen.withStatus(OrderStatus.placed).toList().indexed) {
        final old = Order(
          id: 'or-old$i',
          token: 61 + i,
          personId: Cast.student,
          lines: {'poha': 2, 'chai': 1 + i, if (i == 1) 'roll': 1},
          total: 84,
          placedAt: o.placedAt.subtract(Duration(minutes: 14 - i * 5)),
          note: i == 0 ? 'No chilli' : '',
        );
        canteen.orders
          ..remove(o)
          ..insert(0, old);
      }
      await tester.pumpWidget(
        stage(
          campus: t.campus,
          session: t.session,
          brightness: dark ? Brightness.dark : Brightness.light,
          child: const RailPage(),
        ),
      );
      await settle(tester);
      await shoot(tester, 'state_old_$look', dpr: 1.5);
      await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -560));
      await settle(tester);
      await shoot(tester, 'state_old_rows_$look', dpr: 1.5);
    });

    testWidgets('state menu $look', (tester) async {
      final t = await open(tester, const MenuBoard(), dark: dark);
      final g = await tester.startGesture(
        tester.getCenter(find.text('Idli vada')) - const Offset(40, 0),
      );
      for (var i = 0; i < 14; i++) {
        await g.moveBy(const Offset(13, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await shoot(tester, 'state_strike_$look', dpr: 1.5);
      await g.up();
      await beat(tester, 380);
      await shoot(tester, 'state_dust_$look', dpr: 1.5);
      await settle(tester);
      final s = await tester.startGesture(tester.getCenter(find.text('40').last));
      for (var i = 0; i < 12; i++) {
        await s.moveBy(const Offset(0, 11));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await beat(tester, 200);
      await shoot(tester, 'state_stock_$look', dpr: 1.5);
      await s.up();
      await tester.tap(find.text('Aloo paratha'));
      await settle(tester);
      await shoot(tester, 'state_dish_$look', dpr: 1.5);
      await tester.tap(find.text('Make it today’s special'));
      await settle(tester);
      await shoot(tester, 'state_special_$look', dpr: 1.5);
      expect(t.campus.board.notices.first.pinned, isTrue);
    });

    testWidgets('state walkin $look', (tester) async {
      await open(tester, const WalkInPage(), dark: dark);
      for (final d in ['Masala dosa', 'Masala dosa', 'Indori poha', 'Aloo paratha']) {
        await tester.tap(find.text(d).first);
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.tap(find.text('No name on it'));
      await settle(tester);
      await shoot(tester, 'state_who_$look', dpr: 1.5);
      await tester.tapAt(const Offset(200, 60));
      await settle(tester);
      await shoot(tester, 'state_picked_$look', dpr: 1.5);
      await tester.tap(find.textContaining('and print'));
      await beat(tester, 1100);
      await shoot(tester, 'state_printing_$look', dpr: 1.5);
      await settle(tester, const Duration(seconds: 3));
      await shoot(tester, 'state_printed_$look', dpr: 1.5);
      final g = await tester.startGesture(
        tester.getCenter(find.text('We call this number')) - const Offset(70, 0),
      );
      for (final by in const [Offset(-3, 12), Offset(-4, 14), Offset(-3, 14)]) {
        await g.moveBy(by);
        await tester.pump(const Duration(milliseconds: 16));
      }
      await shoot(tester, 'state_tearing_$look', dpr: 1.5);
      for (var i = 0; i < 9; i++) {
        await g.moveBy(const Offset(6, 6));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await beat(tester, 200);
      await shoot(tester, 'state_torn_$look', dpr: 1.5);
      await g.up();
      await beat(tester, 420);
      await shoot(tester, 'state_flying_$look', dpr: 1.5);
      await settle(tester, const Duration(seconds: 2));
      await shoot(tester, 'state_given_$look', dpr: 1.5);
    });

    testWidgets('state token small $look', (tester) async {
      usePhone(tester, size: const Size(360, 640));
      final t = testCampus(role: Role.cafeteria, at: DateTime(2026, 7, 14, 18, 25));
      final o = t.campus.canteen.walkIn(Cast.student, {
        'thali': 1,
        'biryani': 2,
        'lassi': 2,
        'jamun': 1,
        'chai': 3,
      });
      await tester.pumpWidget(
        stage(
          campus: t.campus,
          session: t.session,
          brightness: dark ? Brightness.dark : Brightness.light,
          textScale: 1.3,
          calm: dark,
          child: TokenPage(o.id),
        ),
      );
      await settle(tester, const Duration(seconds: 3));
      await shoot(tester, 'state_token_small_$look', dpr: 1.5);
      await tester.tap(find.text('We call this number'));
      await settle(tester, const Duration(seconds: 2));
      await shoot(tester, 'state_token_small_given_$look', dpr: 1.5);
    });

    testWidgets('state order $look', (tester) async {
      final t = await open(tester, const OrderPage('or-l45'), dark: dark);
      t.campus.canteen.cancel('or-l45');
      await settle(tester, const Duration(seconds: 3));
      await shoot(tester, 'state_order_cancelled_$look', dpr: 1.5);
      await open(tester, const OrderPage('gone'), dark: dark);
      await shoot(tester, 'state_gone_$look', dpr: 1.5);
      final u = await open(tester, const OrderPage('or-l41'), dark: dark);
      await shoot(tester, 'state_order_ready_$look', dpr: 1.5);
      u.campus.canteen
        ..advance('or-l41')
        ..rate('or-l41', 3);
      await settle(tester, const Duration(seconds: 4));
      await shoot(tester, 'state_order_done_$look', dpr: 1.5);
      await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -500));
      await settle(tester);
      await shoot(tester, 'state_order_done_1_$look', dpr: 1.5);
      final done = u.campus.canteen.orders
          .where(
            (o) =>
                o.status == OrderStatus.collected &&
                o.rating == null &&
                o.lines.keys.any(const {'chai', 'coffee'}.contains),
          )
          .first;
      await open(tester, OrderPage(done.id), dark: dark);
      await shoot(tester, 'state_order_unrated_$look', dpr: 1.5);
    });

    testWidgets('state day $look', (tester) async {
      await open(tester, const DayPage(), dark: dark);
      await tester.tapAt(const Offset(80, 390));
      await beat(tester, 260);
      await tester.tapAt(const Offset(306, 380));
      await beat(tester, 100);
      await shoot(tester, 'state_day_$look', dpr: 1.5);
    });
  }

  testWidgets('state calm', (tester) async {
    final t = await open(tester, const RailPage(), calm: true);
    final g = await pull(tester, spot(tester, 45), const Offset(30, 90));
    await shoot(tester, 'calm_pull', dpr: 1.5);
    await g.up();
    await tester.pump(const Duration(milliseconds: 50));
    await shoot(tester, 'calm_after', dpr: 1.5);
    expect(t.campus.canteen.order('or-l44').status, OrderStatus.cooking);
    await open(tester, const DayPage(), calm: true);
    await shoot(tester, 'calm_day', dpr: 1.5);
  });

  testWidgets('in the shell', (tester) async {
    for (final dark in const [false, true]) {
      usePhone(tester);
      tester.platformDispatcher.platformBrightnessTestValue = dark
          ? Brightness.dark
          : Brightness.light;
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      final t = testCampus(role: Role.cafeteria, at: DateTime(2026, 7, 14, dark ? 20 : 12, 10));
      await tester.pumpWidget(
        RepaintBoundary(
          key: shotKey,
          child: CampusApp(key: UniqueKey(), campus: t.campus, session: t.session, alive: false),
        ),
      );
      await settle(tester);
      for (final tab in cafeteriaModule.tabs) {
        await tester.tap(
          find.descendant(of: find.byType(BloomNavBar), matching: find.text(tab.label)),
        );
        await settle(tester);
        await shoot(tester, 'shell_${tab.label}_${dark ? 'dark' : 'light'}', dpr: 1.5);
      }
    }
  });
}
