import 'package:campus/core/core.dart';
import 'package:campus/features/student/living/canteen/dish_rating.dart';
import 'package:campus/features/student/living/canteen/menu_page.dart';
import 'package:campus/features/student/living/canteen/order_page.dart';
import 'package:campus/features/student/living/living.dart';
import 'package:campus/features/student/living/mess/mess_page.dart';
import 'package:campus/features/student/living/money/bills_page.dart';
import 'package:campus/features/student/living/money/gullak_view.dart';
import 'package:campus/features/student/living/money/wallet_page.dart';
import 'package:campus/features/student/living/room/room_look.dart';
import 'package:campus/features/student/living/room/room_scene.dart';
import 'package:campus/features/student/living/tab/room_news.dart';

import '../support/shots.dart';
import '../support/stage.dart';
import '../support/tests.dart';

const _second = Duration(seconds: 1);

/// The student's room, the things in it, and food from the canteen and the mess.
void main() {
  setUpAll(loadFonts);

  Future<Campus> open(
    WidgetTester tester,
    Widget page, {
    bool calm = false,
    DateTime? at,
    List<AppLink>? links,
  }) async {
    usePhone(tester);
    final t = at == null ? testCampus(role: Role.student) : testCampus(role: Role.student, at: at);
    await tester.pumpWidget(
      stage(
        campus: t.campus,
        session: t.session,
        calm: calm,
        onLink: (_, link) => links?.add(link),
        child: page,
      ),
    );
    await settle(tester, _second);
    return t.campus;
  }

  Finder label(String start) => find.bySemanticsLabel(RegExp('^$start'));

  testWidgets('things in the room open their pages', (tester) async {
    final links = <AppLink>[];
    final campus = await open(tester, const LivingTab(), links: links);
    final handle = tester.ensureSemantics();
    await tester.pump();
    for (final (thing, link) in [
      ('Your wallet', const AppLink(LinkKind.wallet)),
      ('Canteen food', const AppLink(LinkKind.order)),
      ('Bill on the wall', AppLink(LinkKind.invoice, campus.finance.dueFor(Cast.student).first.id)),
      ('Library books', const AppLink(LinkKind.loan, 'ln-1')),
      (
        'Parcel by the door',
        AppLink(
          LinkKind.parcel,
          campus.gate.parcelsFor(Cast.student).firstWhere((p) => p.waiting).id,
        ),
      ),
      (
        'Ceiling fan',
        AppLink(LinkKind.job, campus.jobs.raisedBy(Cast.student).lastWhere((j) => j.open).id),
      ),
    ]) {
      links.clear();
      await tester.tap(label(thing).first);
      await settle(tester, _second);
      expect(links.map((l) => '$l'), ['$link'], reason: thing);
    }
    handle.dispose();
  });

  testWidgets('the fan runs smoothly once the repair is done, and then opens the form', (
    tester,
  ) async {
    final links = <AppLink>[];
    final campus = await open(tester, const LivingTab(), links: links);
    RoomLook look() => tester.widget<RoomScene>(find.byType(RoomScene)).look;
    expect(look().fanAiling, isTrue);
    for (final j in campus.jobs.raisedBy(Cast.student).where((j) => j.open).toList()) {
      campus.jobs
        ..start(j.id)
        ..finish(j.id);
    }
    // Long enough for the message about it to leave the top of the screen.
    await settle(tester, const Duration(seconds: 8));
    expect(look().fanAiling, isFalse);
    expect(look().tags[RoomThing.fan], isNull);
    await tester.tapAt(tester.getTopLeft(find.byType(RoomScene)) + const Offset(150, 72));
    await settle(tester, _second);
    expect(links.single.kind, LinkKind.job);
    expect(links.single.id, isNull);
  });

  test('only the fan itself makes the fan ail, and the own room goes first', () {
    final (:campus, :session) = testCampus(role: Role.student);
    final me = session.me, jobs = campus.jobs;
    Job raise(String what, String place) =>
        jobs.raise(kind: JobKind.other, title: what, detail: '', place: place, by: me.id);
    final fan = fanRepair(jobs, me)!;
    final tap = raise('Tap drips', 'Kaveri ${me.room}');
    expect(fanRepair(jobs, me), fan);
    expect(openRepair(jobs, me), tap);
    raise('Lamp flickers', 'Peepal Library');
    expect(openRepair(jobs, me), tap);
    jobs
      ..start(fan.id)
      ..finish(fan.id);
    expect(fanRepair(jobs, me), isNull);

    me.room = '301';
    expect(openRepair(jobs, me)!.title, 'Lamp flickers');
    final here = raise('Fan stands still', 'Kaveri 301');
    expect((fanRepair(jobs, me), openRepair(jobs, me)), (here, here));
  });

  testWidgets('the headline follows what matters most', (tester) async {
    final campus = await open(tester, const LivingTab(), at: DateTime(2026, 7, 14, 13));
    expect(find.text('Lunch is on'), findsWidgets);
    campus.wallet.pay(Cast.student, 300, 'Annapurna Canteen');
    await settle(tester, _second);
    expect(find.text('Limit reached'), findsWidgets);
    campus.wallet.setDailyLimit(Cast.student, 1000);
    final o = campus.canteen.place(Cast.student, {'chai': 1})!;
    campus.canteen
      ..advance(o.id)
      ..advance(o.id);
    await settle(tester, _second);
    expect(find.text('Token ${o.token} is ready'), findsWidgets);
    expect(tester.widget<RoomScene>(find.byType(RoomScene)).look.order, OrderStatus.ready);
  });

  testWidgets('the lamp cord switches the lamp', (tester) async {
    await open(tester, const LivingTab(), at: DateTime(2026, 7, 14, 22));
    bool lamp() => tester.widget<RoomScene>(find.byType(RoomScene)).lamp;
    final handle = tester.ensureSemantics();
    await tester.pump();
    expect(lamp(), isTrue);
    await tester.tap(label('Desk lamp').first);
    await settle(tester, _second);
    expect(lamp(), isFalse);
    await tester.drag(label('Desk lamp').first, const Offset(0, 60));
    await settle(tester, _second);
    expect(lamp(), isTrue);
    handle.dispose();
  });

  for (final calm in [false, true]) {
    testWidgets('order, cook, collect and rate${calm ? ', without motion' : ''}', (tester) async {
      final campus = await open(tester, const MenuPage(), calm: calm);
      final before = campus.wallet.balance(Cast.student);
      await tester.tap(find.textContaining('Masala dosa'));
      await settle(tester, _second);
      await tester.tap(find.textContaining('Idli vada'));
      await tester.tap(find.textContaining('Idli vada'));
      await settle(tester, const Duration(seconds: 2));
      await tester.tap(find.text('Pay and send it in'));
      await settle(tester, const Duration(seconds: 5));

      final o = campus.canteen.liveOrderOf(Cast.student)!;
      expect(o.lines, {'dosa': 1, 'idli': 2});
      expect(campus.wallet.balance(Cast.student), before - o.total);
      expect(find.text('On the rail'), findsWidgets);

      campus.canteen.advance(o.id);
      await settle(tester, _second);
      expect(find.text('Cooking now'), findsWidgets);
      expect(find.textContaining('Cancel and get'), findsNothing);
      campus.canteen.advance(o.id);
      await settle(tester, const Duration(seconds: 6));
      await tester.tap(find.text('Tear off the stub and collect'));
      await settle(tester, const Duration(seconds: 2));
      expect(o.status, OrderStatus.collected);

      // The fifth petal is the one at the upper left.
      await tester.tapAt(
        tester.getTopLeft(find.byType(DishRating)) +
            Offset(tester.getSize(find.byType(DishRating)).width / 2 - 50, 88),
      );
      await settle(tester, const Duration(seconds: 3));
      expect(o.rating, 5);
      await tester.pumpWidget(const SizedBox());
      await settle(tester, const Duration(seconds: 3));
    });
  }

  testWidgets('an order can be cancelled before it is cooked', (tester) async {
    usePhone(tester);
    final t = testCampus(role: Role.student);
    final before = t.campus.wallet.balance(Cast.student);
    final o = t.campus.canteen.place(Cast.student, {'noodles': 1})!;
    await tester.pumpWidget(stage(campus: t.campus, session: t.session, child: OrderPage(o.id)));
    await settle(tester, _second);
    await tester.ensureVisible(find.textContaining('Cancel and get'));
    await settle(tester, _second);
    await tester.tap(find.textContaining('Cancel and get'));
    await settle(tester, _second);
    await tester.tap(find.text('Cancel the order'));
    await settle(tester, const Duration(seconds: 2));
    expect(o.status, OrderStatus.cancelled);
    expect(t.campus.wallet.balance(Cast.student), before);
  });

  testWidgets('an allergy is asked about first', (tester) async {
    await open(tester, const MenuPage());
    await tester.tap(find.textContaining('Indori poha'));
    await settle(tester, _second);
    expect(find.text('Indori poha has peanuts'), findsOneWidget);
    await tester.tap(find.text('Leave it'));
    await settle(tester, _second);
    expect(find.text('Pay and send it in').hitTestable(), findsNothing);
  });

  testWidgets('the tray sheet changes the order and carries a note', (tester) async {
    final campus = await open(tester, const MenuPage(start: {'samosa': 1, 'chai': 1}));
    final handle = tester.ensureSemantics();
    await tester.pump();
    await tester.tap(label('Your tray').first);
    await settle(tester, _second);
    await tester.tap(find.byIcon(Icons.remove_rounded).first);
    await tester.tap(find.byIcon(Icons.add_rounded).hitTestable().last);
    await tester.tap(find.text('Extra chutney'));
    await settle(tester, _second);
    await tester.ensureVisible(find.text('Done'));
    await tester.tap(find.text('Done'));
    await settle(tester, _second);
    await tester.tap(find.text('Pay and send it in'));
    await settle(tester, const Duration(seconds: 5));
    final o = campus.canteen.liveOrderOf(Cast.student)!;
    expect(o.lines, {'chai': 2});
    expect(o.note, 'Extra chutney');
    handle.dispose();
  });

  testWidgets('a wallet that says no offers to ask home', (tester) async {
    final campus = await open(tester, const MenuPage(start: {'biryani': 3}));
    expect(find.text('Pay and send it in'), findsNothing);
    expect(find.textContaining('daily limit'), findsOneWidget);
    await tester.tap(find.text('Ask Sunil'));
    await settle(tester, const Duration(seconds: 4));
    final guardian = campus.people.byId(Cast.student).guardianId!;
    expect(campus.chat.between(Cast.student, guardian).lines.last.text, contains('daily limit'));
    campus.wallet.setDailyLimit(Cast.student, 0);
    await settle(tester, _second);
    expect(find.text('Pay and send it in'), findsOneWidget);
  });

  for (final (how, calm, scrolled) in [
    ('flies to the wallet page and home again', false, false),
    ('stays there without motion', true, false),
    ('stays there once the room is scrolled away', false, true),
  ]) {
    testWidgets('the pot on the desk $how', (tester) async {
      usePhone(tester);
      final t = testCampus(role: Role.student);
      await tester.pumpWidget(
        stage(
          campus: t.campus,
          session: t.session,
          calm: calm,
          onLink: (context, link) => context.push(livingPage(context, link)!),
          child: const LivingTab(),
        ),
      );
      await settle(tester, _second);
      if (scrolled) {
        await tester.dragFrom(const Offset(200, 700), const Offset(0, -420));
        await settle(tester, _second);
      }
      final pot = find.byWidgetPredicate(
        (w) => w is CustomPaint && '${w.painter.runtimeType}' == '_FlyingGullak',
      );
      Future<void> midway() async {
        for (var i = 0; i < 4; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
        expect(pot, calm || scrolled ? findsNothing : findsOneWidget);
        await settle(tester, _second);
        expect(pot, findsNothing);
      }

      final handle = tester.ensureSemantics();
      await tester.pump();
      await tester.tap(scrolled ? find.text('Wallet') : label('Your wallet').first);
      handle.dispose();
      await midway();
      expect(find.byType(WalletPage), findsOneWidget);
      Navigator.of(tester.element(find.byType(WalletPage))).pop();
      await midway();
      expect(find.byType(WalletPage), findsNothing);
    }, moves: !calm && !scrolled);
  }

  testWidgets('the wallet shakes, asks and takes money', (tester) async {
    final campus = await open(tester, const WalletPage());
    await tester.fling(find.byType(GullakView), const Offset(120, 0), 900);
    await settle(tester, const Duration(seconds: 3));
    await tester.tap(find.text('Ask Sunil for money'));
    await settle(tester, _second);
    await tester.tap(find.text('₹1,000').last);
    await settle(tester, _second);
    await tester.tap(find.text('Ask for ₹1,000'));
    await settle(tester, const Duration(seconds: 4));
    final guardian = campus.people.byId(Cast.student).guardianId!;
    expect(campus.chat.between(Cast.student, guardian).lines.last.text, contains('₹1,000'));
    expect(find.byType(Handoff).hitTestable(), findsOneWidget);
    final before = campus.wallet.balance(Cast.student);
    campus.wallet.topUp(Cast.student, 1000, byId: guardian);
    await settle(tester, const Duration(seconds: 8));
    expect(campus.wallet.balance(Cast.student), before + 1000);
  });

  testWidgets('a bill is asked about, and becomes a receipt', (tester) async {
    final campus = await open(tester, const BillPage('iv-2'));
    await tester.tap(find.text('Ask Sunil to pay'));
    await settle(tester, const Duration(seconds: 4));
    final guardian = campus.people.byId(Cast.student).guardianId!;
    expect(campus.chat.between(Cast.student, guardian).lines.last.text, contains('Mess fee'));
    campus.finance.pay('iv-2', method: 'UPI', byId: guardian);
    await settle(tester, const Duration(seconds: 2));
    expect(find.text('Receipt'), findsWidgets);
  });

  testWidgets('meals are skipped, and days swiped', (tester) async {
    final campus = await open(tester, const MessPage());
    await tester.tap(find.text('Skip it').first);
    await settle(tester, _second);
    expect(campus.canteen.coming(Meal.lunch, Cast.student), isFalse);
    await tester.fling(find.textContaining('Kadhi pakora').first, const Offset(-160, 0), 900);
    await settle(tester, const Duration(seconds: 2));
    expect(find.text('Tomorrow'), findsWidgets);
    expect(
      find.textContaining('Beans poriyal', findRichText: true).evaluate().isNotEmpty ||
          find.textContaining('beans poriyal').evaluate().isNotEmpty,
      isTrue,
    );
  });

  testWidgets('every link opens a page', (tester) async {
    usePhone(tester);
    final t = testCampus(role: Role.student);
    final o =
        t.campus.canteen.of(Cast.student).firstOrNull ??
        t.campus.canteen.place(Cast.student, {'chai': 1})!;
    late BuildContext context;
    await tester.pumpWidget(
      stage(
        campus: t.campus,
        session: t.session,
        child: Builder(
          builder: (c) {
            context = c;
            return const SizedBox();
          },
        ),
      ),
    );
    expect(livingPage(context, const AppLink(LinkKind.order)), isA<MenuPage>());
    expect(livingPage(context, AppLink(LinkKind.order, o.id)), isA<OrderPage>());
    expect(livingPage(context, const AppLink(LinkKind.order, 'gone')), isA<MenuPage>());
    expect(livingPage(context, const AppLink(LinkKind.wallet)), isA<WalletPage>());
    expect(livingPage(context, const AppLink(LinkKind.invoice)), isA<BillsPage>());
    expect(livingPage(context, const AppLink(LinkKind.invoice, 'iv-1')), isA<BillPage>());
    expect(livingPage(context, const AppLink(LinkKind.loan)), isNull);
  });
}
