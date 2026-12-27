import 'package:campus/core/core.dart';
import 'package:campus/features/guardian/guardian_module.dart';
import 'package:campus/features/guardian/ira/ira_page.dart';
import 'package:campus/features/guardian/money/bill_page.dart';
import 'package:campus/features/guardian/money/money_page.dart';
import 'package:campus/features/guardian/money/pot_scene.dart';
import 'package:campus/features/guardian/passes/pass_page.dart';
import 'package:campus/features/guardian/passes/pen_ink.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/journey.dart';
import '../support/shots.dart';
import '../support/stage.dart';

/// The guardian: the kite that carries a thought, the pot for pocket money, and
/// what there is to sign and to pay.
void main() {
  setUpAll(loadFonts);

  Future<Campus> open(
    WidgetTester tester,
    Widget page, {
    DateTime? at,
    Size size = const Size(390, 844),
    double scale = 1,
    Brightness brightness = Brightness.light,
    bool calm = false,
    void Function(BuildContext, AppLink)? onLink,
    void Function(Campus)? set,
  }) async {
    usePhone(tester, size: size);
    final t = at == null
        ? testCampus(role: Role.guardian)
        : testCampus(role: Role.guardian, at: at);
    set?.call(t.campus);
    await tester.pumpWidget(
      stage(
        campus: t.campus,
        session: t.session,
        brightness: brightness,
        calm: calm,
        textScale: scale,
        onLink: onLink,
        child: page,
      ),
    );
    await settle(tester, const Duration(seconds: 3));
    return t.campus;
  }

  List<String> toIra(Campus c) => [
    for (final t in c.chat.threads)
      if (t.members.contains(Cast.guardian) && t.members.contains(Cast.student))
        for (final l in t.lines) l.text,
  ];

  Future<void> tug(WidgetTester tester, Offset kite) async {
    final g = await tester.startGesture(kite);
    for (var i = 0; i < 12; i++) {
      await g.moveBy(const Offset(-4, 10));
      await settle(tester, const Duration(milliseconds: 16));
    }
    await g.up();
    await settle(tester, const Duration(milliseconds: 1500));
  }

  for (final calm in [false, true]) {
    testWidgets('pulling the kite sends one thought, and only one${calm ? ', calmly' : ''}', (
      tester,
    ) async {
      final c = await open(tester, const IraPage(), calm: calm);
      await tug(tester, const Offset(278, 160));
      await settle(tester, const Duration(seconds: 3));
      expect(toIra(c), ['Thinking of you.']);
      await tug(tester, const Offset(278, 160));
      expect(toIra(c), hasLength(1));
      expect(find.textContaining('Let the string rest'), findsOneWidget);
      await settle(tester, const Duration(seconds: 5));
    });
  }

  testWidgets('the button does the same, and says good night at night', (tester) async {
    final c = await open(
      tester,
      const IraPage(),
      at: DateTime(2026, 7, 14, 22, 10),
      set: (c) => c.hostel.setPresence(Cast.student, Presence.room),
    );
    expect(find.text('Ira is in for the night'), findsWidgets);
    await tester.ensureVisible(find.text('Say good night'));
    await tester.tap(find.text('Say good night'));
    await settle(tester, const Duration(seconds: 3));
    expect(toIra(c), ['Good night.']);
  });

  testWidgets('the warden can be written to', (tester) async {
    AppLink? link;
    final c = await open(tester, const IraPage(), onLink: (_, l) => link = l);
    final warden = c.people.persona(Role.warden);
    await tester.scrollUntilVisible(
      find.text(warden.styled),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -160));
    await settle(tester);
    await tester.tap(find.text(warden.styled));
    await settle(tester, const Duration(seconds: 1));
    expect(link, AppLink(LinkKind.write, warden.id));
  });

  testWidgets('a visit is booked from the page', (tester) async {
    await open(tester, const IraPage());
    expect(find.text('Your visit'), findsNothing);
    await tester.scrollUntilVisible(
      find.text('Visit Ira'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -160));
    await settle(tester);
    await tester.tap(find.text('Visit Ira'));
    await settle(tester);
    expect(find.text('What brings you?'), findsOneWidget);
  });

  testWidgets('the pass for a visit is found on the page', (tester) async {
    AppLink? link;
    final c = await open(
      tester,
      const IraPage(),
      onLink: (_, l) => link = l,
      set: (c) => c.gate.invite(
        name: c.people.byId(Cast.guardian).name,
        phone: '9845012345',
        purpose: 'Coming to see Ira',
        hostId: Cast.student,
        expectedAt: DateTime(2026, 7, 18, 11),
        by: Cast.guardian,
      ),
    );
    final v = c.gate.visitors.first;
    expect(find.text('Show ${v.code} at ${University.mainGate}'), findsOneWidget);
    await tester.tap(find.text('Show ${v.code} at ${University.mainGate}'));
    await settle(tester);
    expect(link, AppLink(LinkKind.visitor, v.id));
  });

  testWidgets('a pass is signed with a finger', (tester) async {
    final c = await open(tester, const PassPage('op-2'));
    expect(find.text('Sign'), findsNothing);
    final box = tester.getRect(find.byType(SignLine));
    final g = await tester.startGesture(box.centerLeft + const Offset(40, 0));
    for (var i = 0; i < 20; i++) {
      await g.moveBy(Offset(9, i.isEven ? -18 : 18));
    }
    await g.up();
    await settle(tester);
    await tester.tap(find.text('Start again'));
    await settle(tester);
    expect(find.text('Sign'), findsNothing);
    final again = await tester.startGesture(box.centerLeft + const Offset(40, 0));
    for (var i = 0; i < 20; i++) {
      await again.moveBy(Offset(9, i.isEven ? -18 : 18));
    }
    await again.up();
    await settle(tester);
    await tester.tap(find.text('Sign'));
    await settle(tester, const Duration(seconds: 4));
    expect(c.outpass.byId('op-2').status, PassStatus.consented);
    expect(find.text('Signed'), findsWidgets);
    expect(find.byType(InkMark), findsOneWidget);
    expect(find.byType(Handoff), findsOneWidget);
  });

  for (final calm in [false, true]) {
    testWidgets('the name can be written for them${calm ? ', calmly' : ''}', (tester) async {
      final c = await open(
        tester,
        const PassPage('op-2'),
        size: const Size(360, 690),
        scale: 1.3,
        calm: calm,
      );
      await tester.tap(find.text('Sign for me'));
      await settle(tester, const Duration(seconds: 3));
      await tester.tap(find.text('Sign'));
      await settle(tester, const Duration(seconds: 4));
      expect(c.outpass.byId('op-2').status, PassStatus.consented);
      expect(find.text('Signed'), findsWidgets);
    });
  }

  testWidgets('a pass goes back with a reason', (tester) async {
    final c = await open(tester, const PassPage('op-2'));
    await tester.tap(find.text('Not this time'));
    await settle(tester, const Duration(seconds: 1));
    await tester.tap(find.text('Exams are close'));
    await settle(tester);
    await tester.tap(find.text('Send it back'));
    await settle(tester, const Duration(seconds: 2));
    expect(c.outpass.byId('op-2').status, PassStatus.declined);
    expect(c.outpass.byId('op-2').declineReason, 'Exams are close');
  });

  for (final calm in [false, true]) {
    testWidgets('money is dragged and tapped into the pot${calm ? ', calmly' : ''}', (
      tester,
    ) async {
      final c = await open(tester, const MoneyPage(), calm: calm);
      final before = c.wallet.balance(Cast.student);
      final scene = tester.getRect(find.byType(PotScene));
      final pot = Offset(scene.width * .725, 300);
      final g = await tester.startGesture(Offset(195, scene.bottom - 40));
      for (var i = 1; i <= 10; i++) {
        await g.moveTo(Offset.lerp(Offset(195, scene.bottom - 40), pot, i / 10)!);
        await settle(tester, const Duration(milliseconds: 32));
      }
      await g.up();
      // [settle] pumps every 100 ms, and the money moves by a thirtieth of a second
      // in each of these frames at most. So this takes longer than on a phone.
      await settle(tester, const Duration(seconds: 4));
      expect(find.text('Send ₹200 to Ira'), findsOneWidget);
      // A banknote dropped short of the pot goes back to its place.
      final short = await tester.startGesture(Offset(195, scene.bottom - 40));
      await short.moveBy(const Offset(-120, -30));
      await settle(tester, const Duration(milliseconds: 400));
      await short.up();
      await settle(tester, const Duration(seconds: 2));
      expect(find.text('Send ₹200 to Ira'), findsOneWidget);
      await tester.tapAt(Offset(60, scene.bottom - 40));
      await settle(tester, const Duration(seconds: 4));
      expect(c.wallet.balance(Cast.student), before);
      await tester.tap(find.text('Send ₹300 to Ira'));
      await settle(tester, const Duration(seconds: 2));
      expect(c.wallet.balance(Cast.student), before + 300);
      await settle(tester, const Duration(seconds: 4));
    });
  }

  testWidgets('a note let go in the air above the pot falls in', (tester) async {
    await open(tester, const MoneyPage());
    final scene = tester.getRect(find.byType(PotScene));
    final g = await tester.startGesture(Offset(195, scene.bottom - 40));
    for (var i = 1; i <= 10; i++) {
      await g.moveTo(
        Offset.lerp(Offset(195, scene.bottom - 40), Offset(scene.width * .725, 150), i / 10)!,
      );
      await settle(tester, const Duration(milliseconds: 32));
    }
    await settle(tester);
    await g.up();
    await settle(tester, const Duration(seconds: 4));
    expect(find.text('Send ₹200 to Ira'), findsOneWidget);
  });

  test('money still in the air counts towards the next sum', () {
    final fill = PotFill()
      ..take(500)
      ..land(500)
      ..take(200)
      ..empty()
      ..land(200);
    expect(fill.sum, 200);
    for (var i = 0; i < 9; i++) {
      expect(fill.take(500), isTrue);
    }
    expect(fill.take(500), isFalse);
    expect(fill.take(200), isTrue);
  });

  testWidgets('the pot takes ₹5,000 at most, and money can be taken out', (tester) async {
    final c = await open(tester, const MoneyPage(), calm: true);
    final before = c.wallet.balance(Cast.student);
    final node = tester.getSemantics(find.bySemanticsLabel('Put ₹500 in the pot'));
    for (var i = 0; i < 11; i++) {
      tester.binding.performSemanticsAction(
        SemanticsActionEvent(
          type: SemanticsAction.tap,
          nodeId: node.id,
          viewId: tester.view.viewId,
        ),
      );
    }
    await settle(tester);
    expect(find.text('Send ₹5,000 to Ira'), findsOneWidget);
    await tester.tap(find.text('Take it out again'));
    await settle(tester);
    expect(find.textContaining('Drag coins'), findsOneWidget);
    expect(c.wallet.balance(Cast.student), before);
    await settle(tester, const Duration(seconds: 5));
  });

  testWidgets('the dial sets the daily limit', (tester) async {
    final c = await open(tester, const MoneyPage());
    // The middle of the screen is where the notes lie, so scroll from below.
    await tester.dragFrom(const Offset(195, 760), const Offset(0, -700));
    await settle(tester);
    await tester.ensureVisible(find.text('a day'));
    await settle(tester);
    await tester.tap(find.byIcon(Icons.add_rounded));
    await settle(tester);
    expect(c.wallet.dailyLimit(Cast.student), 350);
    final dial = tester.getCenter(find.text('a day')) - const Offset(0, 14);
    final g = await tester.startGesture(dial + const Offset(-80, 0));
    for (final o in const [
      Offset(-56, -56),
      Offset(0, -80),
      Offset(56, -56),
      Offset(80, 0),
      Offset(56, 60),
    ]) {
      await g.moveTo(dial + o);
      await settle(tester, const Duration(milliseconds: 40));
    }
    await g.up();
    await settle(tester);
    expect(c.wallet.dailyLimit(Cast.student), 0);
    expect(find.text('No limit'), findsOneWidget);
  });

  for (final calm in [false, true]) {
    testWidgets('a bill is paid by sliding, and prints a receipt${calm ? ', calmly' : ''}', (
      tester,
    ) async {
      final c = await open(
        tester,
        Builder(
          builder: (context) => Press(
            onTap: () => context.push(const BillPage('iv-2')),
            child: const Text('The bill'),
          ),
        ),
        calm: calm,
      );
      await tester.tap(find.text('The bill'));
      await settle(tester);
      await tester.tap(find.text('Card'));
      await settle(tester);
      await tester.drag(find.byIcon(Icons.currency_rupee_rounded), const Offset(330, 0));
      await settle(tester, const Duration(seconds: 6));
      final bill = c.finance.byId('iv-2');
      expect(bill.status, InvoiceStatus.paid);
      expect(bill.method, 'Card');
      expect(find.text('Receipt').hitTestable(), findsOneWidget);
      await tester.tap(find.text('Done'));
      await settle(tester);
      expect(find.text('The bill').hitTestable(), findsOneWidget);
    });
  }

  testWidgets('a bill is paid also when the page is left while the bank is asked', (tester) async {
    final c = await open(tester, const BillPage('iv-2'));
    await tester.drag(find.byIcon(Icons.currency_rupee_rounded), const Offset(330, 0));
    await settle(tester, const Duration(milliseconds: 300));
    expect(c.finance.byId('iv-2').status, InvoiceStatus.due);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
    expect(c.finance.byId('iv-2').status, InvoiceStatus.paid);
  });

  testWidgets('a signature counts also when the page is left at once', (tester) async {
    final c = await open(tester, const PassPage('op-2'));
    await tester.tap(find.text('Sign for me'));
    await settle(tester, const Duration(seconds: 3));
    await tester.tap(find.text('Sign'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
    expect(c.outpass.byId('op-2').status, PassStatus.consented);
  });

  testWidgets('going back the moment a pass is signed does no harm', (tester) async {
    final j = await Journey.begin(tester, Role.guardian);
    await j.tap('All passes');
    await j.tap('Ira to Old Town, Vanagiri', then: 1500);
    await j.tap('Sign for me', then: 3000);
    await j.tap('Sign', then: 0);
    while (j.campus.outpass.byId('op-2').status == PassStatus.requested) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tap(find.bySemanticsLabel('Back').last);
    await settle(tester);
    expect(find.text('Outpasses'), findsWidgets);
    expect(find.text('Signed'), findsNothing);
  });

  testWidgets('the badges count what waits', (tester) async {
    late List<int> badges;
    final c = await open(
      tester,
      Builder(
        builder: (context) {
          badges = [for (final t in guardianModule.tabs) t.badge?.call(context) ?? 0];
          return const SizedBox();
        },
      ),
    );
    expect(badges, [1, 0, 2]);
    c.outpass.consent('op-2');
    c.finance.pay('iv-2', method: 'UPI', byId: Cast.guardian);
    await settle(tester);
    expect(badges, [0, 0, 1]);
  });

  group('every link opens on a small phone with large text', () {
    final links = <String, AppLink Function(Campus)>{
      'outpass': (_) => const AppLink(LinkKind.outpass),
      'outpass to sign': (_) => const AppLink(LinkKind.outpass, 'op-2'),
      'outpass of before': (_) => const AppLink(LinkKind.outpass, 'op-1'),
      'invoice': (_) => const AppLink(LinkKind.invoice),
      'invoice due': (_) => const AppLink(LinkKind.invoice, 'iv-3'),
      'invoice paid': (_) => const AppLink(LinkKind.invoice, 'iv-1'),
      'invoice unknown': (_) => const AppLink(LinkKind.invoice, 'iv-gone'),
      'wallet': (_) => const AppLink(LinkKind.wallet),
      'register': (_) => const AppLink(LinkKind.register),
      'register of a class': (c) =>
          AppLink(LinkKind.register, c.timetable.sectionDay('CS-2A', c.clock.now).first.id),
      'register unknown': (_) => const AppLink(LinkKind.register, 'nothing'),
      'visit': (_) => const AppLink(LinkKind.visit),
      'visit done': (_) => const AppLink(LinkKind.visit, 'vt-7'),
      'result': (_) => const AppLink(LinkKind.result),
      'result opened': (_) => const AppLink(LinkKind.result, 't2'),
      'result sealed': (_) => const AppLink(LinkKind.result, 't3'),
    };
    for (final MapEntry(key: name, value: link) in links.entries) {
      testWidgets(name, (tester) async {
        final c = await open(
          tester,
          Builder(builder: (context) => guardianModule.pageFor!(context, link(context.campus))!),
          size: const Size(360, 690),
          scale: 1.3,
          brightness: Brightness.dark,
        );
        expect(c, isNotNull);
        await tester.drag(find.byType(Scrollable).first, const Offset(0, -500));
        await settle(tester, const Duration(seconds: 1));
      });
    }
  });

  group('the roof at any hour', () {
    for (final (name, at) in [
      ('early', DateTime(2026, 7, 14, 5, 50)),
      ('sunday', DateTime(2026, 7, 19, 11)),
      ('evening', DateTime(2026, 7, 14, 18, 40)),
      ('past midnight', DateTime(2026, 7, 15, 0, 20)),
    ]) {
      testWidgets(name, (tester) async {
        await open(tester, const IraPage(), at: at, size: const Size(360, 690), scale: 1.3);
        await tester.drag(find.byType(Scrollable).first, const Offset(0, -900));
        await settle(tester, const Duration(seconds: 1));
        await tester.drag(find.byType(Scrollable).first, const Offset(0, -1600));
        await settle(tester, const Duration(seconds: 1));
      });
    }
  });
}
