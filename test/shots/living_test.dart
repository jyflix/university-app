import 'package:campus/core/core.dart';
import 'package:campus/features/student/living/canteen/menu_page.dart';
import 'package:campus/features/student/living/canteen/order_page.dart';
import 'package:campus/features/student/living/living.dart';
import 'package:campus/features/student/living/mess/mess_page.dart';
import 'package:campus/features/student/living/money/bills_page.dart';
import 'package:campus/features/student/living/money/wallet_page.dart';
import 'package:campus/features/student/living/room/room_look.dart';
import 'package:campus/features/student/living/room/room_scene.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shots.dart';
import '../support/stage.dart';

/// Pictures of the student's room, the canteen and the mess.
void main() {
  testWidgets('scene', (tester) async {
    await loadFonts();
    for (final (name, hour, dark, size, ailing, order, lamp) in [
      ('day', 10.3, false, const Size(390, 455), true, null, true),
      ('dusk', 18.4, false, const Size(390, 455), false, OrderStatus.cooking, true),
      ('night', 22.2, true, const Size(390, 455), false, OrderStatus.ready, true),
      ('off', 23.5, true, const Size(390, 455), false, null, false),
      ('small', 13.0, true, const Size(360, 372), true, null, true),
    ]) {
      usePhone(tester, size: size);
      final t = testCampus(role: Role.student);
      final mate = t.campus.people.inRoom('206').firstWhere((p) => p.id != Cast.student);
      final look = RoomLook(
        hour: hour,
        dark: dark,
        fanAiling: ailing,
        fill: .6,
        order: order,
        books: const [(0, .95, .95, true), (0, .66, .34, false)],
        bills: 2,
        parcels: 1,
        roommate: mate,
        roommateIn: true,
        tags: {
          RoomThing.gullak: '₹640',
          RoomThing.books: '1 due',
          RoomThing.bill: '6 days',
          RoomThing.fan: 'Grinding',
          RoomThing.parcel: 'For you',
          RoomThing.roommate: mate.first,
          if (order != null) RoomThing.tiffin: order == OrderStatus.ready ? 'Ready' : '4 min',
        },
      );
      await tester.pumpWidget(
        stage(
          campus: t.campus,
          session: t.session,
          brightness: dark ? Brightness.dark : Brightness.light,
          child: RoomScene(
            key: ValueKey(name),
            look: look,
            lamp: lamp,
            onLamp: (_) {},
            onOpen: (_) {},
          ),
        ),
      );
      await settle(tester);
      await shoot(tester, 'scene_$name', dpr: 2);
    }
  });

  testWidgets('order', (tester) async {
    await loadFonts();
    usePhone(tester);
    final t = testCampus(role: Role.student);
    await tester.pumpWidget(stage(campus: t.campus, session: t.session, child: const MenuPage()));
    await settle(tester);
    await shoot(tester, 'menu_0', dpr: 1.4);
    await tester.tap(find.textContaining('Masala dosa'));
    await _run(tester, 260);
    await shoot(tester, 'menu_1', dpr: 1.4);
    await _run(tester, 1500);
    await tester.tap(find.textContaining('Idli vada'));
    await _run(tester, 520);
    await shoot(tester, 'menu_2', dpr: 1.4);
    await _run(tester, 1500);
    await tester.tap(find.textContaining('Idli vada'));
    await _run(tester, 1500);
    await shoot(tester, 'menu_3', dpr: 1.4);
    await tester.tap(find.text('Pay and send it in'));
    for (final (i, ms) in [500, 300, 280, 300, 900, 1500].indexed) {
      await _run(tester, ms);
      await shoot(tester, 'pay_$i', dpr: 1);
    }
    final o = t.campus.canteen.liveOrderOf(Cast.student)!;
    t.campus.canteen.advance(o.id);
    await _run(tester, 900);
    await shoot(tester, 'order_cooking', dpr: 1.4);
    t.campus.canteen.advance(o.id);
    await _run(tester, 760);
    await shoot(tester, 'order_ring', dpr: 1.4);
    await settle(tester, const Duration(seconds: 6));
    await tester.tap(find.text('Tear off the stub and collect'));
    await _run(tester, 500);
    await shoot(tester, 'order_tear', dpr: 1.4);
    await _run(tester, 2000);
    await shoot(tester, 'order_rate', dpr: 1.4);
  });

  testWidgets('money', (tester) async {
    await loadFonts();
    usePhone(tester, size: const Size(390, 1560));
    final t = testCampus(role: Role.student);
    for (final b in Brightness.values) {
      await tester.pumpWidget(
        stage(
          campus: t.campus,
          session: t.session,
          brightness: b,
          child: WalletPage(key: ValueKey(b)),
        ),
      );
      await _run(tester, 760);
      if (b == Brightness.light) await shoot(tester, 'wallet_drop', dpr: 1);
      await _run(tester, 2500);
      await shoot(tester, 'wallet_${b.name}', dpr: 1.4);
      if (b == Brightness.light) {
        final g = await tester.startGesture(const Offset(195, 330));
        for (var i = 0; i < 24; i++) {
          await g.moveBy(Offset(i ~/ 6 % 2 == 0 ? 16 : -16, 0));
          await tester.pump(const Duration(milliseconds: 16));
          if (i == 13 || i == 19) await shoot(tester, 'wallet_shake$i', dpr: 1);
        }
        await g.up();
        await _run(tester, 3000);
      }
      await tester.pumpWidget(
        stage(
          campus: t.campus,
          session: t.session,
          brightness: b,
          child: BillsPage(key: ValueKey(b)),
        ),
      );
      await settle(tester);
      await shoot(tester, 'bills_${b.name}', dpr: 1);
      await tester.pumpWidget(
        stage(
          campus: t.campus,
          session: t.session,
          brightness: b,
          child: BillPage(b == Brightness.light ? 'iv-2' : 'iv-1', key: ValueKey('bill$b')),
        ),
      );
      await settle(tester);
      await shoot(tester, 'bill_${b.name}', dpr: 1);
    }
  });

  testWidgets('tab', (tester) async {
    await loadFonts();
    for (final (name, at, dark, tall, scale, what) in [
      ('day', DateTime(2026, 7, 14, 10, 20), false, false, 1.0, ''),
      ('long', DateTime(2026, 7, 14, 13, 5), false, true, 1.0, 'skip'),
      ('dusk', DateTime(2026, 7, 14, 18, 50), false, false, 1.0, 'cooking'),
      ('night', DateTime(2026, 7, 14, 23, 20), true, true, 1.0, 'ready'),
      ('small', DateTime(2026, 7, 14, 20, 10), true, false, 1.3, 'limit'),
    ]) {
      usePhone(
        tester,
        size: tall
            ? const Size(390, 1900)
            : scale > 1
            ? const Size(360, 690)
            : const Size(390, 844),
      );
      final t = testCampus(role: Role.student, at: at);
      final canteen = t.campus.canteen;
      if (what == 'skip') canteen.rsvp(Meal.lunch, Cast.student, yes: false);
      if (what == 'limit') t.campus.wallet.pay(Cast.student, 300, 'Annapurna Canteen');
      if (what == 'cooking' || what == 'ready') {
        final o = canteen.place(Cast.student, {'dosa': 1, 'chai': 1})!;
        canteen.advance(o.id);
        if (what == 'ready') canteen.advance(o.id);
      }
      await tester.pumpWidget(
        stage(
          campus: t.campus,
          session: t.session,
          brightness: dark ? Brightness.dark : Brightness.light,
          textScale: scale,
          child: LivingTab(key: ValueKey(name)),
        ),
      );
      await settle(tester, const Duration(seconds: 5));
      await shoot(tester, 'tab_$name', dpr: 1.4);
    }
  });

  testWidgets('tight', (tester) async {
    await loadFonts();
    usePhone(tester, size: const Size(360, 690));
    final t = testCampus(role: Role.student);
    Future<void> show(
      String name,
      Widget page, {
      bool calm = false,
      Brightness brightness = Brightness.dark,
    }) async {
      await tester.pumpWidget(
        stage(
          campus: t.campus,
          session: t.session,
          brightness: brightness,
          calm: calm,
          textScale: 1.3,
          child: KeyedSubtree(key: ValueKey(name), child: page),
        ),
      );
      await settle(tester, const Duration(seconds: 3));
      await shoot(tester, 'tight_$name', dpr: 1.3);
    }

    await show(
      'menu',
      const MenuPage(
        start: {'biryani': 2, 'dosa': 1, 'samosa': 2, 'chai': 1, 'jamun': 1, 'lassi': 1, 'roll': 1},
      ),
    );
    await tester.tap(find.bySemanticsLabel(RegExp('^Your tray')));
    await settle(tester, const Duration(seconds: 1));
    await shoot(tester, 'tight_tray', dpr: 1.3);
    Navigator.of(tester.element(find.text('On your tray'))).pop();
    await settle(tester, const Duration(seconds: 1));
    await show('mess', const MessPage(), brightness: Brightness.light);
    await show('wallet', const WalletPage(), calm: true);
    await tester.tap(find.textContaining('for money'));
    await settle(tester, const Duration(seconds: 1));
    await shoot(tester, 'tight_ask', dpr: 1.3);
    Navigator.of(tester.element(find.text('Ask Sunil for money').last)).pop();
    await settle(tester, const Duration(seconds: 1));
    await show('bills', const BillsPage());
    await show('bill', const BillPage('iv-2'), brightness: Brightness.light);
    final o = t.campus.canteen.place(Cast.student, {'dosa': 1, 'chai': 2}, note: 'No onion')!;
    await show('order', OrderPage(o.id), calm: true);
    t.campus.canteen.cancel(o.id);
    await show('cancelled', OrderPage(o.id));
  });

  testWidgets('nothing', (tester) async {
    await loadFonts();
    final t = testCampus(role: Role.student, at: DateTime(2026, 7, 14, 6, 40));
    final campus = t.campus;
    campus.wallet
      ..setDailyLimit(Cast.student, 0)
      ..pay(Cast.student, campus.wallet.balance(Cast.student), 'Annapurna Canteen');
    for (final i in campus.finance.dueFor(Cast.student).toList()) {
      campus.finance.pay(i.id, method: 'UPI');
    }
    for (final j in campus.jobs.raisedBy(Cast.student).toList()) {
      campus.jobs
        ..start(j.id)
        ..finish(j.id);
    }
    for (final p in campus.gate.parcelsFor(Cast.student).toList()) {
      campus.gate.handOver(p.id, p.otp);
    }
    Future<void> show(String name, Widget page, {bool dark = false, double tall = 844}) async {
      usePhone(tester, size: Size(390, tall));
      await tester.pumpWidget(
        stage(
          campus: campus,
          session: t.session,
          calm: true,
          brightness: dark ? Brightness.dark : Brightness.light,
          child: KeyedSubtree(key: ValueKey(name), child: page),
        ),
      );
      await settle(tester, const Duration(seconds: 6));
      await shoot(tester, 'nothing_$name', dpr: 1.2);
    }

    await show('tab', const LivingTab(), tall: 1500);
    await show('wallet', const WalletPage(), tall: 1500);
    await show('bills', const BillsPage(), dark: true);
    campus.wallet.topUp(Cast.student, 900, byId: Cast.student);
    final o = campus.canteen.place(Cast.student, {'noodles': 1, 'lassi': 1})!;
    for (var i = 0; i < 3; i++) {
      campus.canteen.advance(o.id);
    }
    campus.canteen.rate(o.id, 4);
    await show('rated', OrderPage(o.id), dark: true, tall: 1150);
  });

  testWidgets('mess', (tester) async {
    await loadFonts();
    usePhone(tester);
    final t = testCampus(role: Role.student);
    await tester.pumpWidget(stage(campus: t.campus, session: t.session, child: const MessPage()));
    await settle(tester);
    await shoot(tester, 'mess_0', dpr: 1.4);
    await tester.tap(find.text('Skip it').first);
    await _run(tester, 220);
    await shoot(tester, 'mess_1', dpr: 1.4);
    await _run(tester, 900);
    final g = await tester.startGesture(const Offset(330, 420));
    for (var i = 0; i < 14; i++) {
      await g.moveBy(const Offset(-18, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await shoot(tester, 'mess_2', dpr: 1.4);
    await g.up();
    await _run(tester, 1500);
    await shoot(tester, 'mess_3', dpr: 1.4);
  });

  testWidgets('art', (tester) async {
    await loadFonts();
    usePhone(tester, size: const Size(750, 600));
    final t = testCampus(role: Role.student);
    await tester.pumpWidget(
      stage(
        campus: t.campus,
        session: t.session,
        child: ColoredBox(
          color: const Color(0xFFF4F1F7),
          child: CustomPaint(painter: _Art(), size: Size.infinite),
        ),
      ),
    );
    await settle(tester);
    await shoot(tester, 'art', dpr: 2);
    usePhone(tester, size: const Size(1000, 1000));
    await tester.pumpWidget(
      stage(
        campus: t.campus,
        session: t.session,
        child: ColoredBox(
          color: const Color(0xFFCBD4DC),
          child: CustomPaint(painter: _MessArt(), size: Size.infinite),
        ),
      ),
    );
    await settle(tester);
    await shoot(tester, 'mess_art', dpr: 1.6);
  });
}

Future<void> _run(WidgetTester tester, int ms) async {
  for (var t = 0; t < ms; t += 20) {
    await tester.pump(const Duration(milliseconds: 20));
  }
}

class _Art extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    const ids = [
      'dosa',
      'idli',
      'poha',
      'paratha',
      'thali',
      'rajma',
      'chole',
      'biryani',
      'roll',
      'bhurji',
      'samosa',
      'vadapav',
      'noodles',
      'chai',
      'coffee',
      'lassi',
      'soda',
      'jamun',
      'x',
    ];
    for (final (i, id) in ids.indexed) {
      paintDish(canvas, id, Offset(75 + i % 5 * 150, 75 + i ~/ 5 * 150), 65);
    }
  }

  @override
  bool shouldRepaint(_Art old) => false;
}

class _MessArt extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final names = {
      for (final day in CanteenStore.mess.values)
        for (final meal in day.values) ...meal,
    };
    for (final (i, name) in names.indexed) {
      final at = Offset(50 + i % 10 * 100, 45 + i ~/ 10 * 118);
      paintMessFood(canvas, name, at, 42);
      (TextPainter(
        text: TextSpan(text: name, style: T.small.size(10).tint(Hues.slipInk)),
        textDirection: TextDirection.ltr,
        maxLines: 2,
      )..layout(maxWidth: 96)).paint(canvas, at + const Offset(-44, 46));
    }
  }

  @override
  bool shouldRepaint(_MessArt old) => false;
}
