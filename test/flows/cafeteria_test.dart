import 'dart:async';

import 'package:campus/app/app.dart';
import 'package:campus/core/core.dart';
import 'package:campus/features/cafeteria/cafeteria_module.dart';
import 'package:campus/features/cafeteria/day/day_page.dart';
import 'package:campus/features/cafeteria/day/day_sums.dart';
import 'package:campus/features/cafeteria/kitchen/leftovers.dart';
import 'package:campus/features/cafeteria/menu/dish_line.dart';
import 'package:campus/features/cafeteria/menu/menu_board.dart';
import 'package:campus/features/cafeteria/mess/mess_page.dart';
import 'package:campus/features/cafeteria/mess/needs.dart';
import 'package:campus/features/cafeteria/orders.dart';
import 'package:campus/features/cafeteria/rail/order_page.dart';
import 'package:campus/features/cafeteria/rail/rail_page.dart';
import 'package:campus/features/cafeteria/rail/token_page.dart';
import 'package:campus/features/cafeteria/rail/walk_in_page.dart';
import 'package:campus/features/student/living/canteen/menu_page.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shots.dart';
import '../support/stage.dart';

final _now = DateTime(2026, 7, 14, 12, 10);

Future<Campus> _open(
  WidgetTester tester,
  Widget child, {
  bool calm = false,
  Size size = const Size(390, 844),
  double scale = 1,
}) async {
  usePhone(tester, size: size);
  final t = testCampus(role: Role.cafeteria, at: _now);
  // A page under it, so that pages which close themselves have somewhere to go.
  await tester.pumpWidget(
    stage(
      campus: t.campus,
      session: t.session,
      calm: calm,
      textScale: scale,
      child: Navigator(
        key: UniqueKey(),
        onGenerateInitialRoutes: (_, _) => [
          MaterialPageRoute<void>(builder: (_) => const SizedBox()),
          MaterialPageRoute<void>(builder: (_) => child),
        ],
      ),
    ),
  );
  await settle(tester);
  return t.campus;
}

Order _token(Campus c, int token) => c.canteen.orders.firstWhere((o) => o.token == token);

/// Where a ticket is, from what a screen reader is told.
Offset _ticket(WidgetTester tester, int token) => tester.getCenter(
  find
      .byWidgetPredicate(
        (w) => w is Semantics && (w.properties.label ?? '').startsWith('Token $token.'),
      )
      .first,
);

Future<void> _pull(WidgetTester tester, Offset from, Offset by, {Offset then = Offset.zero}) async {
  final g = await tester.startGesture(from);
  for (final way in [by, if (then != Offset.zero) then]) {
    for (var i = 0; i < 10; i++) {
      await g.moveBy(way / 10);
      await tester.pump(const Duration(milliseconds: 16));
    }
  }
  await g.up();
  await settle(tester);
}

/// Scrolls down to [it] the way a thumb would, and away from the edges.
Future<void> _reach(WidgetTester tester, Finder it) async {
  for (var i = 0; i < 12 && it.evaluate().isEmpty; i++) {
    await tester.dragFrom(const Offset(8, 600), const Offset(0, -260));
    await tester.pump(const Duration(milliseconds: 500));
  }
  if (Scrollable.maybeOf(tester.element(it.last)) != null) {
    await Scrollable.ensureVisible(tester.element(it.last), alignment: .5);
  }
  await tester.pump(const Duration(milliseconds: 50));
}

Future<void> _press(WidgetTester tester, String text) async {
  await _reach(tester, find.text(text));
  await tester.tap(find.text(text).last);
  await settle(tester);
}

