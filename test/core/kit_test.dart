import 'dart:async';

import 'package:campus/core/core.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';

import '../support/shots.dart';
import '../support/stage.dart';
import '../support/tests.dart';

/// How the shared widgets in `lib/core` behave under a finger, with a keyboard
/// and for a screen reader.
void main() {
  setUpAll(loadFonts);

  Future<Campus> open(
    WidgetTester tester,
    Widget child, {
    bool calm = false,
    Role role = Role.student,
    void Function(BuildContext, AppLink)? onLink,
  }) async {
    usePhone(tester);
    final t = testCampus(role: role);
    await tester.pumpWidget(
      stage(campus: t.campus, session: t.session, calm: calm, onLink: onLink, child: child),
    );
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
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: CampusButton('Sign', wide: false, onTap: () => taps.add('button')),
          ),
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
      CampusPage(
        title: 'Letters',
        onBack: () {},
        children: [for (var i = 0; i < 30; i++) SizedBox(height: 60, child: Text('$i'))],
      ),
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
  }, moves: true);

  testWidgets('a tap counts while the page moves by itself', (tester) async {
    final scroll = PageScroll(), taps = <int>[];
    addTearDown(scroll.dispose);
    await open(
      tester,
      CampusPage(
        title: 'Letters',
        controller: scroll,
        onBack: () {},
        children: [
          for (var i = 0; i < 30; i++)
            SizedBox(
              height: 60,
              child: Press(onTap: () => taps.add(i), child: Text('$i')),
            ),
        ],
      ),
    );
    unawaited(
      scroll.animateTo(600, duration: const Duration(milliseconds: 400), curve: Curves.linear),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    final finger = await tester.startGesture(tester.getCenter(find.text('10')));
    await tester.pump(const Duration(milliseconds: 60));
    await finger.up();
    await settle(tester);
    expect(taps, [10]);
    // The finger has stopped it.
    expect(scroll.offset, lessThan(400));
  });

  testWidgets('a tap on the clock of the iPhone leads to the top of the page in front', (
    tester,
  ) async {
    await open(
      tester,
      CampusPage(
        title: 'Letters',
        onBack: () {},
        children: [for (var i = 0; i < 30; i++) SizedBox(height: 60, child: Text('$i'))],
      ),
    );
    final page = tester.state<ScrollableState>(find.byType(Scrollable).first).position;
    Future<void> tapClock() async {
      await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        SystemChannels.statusBar.name,
        SystemChannels.statusBar.codec.encodeMethodCall(const MethodCall('handleScrollToTop')),
        (_) {},
      );
      await settle(tester);
    }

    page.jumpTo(700);
    await tester.pump();
    unawaited(
      showCampusSheet<void>(
        tester.element(find.text('12')),
        title: 'A sheet',
        builder: (_) => const Text('over it'),
      ),
    );
    await settle(tester);
    await tapClock();
    expect(page.pixels, 700);
    Navigator.of(tester.element(find.text('over it'))).pop();
    await settle(tester);
    await tapClock();
    expect(page.pixels, 0);
  });

  testWidgets('a page that hardly scrolls still closes its title', (tester) async {
    ScrollPosition page() => tester.state<ScrollableState>(find.byType(Scrollable).first).position;
    Widget letters(double height) => CampusPage(
      title: 'Letters',
      onBack: () {},
      children: [SizedBox(height: height)],
    );
    await open(tester, letters(300));
    expect(page().maxScrollExtent, 0, reason: 'all of it is on the screen');
    final room = page().viewportDimension;
    await open(tester, letters(room - 180));
    expect(page().maxScrollExtent, 52);
    // A field above the keyboard moves the page too.
    unawaited(
      page().animateTo(20, duration: const Duration(milliseconds: 100), curve: Curves.linear),
    );
    await settle(tester, const Duration(seconds: 1));
    expect(page().pixels, 52);
  }, moves: true);

  testWidgets('a scene that hardly scrolls never shows half a headline or half a bar', (
    tester,
  ) async {
    await open(
      tester,
      SceneHome(
        scene: const SizedBox.expand(),
        title: 'Repairs',
        headline: const SceneTitle(
          'Who fixes it?',
          above: 'Kaveri 206',
          below: 'Pull the card up',
          ink: Colors.white,
        ),
        children: [for (var i = 0; i < 30; i++) SizedBox(height: 60, child: Text('$i'))],
      ),
    );
    await settle(tester);
    final page = tester.state<ScrollableState>(find.byType(Scrollable).first).position;
    double bar() => tester
        .widget<Opacity>(
          find.ancestor(of: find.text('Repairs'), matching: find.byType(Opacity)).first,
        )
        .opacity;
    for (var at = 0.0; at < 420; at += 7) {
      page.jumpTo(at);
      await tester.pump();
      await tester.pump(Moves.quick);
      await tester.pump();
      if (find.text('Repairs').evaluate().isNotEmpty) expect(bar(), anyOf(0, 1), reason: 'at $at');
      final mask = find.byType(ShaderMask).evaluate();
      if (mask.isEmpty) continue;
      final part = tester.widget<TweenAnimationBuilder<double>>(
        find
            .ancestor(
              of: find.byType(ShaderMask),
              matching: find.byType(TweenAnimationBuilder<double>),
            )
            .first,
      );
      expect(part.tween.end, anyOf(1, 2), reason: 'at $at');
    }
    expect(bar(), 1);
  });

  testWidgets('every tab has the inbox in one corner and the way to yourself in the other', (
    tester,
  ) async {
    final links = <AppLink>[];
    final c = await open(
      tester,
      const CampusPage(title: 'Desk'),
      onLink: (_, link) => links.add(link),
    );
    expect(find.bySemanticsLabel(RegExp('^Inbox')), findsOneWidget);
    await tester.tap(find.byType(InboxBell));
    expect(links.single.kind, LinkKind.inbox);
    expect(c.inbox.unread(Cast.student), greaterThan(0));
    await tester.tap(find.byType(MeButton));
    expect(links.last.kind, LinkKind.card);
  });

  testWidgets('a page made of a sheet slides away when the sheet is gone', (tester) async {
    final there = ValueNotifier(true);
    addTearDown(there.dispose);
    await open(
      tester,
      Scaffold(
        body: ValueListenableBuilder(
          valueListenable: there,
          builder: (_, on, _) => Column(
            children: [
              const SizedBox(height: 300),
              if (on)
                Builder(
                  builder: (sheet) => Press(
                    onTap: () => sheet.pushPaper<void>(
                      const CampusPage(title: 'The page'),
                      paper: Paper.canary,
                    ),
                    child: const Slip(paper: Paper.canary, child: Text('The sheet')),
                  ),
                ),
            ],
          ),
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
    expect(
      tester.getRect(find.text('The page')).width,
      lessThan(tester.view.physicalSize.width / tester.view.devicePixelRatio),
      reason: 'it goes back into its sheet',
    );
    await settle(tester);
    expect(find.text('The page'), findsNothing);

    await visit();
    there.value = false;
    await tester.pump();
    await tester.tap(find.bySemanticsLabel('Back'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      tester.getTopLeft(find.text('The page')).dy,
      greaterThan(200),
      reason: 'there is no sheet to go back into',
    );
    await settle(tester);
    expect(find.text('The page'), findsNothing);
  }, moves: true);

  testWidgets('a page made of a sheet and the page under it leave together', (tester) async {
    final under = Scaffold(
      body: Center(
        child: Builder(
          builder: (sheet) => Press(
            onTap: () =>
                sheet.pushPaper<void>(const CampusPage(title: 'The page'), paper: Paper.canary),
            child: const Slip(paper: Paper.canary, child: Text('The sheet')),
          ),
        ),
      ),
    );
    await open(
      tester,
      Scaffold(
        body: Center(
          child: Builder(
            builder: (context) => Press(onTap: () => context.push(under), child: const Text('On')),
          ),
        ),
      ),
    );
    for (final next in ['On', 'The sheet']) {
      await tester.tap(find.text(next));
      await settle(tester);
    }
    tester.state<NavigatorState>(find.byType(Navigator).first).popUntil((r) => r.isFirst);
    await settle(tester);
    expect(tester.takeException(), isNull);
    expect(find.text('On').hitTestable(), findsOneWidget);
  });

  testWidgets('a page made of a sheet is built once, however it comes and goes', (tester) async {
    var built = 0;
    final page = Builder(
      builder: (context) {
        built++;
        return ColoredBox(
          color: context.hues.ground,
          child: const Center(child: BackButton()),
        );
      },
    );
    await open(
      tester,
      Scaffold(
        body: Center(
          child: Builder(
            builder: (sheet) => Press(
              onTap: () => sheet.pushPaper<void>(page, paper: Paper.canary),
              child: const Slip(paper: Paper.canary, child: Text('The sheet')),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('The sheet'));
    await settle(tester);
    expect(
      tester.getSize(find.byWidget(page)),
      tester.view.physicalSize / tester.view.devicePixelRatio,
    );
    await tester.tap(find.byType(BackButton));
    await settle(tester);
    expect((built, find.byWidget(page).evaluate().length), (1, 0));
  });

  testWidgets('going back while a page changes into another flies one slip home', (tester) async {
    final signed = ValueNotifier(false);
    Widget slip(String says) => Center(
      child: SlipHero(
        id: 'a',
        child: SizedBox(width: 200, height: 100, child: Text(says)),
      ),
    );
    await open(tester, slip('On the desk'));
    Navigator.of(tester.element(find.text('On the desk'))).push(
      MaterialPageRoute<void>(
        builder: (_) => ValueListenableBuilder(
          valueListenable: signed,
          builder: (_, done, _) => PageSwap(
            child: Scaffold(key: ValueKey(done), body: slip(done ? 'Signed' : 'To sign')),
          ),
        ),
      ),
    );
    await settle(tester);
    signed.value = true;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(find.text('To sign'), findsOneWidget);
    Navigator.of(tester.element(find.text('Signed'))).pop();
    await settle(tester);
    expect(find.text('On the desk'), findsOneWidget);
  }, moves: true);

  testWidgets('a finger has to stay as long on a phone that takes animations out', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
      disableAnimations: true,
    );
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    var done = 0;
    await open(
      tester,
      Center(
        child: HoldButton(label: 'Ring', onDone: () => done++),
      ),
    );
    for (final (stays, rings) in const [(600, 0), (1300, 1)]) {
      final finger = await tester.startGesture(tester.getCenter(find.byType(HoldButton)));
      await settle(tester, Duration(milliseconds: stays));
      await finger.up();
      await settle(tester, const Duration(milliseconds: 500));
      expect(done, rings, reason: 'after $stays ms');
    }
  });

  testWidgets('a figure whose scene changes on its way arrives once, after the frame', (
    tester,
  ) async {
    final scene = ValueNotifier((at: 40.0, height: 60.0));
    var arrived = 0;
    late StateSetter rebuild;
    await open(
      tester,
      StatefulBuilder(
        builder: (context, setState) {
          rebuild = setState;
          final (:at, :height) = scene.value;
          return Stack(
            children: [
              SceneFigure(
                Face.seeded(3),
                at: Offset(at, 200),
                height: height,
                onArrive: () => setState(() => arrived++),
              ),
            ],
          );
        },
      ),
    );
    rebuild(() => scene.value = (at: 300, height: 60));
    await settle(tester, const Duration(milliseconds: 400));
    expect(arrived, 0);
    // The headline breaks into two lines, and everybody gets smaller.
    rebuild(() => scene.value = (at: 290, height: 48));
    await tester.pump();
    expect(tester.takeException(), isNull);
    await settle(tester);
    expect(arrived, 1);
  }, moves: true);

  testWidgets('a slide that is busy cannot be pulled again', (tester) async {
    var done = 0;
    final busy = ValueNotifier(false);
    addTearDown(busy.dispose);
    await open(
      tester,
      Center(
        child: ValueListenableBuilder(
          valueListenable: busy,
          builder: (_, on, _) => SlideToAct(
            label: on ? 'Paying' : 'Slide to pay',
            busy: on,
            reset: false,
            onDone: () => (done++, busy.value = true),
          ),
        ),
      ),
    );
    Future<void> slide() async {
      await tester.dragFrom(
        tester.getTopLeft(find.byType(SlideToAct)) + const Offset(30, 30),
        const Offset(360, 0),
      );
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

  /// Lets [by] pass and returns the share of that time, from 0 to 1, in which a
  /// widget asked for frames.
  Future<double> busy(WidgetTester tester, Duration by) async {
    const frame = Duration(milliseconds: 20);
    var on = 0;
    final all = by.inMilliseconds ~/ 20;
    for (var i = 0; i < all; i++) {
      await tester.pump(frame);
      if (tester.binding.transientCallbackCount > 0) on++;
    }
    return on / all;
  }

  testWidgets('a face asks for frames only while it blinks', (tester) async {
    await open(tester, const Center(child: FaceAvatar(Face(), seed: 5)));
    final share = await busy(tester, const Duration(seconds: 20));
    expect(share, greaterThan(0));
    expect(share, lessThan(.12));
  }, moves: true);

  testWidgets('a scene behind the bar stands still', (tester) async {
    await open(
      tester,
      SceneHome(
        scene: LivePaint((canvas, size, time) {}, of: 0),
        title: 'Today',
        children: [for (var i = 0; i < 30; i++) SizedBox(height: 60, child: Text('$i'))],
      ),
    );
    await settle(tester);
    expect(await busy(tester, const Duration(seconds: 1)), 1);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
    await settle(tester);
    expect(
      await busy(tester, const Duration(seconds: 10)),
      lessThan(.2),
      reason: 'only the face in the bar blinks',
    );
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 900));
    await settle(tester);
    expect(await busy(tester, const Duration(seconds: 1)), 1);
  }, moves: true);

  testWidgets('what is covered hears the news once it is seen again', (tester) async {
    final seen = ValueNotifier(true);
    var built = 0;
    final t = testCampus(role: Role.student);
    await tester.pumpWidget(
      stage(
        campus: t.campus,
        session: t.session,
        child: ValueListenableBuilder(
          valueListenable: seen,
          builder: (_, on, child) => TickerMode(enabled: on, child: child!),
          child: CampusScope(
            campus: t.campus,
            session: t.session,
            child: Builder(
              builder: (context) {
                built++;
                return Text('${context.watch<WalletStore>().balance(Cast.student)}');
              },
            ),
          ),
        ),
      ),
    );
    final before = t.campus.wallet.balance(Cast.student);
    seen.value = false;
    await tester.pump();
    built = 0;
    t.campus.wallet
      ..topUp(Cast.student, 100, byId: Cast.guardian)
      ..topUp(Cast.student, 50, byId: Cast.guardian);
    await tester.pump();
    expect((built, find.text('$before').evaluate().length), (0, 1));
    seen.value = true;
    await tester.pump();
    expect(
      (built, find.text('${before + 150}').evaluate().length),
      (1, 1),
      reason: 'all at once, in the first frame',
    );
    t.campus.wallet.topUp(Cast.student, 50, byId: Cast.guardian);
    await tester.pump();
    expect(find.text('${before + 200}'), findsOneWidget);
  });

  testWidgets('what sways is not built or laid out again', (tester) async {
    var built = 0, painted = 0;
    double? turned;
    await open(
      tester,
      Center(
        child: LayoutBuilder(
          builder: (context, _) {
            built++;
            return CustomPaint(
              painter: _Counts(() => painted++),
              child: Sway(
                turn: (t) => turned = t * .01,
                child: const SizedBox.square(dimension: 40),
              ),
            );
          },
        ),
      ),
    );
    await settle(tester);
    final (b, p, t) = (built, painted, turned!);
    await settle(tester);
    expect((built, painted), (b, p));
    expect(turned, greaterThan(t));
  }, moves: true);

  group('read aloud', () {
    /// What a screen reader reads out, in its order. A ` >` marks what can be
    /// tapped.
    List<String> read(WidgetTester tester) => [
      for (final node in tester.semantics.simulatedAccessibilityTraversal())
        if (node.getSemanticsData() case final d)
          '${d.label}${d.hasAction(SemanticsAction.tap) ? ' >' : ''}'.replaceAll('\n', ', '),
    ];

    testWidgets('the large line of a scene', (tester) async {
      await open(
        tester,
        const SceneTitle(
          'Data Structures',
          above: 'Good morning, Ira',
          below: 'Banyan 204',
          ink: Colors.black,
        ),
      );
      expect(read(tester), ['Good morning, Ira, Data Structures, Banyan 204']);
    });

    testWidgets('the slips of a pile, once they are spread out', (tester) async {
      await open(
        tester,
        SlipPile(
          title: 'On your desk',
          slips: [
            for (final s in ['One', 'Two']) Press(key: ValueKey(s), onTap: () {}, child: Text(s)),
          ],
        ),
      );
      expect(read(tester), [
        'On your desk',
        'Spread out all 2 >',
        '2 slips. Tap to spread them out >',
      ]);
      await tester.tap(find.text('One'), warnIfMissed: false);
      await settle(tester);
      expect(read(tester), ['On your desk', 'Stack them >', 'One >', 'Two >']);
    });

    testWidgets('a question of a slip before its answers', (tester) async {
      await open(
        tester,
        SlipForm(
          title: 'New slip',
          paper: Paper.buff,
          form: 'Slip',
          issuer: 'Office',
          send: 'Send',
          onSend: (_) {},
          steps: [
            SlipStep(
              label: 'Where',
              question: 'Where is it?',
              hint: 'A few words',
              value: null,
              optional: true,
              ask: (_) => const CampusField(label: 'Room'),
            ),
          ],
        ),
      );
      await settle(tester);
      expect(read(tester).skipWhile((s) => !s.startsWith('Where is it')).take(3), [
        'Where is it?, A few words',
        'Room >',
        'You can leave this blank.',
      ]);
    });
  });

  test('what somebody types finds words from their beginning', () {
    expect(finds('ira', 'Ira Sen'), isTrue);
    expect(finds('ira', 'Chirag Pawar'), isFalse);
    expect(finds(' sen  IRA ', 'Ira Sen'), isTrue);
    expect(finds('cs-2a', '2nd year, Computer Science CS-2A'), isTrue);
    expect(finds('2a', 'CS-2A'), isTrue);
    expect(finds('', 'Anyone'), isTrue);
    expect(finds('ira x', 'Ira Sen'), isFalse);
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

/// Calls [painted] whenever the layer it lies in is painted.
class _Counts extends CustomPainter {
  _Counts(this.painted);
  final VoidCallback painted;

  @override
  void paint(Canvas canvas, Size size) => painted();

  @override
  bool shouldRepaint(_Counts old) => true;
}
