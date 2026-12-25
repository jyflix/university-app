import 'package:campus/core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shots.dart';
import '../support/stage.dart';

/// Small manners of the kit that every screen leans on.
void main() {
  setUpAll(loadFonts);

  Future<Campus> open(WidgetTester tester, Widget child, {bool calm = false, Role role = Role.student, void Function(BuildContext, AppLink)? onLink}) async {
    usePhone(tester);
    final t = testCampus(role: role);
    await tester.pumpWidget(stage(campus: t.campus, session: t.session, calm: calm, onLink: onLink, child: child));
    await tester.pump();
    return t.campus;
  }

  testWidgets('a button in a row that can be pressed keeps a slow finger', (tester) async {
    final taps = <String>[];
    await open(
      tester,
      Center(
        child: Press(
          onTap: () => taps.add('row'),
          child: Padding(padding: const EdgeInsets.all(20), child: CampusButton('Sign', wide: false, onTap: () => taps.add('button'))),
        ),
      ),
    );
    final finger = await tester.startGesture(tester.getCenter(find.text('Sign')));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await finger.up();
    await settle(tester, const Duration(milliseconds: 300));
    expect(taps, ['button']);
  });

  testWidgets('a title let go on its way finishes it', (tester) async {
    await open(
      tester,
      CampusPage(title: 'Letters', onBack: () {}, children: [for (var i = 0; i < 30; i++) SizedBox(height: 60, child: Text('$i'))]),
    );
    final page = tester.state<ScrollableState>(find.byType(Scrollable).first).position;
    double height() => tester.getSize(find.text('Letters')).height;
    final large = height();
    Future<void> pull(double by) async {
      final finger = await tester.startGesture(const Offset(200, 500));
      // The first few pixels only tell a drag from a tap.
      await finger.moveBy(Offset(0, by.sign * 20));
      await finger.moveBy(Offset(0, by));
      await tester.pump(const Duration(milliseconds: 200));
      await finger.up();
      await settle(tester, const Duration(seconds: 1));
    }

    await pull(-14);
    expect(page.pixels, 0);
    expect(height(), large);
    await pull(-40);
    expect(page.pixels, 52);
    expect(height(), lessThan(large * .7));
    await pull(-300);
    expect(page.pixels, greaterThan(300), reason: 'further down the page stays where it is');
  });

  testWidgets('every tab has the inbox in its corner', (tester) async {
    final links = <AppLink>[];
    final c = await open(tester, const CampusPage(title: 'Desk'), onLink: (_, link) => links.add(link));
    expect(find.bySemanticsLabel(RegExp('^Inbox')), findsOneWidget);
    await tester.tap(find.byType(InboxBell));
    expect(links.single.kind, LinkKind.inbox);
    expect(c.inbox.unread(Cast.student), greaterThan(0));
  });

  testWidgets('a page made of a sheet slides away when the sheet is gone', (tester) async {
    final there = ValueNotifier(true);
    addTearDown(there.dispose);
    await open(
      tester,
      Scaffold(
        body: ValueListenableBuilder(
          valueListenable: there,
          builder: (_, on, _) => Column(children: [
            const SizedBox(height: 300),
            if (on)
              Builder(
                builder: (sheet) => Press(
                  onTap: () => sheet.pushPaper<void>(const CampusPage(title: 'The page'), paper: Paper.canary),
                  child: const Slip(paper: Paper.canary, child: Text('The sheet')),
                ),
              ),
          ]),
        ),
      ),
    );
    Future<void> visit() async {
      await tester.tap(find.text('The sheet'));
      await settle(tester);
      expect(find.text('The page'), findsOneWidget);
    }

    await visit();
    await tester.tap(find.bySemanticsLabel('Back'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 190));
    expect(tester.getRect(find.text('The page')).width, lessThan(tester.view.physicalSize.width / tester.view.devicePixelRatio), reason: 'it goes back into its sheet');
    await settle(tester);
    expect(find.text('The page'), findsNothing);

    await visit();
    there.value = false;
    await tester.pump();
    await tester.tap(find.bySemanticsLabel('Back'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.getTopLeft(find.text('The page')).dy, greaterThan(200), reason: 'there is no sheet to go back into');
    await settle(tester);
    expect(find.text('The page'), findsNothing);
  });

  testWidgets('a slide that is busy cannot be pulled again', (tester) async {
    var done = 0;
    final busy = ValueNotifier(false);
    addTearDown(busy.dispose);
    await open(
      tester,
      Center(
        child: ValueListenableBuilder(
          valueListenable: busy,
          builder: (_, on, _) => SlideToAct(label: on ? 'Paying' : 'Slide to pay', busy: on, reset: false, onDone: () => (done++, busy.value = true)),
        ),
      ),
    );
    Future<void> slide() async {
      await tester.dragFrom(tester.getTopLeft(find.byType(SlideToAct)) + const Offset(30, 30), const Offset(360, 0));
      await settle(tester, const Duration(seconds: 1));
    }

    await slide();
    expect((done, find.text('Paying').hitTestable().evaluate().isNotEmpty), (1, true));
    await slide();
    expect(done, 1);
    busy.value = false;
    await settle(tester, const Duration(seconds: 1));
    await slide();
    expect(done, 2);
  });

  test('times stay in one piece and minutes that have begun count', () {
    final now = DateTime(2026, 7, 14, 10, 20, 30);
    expect(Fmt.time(now), '10:20\u00A0am');
    expect(Fmt.until(DateTime(2026, 7, 14, 10, 46), now), 'in 26 min');
    expect(Fmt.until(DateTime(2026, 7, 14, 10, 21), now), 'in 1 min');
    expect(Fmt.until(now, now), 'now');
    expect(Fmt.rupees(-1250), '\u2212₹1,250');
  });
}