/// The kitchen: the rail with the tickets, the stove, the counter, the menu and
/// the pause.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFonts);

  for (final (name, calm, size, scale) in const [
    ('', false, Size(390, 844), 1.0),
    (' on a small phone', false, Size(360, 690), 1.3),
    (' with motion off', true, Size(390, 844), 1.0),
  ]) {
    testWidgets('a ticket is pulled from the rail to the stove to the counter and torn$name', (
      tester,
    ) async {
      final c = await _open(tester, const RailPage(), calm: calm, size: size, scale: scale);
      final o = _token(c, 45);
      final served = c.canteen.servedToday, told = c.inbox.of(o.personId).length;
      await _pull(tester, _ticket(tester, 45), const Offset(10, 90));
      expect(o.status, OrderStatus.cooking);
      expect(o.startedAt, isNotNull);
      await _pull(tester, _ticket(tester, 45), const Offset(0, 50));
      expect(o.status, OrderStatus.ready);
      expect(c.inbox.of(o.personId).length, told + 1, reason: 'the bell reaches their phone');
      await _pull(tester, _ticket(tester, 45), const Offset(0, 40));
      expect(o.status, OrderStatus.collected);
      expect(c.canteen.servedToday, served + 1);
    });
  }

  testWidgets('a ticket goes to the burner it is let go over', (tester) async {
    final c = await _open(tester, const RailPage());
    // Token 45 hangs over the first burner, where 43 is cooking. It is carried
    // to the last one.
    final from = _ticket(tester, 45), last = _ticket(tester, 47).dx;
    await _pull(tester, from, const Offset(0, 110), then: Offset(last - from.dx, 0));
    expect(_token(c, 45).status, OrderStatus.cooking);
    expect(_ticket(tester, 45).dx, closeTo(last, 40));
  });

  for (final calm in [false, true]) {
    testWidgets(
      'more tickets than fit hang beyond the edge, and a sign brings them in${calm ? ' with motion off' : ''}',
      (tester) async {
        final c = await _open(tester, const RailPage(), calm: calm);
        for (var i = 0; i < 4; i++) {
          c.canteen.walkIn(Cast.student, {'chai': 1});
        }
        await settle(tester, const Duration(seconds: 3));
        expect(_ticket(tester, 51).dx, greaterThan(390), reason: 'seven tickets do not fit');
        final sign = find.bySemanticsLabel(RegExp(r'^\d more on the right$'));
        expect(sign, findsOneWidget);
        await tester.tapAt(tester.getCenter(sign));
        await settle(tester, const Duration(seconds: 5));
        expect(_ticket(tester, 51).dx, lessThan(390));
        expect(find.bySemanticsLabel(RegExp(r'^\d more on the left$')), findsOneWidget);
      },
    );
  }

  testWidgets('an order that is through still has its picture and its words', (tester) async {
    final c = await _open(tester, const OrderPage('or-l41'));
    c.canteen.advance('or-l41');
    await settle(tester, const Duration(seconds: 3));
    expect(find.byType(Leftovers), findsOneWidget);
    expect(find.text('Handed over'), findsWidgets);

    final d = await _open(tester, const OrderPage('or-l45'));
    d.canteen.cancel('or-l45');
    await settle(tester, const Duration(seconds: 3));
    expect(find.byType(Leftovers), findsOneWidget);
  });

  testWidgets('a ticket let go early goes back to its clip, and pushing the rail cooks nothing', (
    tester,
  ) async {
    final c = await _open(tester, const RailPage());
    await _pull(tester, _ticket(tester, 45), const Offset(0, 26));
    await _pull(tester, _ticket(tester, 46), const Offset(-120, 6));
    expect(c.canteen.withStatus(OrderStatus.placed).length, 3);
  });

  testWidgets('pushing up on a ticket scrolls the page', (tester) async {
    await _open(tester, const RailPage());
    final before = tester.getTopLeft(find.text('Someone at the counter')).dy;
    await _pull(tester, _ticket(tester, 46), const Offset(0, -120));
    expect(
      find.text('Someone at the counter').evaluate().isEmpty ||
          tester.getTopLeft(find.text('Someone at the counter')).dy < before - 60,
      isTrue,
    );
  });

  testWidgets('the large button takes what has waited longest', (tester) async {
    final c = await _open(tester, const RailPage());
    final first = nextUp(c.canteen)!;
    expect(first.token, 43);
    await _press(tester, 'Put 43 on the counter');
    expect(first.status, OrderStatus.ready);
    expect(find.text('Put 44 on the counter'), findsOneWidget);
  });

  testWidgets('a tapped ticket opens with its next step and can be cancelled with a reason', (
    tester,
  ) async {
    final c = await _open(tester, const RailPage());
    await tester.tapAt(_ticket(tester, 46));
    await settle(tester);
    await _press(tester, 'Start cooking');
    expect(_token(c, 46).status, OrderStatus.cooking);

    final o = _token(c, 47);
    final money = c.wallet.balance(o.personId);
    await tester.tapAt(_ticket(tester, 47));
    await settle(tester);
    await _press(tester, 'Cancel token 47');
    await _press(tester, 'Samosa ran out');
    expect(o.status, OrderStatus.cancelled);
    expect(c.wallet.balance(o.personId), money + o.total);
    expect(c.canteen.dish('samosa').soldOut, isTrue);
    expect(c.inbox.of(o.personId).first.body, contains('Samosa ran out'));
  });

  testWidgets('a new order clips itself on the rail', (tester) async {
    final c = await _open(tester, const RailPage());
    c.canteen.walkIn(Cast.student, {'poha': 1});
    await settle(tester);
    expect(find.text('4 to cook'), findsWidgets);
    expect(_ticket(tester, 48).dx, greaterThan(_ticket(tester, 47).dx));
    expect(dangersIn(c, ['poha'], Cast.student), isNotEmpty, reason: 'Ira must not eat peanuts');
  });

  testWidgets('a walk-in gets a token, and the stock goes down', (tester) async {
    final c = await _open(tester, const WalkInPage());
    final stock = c.canteen.dish('dosa').stock;
    await tester.tap(find.text('Masala dosa'));
    await tester.tap(find.text('Masala dosa'));
    await tester.tap(find.text('Idli vada'));
    await settle(tester);
    await tester.tap(find.text('1'));
    await settle(tester);
    // It lands on the tray, and can be taken off there as well.
    await tester.tap(find.text('Indori poha'));
    await settle(tester);
    expect(find.bySemanticsLabel('2 masala dosa'), findsOneWidget);
    expect(find.text('Take ₹140 and print'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('1 Indori poha'));
    await settle(tester);
    expect(find.bySemanticsLabel('1 Indori poha'), findsNothing);
    await _press(tester, 'Take ₹110 and print');
    expect(c.canteen.dish('dosa').stock, stock - 2);
    final o = c.canteen.orders.first;
    expect(o.lines, {'dosa': 2});
    expect(o.status, OrderStatus.placed);
    expect(find.byType(WalkInPage), findsNothing);
    await settle(tester, const Duration(seconds: 2));
    expect(find.textContaining('orders before theirs'), findsNothing);

    // Half a pull is not enough, a whole one tears the stub off.
    Offset stub() => tester.getCenter(find.text('We call this number'));
    await _pull(tester, stub(), const Offset(0, 30));
    expect(find.bySemanticsLabel('The customer waits at the counter'), findsOneWidget);
    await _pull(tester, stub(), const Offset(20, 90));
    expect(find.bySemanticsLabel('The customer has the number'), findsOneWidget);
    expect(find.text('There are 5 orders before theirs.'), findsOneWidget);
    await _press(tester, 'Clip it on the rail');
    await settle(tester);
    expect(find.byType(TokenPage), findsNothing);
  });

  for (final (name, calm) in const [('', false), (' with motion off', true)]) {
    testWidgets('the button hands the number over and clips the rest in one go$name', (
      tester,
    ) async {
      final c = await _open(tester, const RailPage(), calm: calm);
      final o = c.canteen.walkIn(Cast.student, {'chai': 2});
      unawaited(
        Navigator.of(tester.element(find.byType(RailPage)))
            .push(MaterialPageRoute<void>(builder: (_) => TokenPage(o.id))),
      );
      await settle(tester, const Duration(seconds: 3));
      expect(find.text('Pull the stub off for Ira.'), findsOneWidget);
      await _press(tester, 'Clip it on the rail');
      await settle(tester, const Duration(seconds: 2));
      expect(find.byType(TokenPage), findsNothing);
      expect(_ticket(tester, o.token).dx, greaterThan(_ticket(tester, 47).dx));
    });
  }

  testWidgets('the sign keeps phones waiting, and turns back', (tester) async {
    final c = await _open(tester, const RailPage());
    await _press(tester, 'Open');
    expect(c.canteen.paused, isTrue);
    expect(find.text('Back at 12:20\u00A0pm'), findsOneWidget);
    expect(c.canteen.place(Cast.student, {'chai': 1}), isNull);
    // Whoever stands at the counter still gets a token.
    expect(c.canteen.walkIn(Cast.student, {'chai': 1}).token, greaterThan(0));
    await _press(tester, '10 min more');
    expect(find.text('Back at 12:30\u00A0pm'), findsOneWidget);

    c.canteen.trays[Cast.student] = {'chai': 2};
    await _press(tester, 'Back at 12:30\u00A0pm');
    expect(c.canteen.paused, isFalse);
    expect(c.inbox.of(Cast.student).first.title, 'The kitchen takes orders again');
    expect(c.canteen.place(Cast.student, {'chai': 1}), isNotNull);
  });

  testWidgets('who is hungry sees the same sign, and can order again when the time is over', (
    tester,
  ) async {
    usePhone(tester);
    final t = testCampus(role: Role.student, at: _now);
    final c = t.campus..canteen.pause(10);
    c.canteen.trays[Cast.student] = {'chai': 2};
    await tester.pumpWidget(stage(campus: c, session: t.session, child: const MenuPage()));
    await settle(tester);
    expect(find.text('Back at 12:20\u00A0pm'), findsOneWidget);
    expect(find.text('Pay and send it in'), findsNothing);
    // Turning the clock by hand would move the end of the pause as well. So the
    // test moves the end instead, and lets the campus notice it.
    final live = LiveCampus(c, t.session, seed: 1)..beat();
    expect(c.canteen.pausedUntil, isNotNull);
    c.canteen.pausedUntil = c.clock.now;
    live.beat();
    expect(c.canteen.pausedUntil, isNull);
    await settle(tester);
    expect(find.text('Pay and send it in'), findsOneWidget);
  });

  testWidgets('a line through a dish sells it out, and rubbing it brings back what was left', (
    tester,
  ) async {
    final c = await _open(tester, const MenuBoard());
    final idli = c.canteen.dish('idli');
    final left = idli.stock;
    Offset row() => tester.getCenter(find.text('Idli vada')) - const Offset(30, 0);
    await _pull(tester, row(), const Offset(40, 0));
    expect(idli.soldOut, isFalse, reason: 'half a line is a slip of the hand');
    await _pull(tester, row(), const Offset(230, 0));
    expect(idli.soldOut, isTrue);
    await _pull(tester, row(), const Offset(230, 0));
    expect(idli.stock, left);
  });

  testWidgets('stock is pushed up and down, the price has a stepper, a special goes on the board', (
    tester,
  ) async {
    final c = await _open(tester, const MenuBoard());
    final poha = c.canteen.dish('poha');
    final before = poha.stock, price = poha.price;
    final dial = find.descendant(
      of: find.ancestor(of: find.text('Indori poha'), matching: find.byType(DishLine)),
      matching: find.text('$before'),
    );
    await _pull(tester, tester.getCenter(dial), const Offset(0, -50));
    expect(poha.stock, greaterThan(before + 5));
    await tester.tap(find.text('Indori poha'));
    await settle(tester);
    await tester.tap(find.bySemanticsLabel('Price, 5 more'));
    await settle(tester);
    expect(poha.price, price + 5);
    await _press(tester, 'Make it today’s special');
    final notice = c.board.notices.firstWhere((n) => n.title == 'Today’s special: Indori poha');
    expect(notice.pinned, isTrue);
    await _press(tester, 'Take it down');
    expect(c.board.notices.contains(notice), isFalse);
  });

  testWidgets('the pots follow the plates', (tester) async {
    final c = await _open(tester, const MessPage());
    final sitting = nextSittings(_now).first;
    expect(sitting.meal, Meal.lunch);
    final coming = c.canteen.headcount(Meal.lunch);
    final food = foodAt(sitting).first;
    expect(find.text('Cook for ${coming + 10}'), findsWidgets);
    await _reach(tester, find.text(food));
    expect(find.text(needOf(food).say(coming + 10)), findsWidgets);
    await _press(tester, 'Dinner');
    expect(find.text('Cook for ${c.canteen.headcount(Meal.dinner) + 10}'), findsWidgets);
    final notices = c.board.notices.length;
    await _press(tester, 'Ask the hostel who is coming');
    expect(c.board.notices.length, notices + 1);
    expect(find.text('Ask the hostel who is coming'), findsNothing);
  });

  test('every dish of the mess has an amount, late at night the next meal is breakfast', () {
    for (final day in CanteenStore.mess.values) {
      for (final dish in day.values.expand((d) => d)) {
        final need = needOf(dish);
        expect(need.total(300), lessThanOrEqualTo(need.pot), reason: '$dish runs over');
      }
    }
    final late = nextSittings(DateTime(2026, 7, 14, 23));
    expect(late.first.meal, Meal.breakfast);
    expect(late.first.day.day, 15);
  });

  testWidgets('the day adds up', (tester) async {
    final c = await _open(tester, const DayPage());
    expect(find.text('${c.canteen.servedToday} served so far'), findsWidgets);
    final wait = averageWait(c.canteen, _now)!;
    expect(find.text('They waited ${wait.round()} min on average'), findsWidgets);
    final (second, sold) = c.canteen.bestSellers[1];
    await tester.tap(find.bySemanticsLabel('${second.name}, $sold sold'), warnIfMissed: false);
    await settle(tester);
    expect(find.textContaining('$sold portions at'), findsOneWidget);
    final days = wasteDays(c.canteen, c.clock.now);
    expect(
      [for (final d in days) Fmt.weekdayShort(d)],
      ['Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun', 'Mon'],
    );
    expect(
      wasteAdvice(const [4, 5, 13, 2, 2, 2, 2], days),
      startsWith('Cook 10 plates fewer on Thursday'),
    );
  });

  testWidgets('before anybody was served, the day says what is in the till', (tester) async {
    final c = await _open(tester, const DayPage());
    c.canteen.orders.clear();
    c.canteen.walkIn(Cast.student, const {'chai': 1});
    await settle(tester);
    expect(find.text('Nobody served yet'), findsWidgets);
    expect(find.text('The first order is in the kitchen'), findsWidgets);
    c.canteen.walkIn(Cast.teacher, const {'chai': 1});
    await settle(tester);
    expect(find.text('2 orders are in the kitchen'), findsWidgets);
    c.canteen.orders.clear();
    c.canteen.turned(Duration.zero);
  });

  testWidgets('an order opens from a link, a lost one says so, other links are left alone', (
    tester,
  ) async {
    final c = await _open(tester, OrderPage(_id(45)));
    expect(find.text('Token 45'), findsWidgets);
    await _press(tester, 'Start cooking');
    expect(_token(c, 45).status, OrderStatus.cooking);
    await _open(tester, const OrderPage('nothing'));
    expect(find.text('This ticket is no longer on the rail.'), findsOneWidget);
    final context = tester.element(find.byType(OrderPage));
    expect(cafeteriaModule.pageFor!(context, const AppLink(LinkKind.order)), isA<RailPage>());
    expect(cafeteriaModule.pageFor!(context, const AppLink(LinkKind.work)), isNull);
  });

  testWidgets(
    'in the app: new orders are counted on the tab, and a sheet does not change the menu under it',
    (tester) async {
      usePhone(tester);
      final t = testCampus(role: Role.cafeteria, at: _now);
      await tester.pumpWidget(CampusApp(campus: t.campus, session: t.session, alive: false));
      await settle(tester);
      expect(
        find.descendant(of: find.byType(BloomNavBar), matching: find.text('3')),
        findsOneWidget,
      );
      await tester.tap(find.descendant(of: find.byType(BloomNavBar), matching: find.text('Menu')));
      await settle(tester);
      await tester.tap(find.text('Masala dosa'));
      await settle(tester);
      await tester.tap(find.bySemanticsLabel('Left today, 5 less'));
      await settle(tester);
      expect(find.bySemanticsLabel('Back'), findsNothing);
    },
  );
}

/// The id of an order of the example day, which is one behind its token.
String _id(int token) => 'or-l${token - 1}';
