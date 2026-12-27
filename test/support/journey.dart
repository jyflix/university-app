import 'dart:io';

import 'package:campus/app/app.dart';
import 'package:campus/app/curtain.dart';
import 'package:campus/core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'shots.dart';
import 'stage.dart';

/// The whole app in the hands of one person after the other. For tests that
/// follow a slip from the first tap to the last:
///
///     testWidgets('food is ordered and cooked', (tester) async {
///       final j = await Journey.begin(tester, Role.student);
///       await j.tab('Living');
///       await j.tap('Menu');
///       await j.tap('Masala dosa');
///       await j.tap('Pay and send it in', then: 2600);
///       await j.handOver(Role.cafeteria);
///       j.sees('Token 48');
///     });
///
/// The test file needs `setUpAll(loadFonts)`. A single page is tested faster
/// with `stage`.
///
/// The app is pressed where a finger would press it. What lies further down is
/// scrolled into view first, and a tap on something that is covered or gone
/// fails. Nobody else on campus acts by themselves.
///
/// Wherever a method takes `what`, that is a whole piece of text, a [RegExp] for
/// a part of one, an [IconData] or any [Finder].
///
/// Environment variables change how the journeys run:
///
/// - `LOOK` sets up the phone, see [looks].
/// - `PICTURES`, if set, makes [shot] write its pictures, into [shotsDir].
/// - `MAIL`, if set, prints every message that somebody on campus gets.
class Journey {
  Journey._(this.tester, this.campus, this.session);
  final WidgetTester tester;
  final Campus campus;
  final Session session;

  /// Whether [shot] writes pictures.
  static final _pictures = Platform.environment.containsKey('PICTURES');

  /// Starts the app with [role] signed in, on the campus of [testCampus] at [at].
  /// [before] can change that campus before the first frame.
  static Future<Journey> begin(
    WidgetTester tester,
    Role role, {
    DateTime? at,
    Size size = const Size(390, 844),
    void Function(Campus c)? before,
  }) async {
    usePhone(tester, size: looks.contains('small') ? const Size(360, 640) : size);
    WidgetController.hitTestWarningShouldBeFatal = true;
    addTearDown(() => WidgetController.hitTestWarningShouldBeFatal = false);
    final phone = tester.platformDispatcher
      ..platformBrightnessTestValue = looks.contains('dark') ? Brightness.dark : Brightness.light
      ..textScaleFactorTestValue = looks.contains('small') ? 1.3 : 1
      ..accessibilityFeaturesTestValue = FakeAccessibilityFeatures(
        disableAnimations: looks.contains('still'),
      );
    addTearDown(phone.clearAllTestValues);
    final t = testCampus(at: at, role: role);
    t.session.calm = looks.contains('calm');
    before?.call(t.campus);
    await tester.pumpWidget(
      RepaintBoundary(
        key: shotKey,
        child: CampusApp(campus: t.campus, session: t.session, alive: false),
      ),
    );
    final j = Journey._(tester, t.campus, t.session);
    if (Platform.environment.containsKey('MAIL')) {
      final post = t.campus.inbox.arrivals.listen(
        // ignore: avoid_print
        (m) => print(
          'MAIL ${j.me.first} > ${t.campus.people.byId(m.to).first}: ${_plain(m.title)} | ${_plain(m.body)} | ${m.link}',
        ),
      );
      addTearDown(post.cancel);
    }
    await j.wait(700);
    return j;
  }

  /// Whoever holds the phone. The tests call people by their names: the student
  /// is Ira, the cook Joseph, and [Cast] has them all.
  Person get me => session.me;

  /// Lets the app run on for [ms] milliseconds, with a frame every [step]. Long
  /// steps keep the tests quick. The clock on campus stands still: see [later].
  Future<void> wait([int ms = 800, int step = 160]) async {
    await tester.pump();
    for (var left = ms; left > 0; left -= step) {
      await tester.pump(Duration(milliseconds: left < step ? left : step));
    }
  }

  /// Moves the clock on campus on by [by].
  Future<void> later(Duration by) async {
    campus.clock.shift += by;
    await wait(300);
  }

  /// The words of a piece of text, without the pictures in it, and with plain
  /// spaces only.
  static String _words(RichText t) => _plain(t.text.toPlainText(includePlaceholders: false).trim());
  static String _plain(String s) => s.replaceAll('\u00A0', ' ');

  /// The finder for a whole piece of text, a pattern in one, or an icon. A finder
  /// stays what it is.
  static Finder _of(Object what) => switch (what) {
    final Finder f => f,
    final IconData icon => find.byIcon(icon),
    final RegExp p => find.byWidgetPredicate(
      (w) => w is RichText && p.hasMatch(_words(w)),
      description: '$p',
    ),
    final String s => find.byWidgetPredicate(
      (w) => w is RichText && _words(w) == _plain(s),
      description: '"$s"',
    ),
    _ => throw ArgumentError('Nothing to look for: $what'),
  };

  /// The scroll position of the page on top: of the list that takes up the most
  /// height, if there are several. Null when nothing scrolls up and down.
  ScrollPosition? get _list {
    final all = [
      for (final e in find.byType(Scrollable).hitTestable().evaluate())
        (e as StatefulElement).state as ScrollableState,
    ];
    final down = [
      for (final s in all)
        if (s.position.axis == Axis.vertical && s.widget.physics is! NeverScrollableScrollPhysics)
          s.position,
    ];
    return down.isEmpty
        ? null
        : down.reduce((a, b) => b.viewportDimension > a.viewportDimension ? b : a);
  }

  /// Finds [what] on the page on top, scrolling to it when it has to.
  Future<Finder> _reach(Object what, {bool last = false}) async {
    while (_slides) {
      await wait(100);
    }
    final all = _of(what);
    // Long lists build only what is near.
    for (final way in [1, -1]) {
      while (all.evaluate().isEmpty) {
        final list = _list,
            to = list == null
                ? 0.0
                : (list.pixels + way * 320).clamp(list.minScrollExtent, list.maxScrollExtent);
        if (list == null || to == list.pixels) break;
        list.jumpTo(to);
        await _still();
      }
    }
    if (all.evaluate().isEmpty) expect(all, findsWidgets, reason: 'On the screen: ${script()}');
    if (last || all.hitTestable().evaluate().isEmpty) {
      // How far a list goes is only known once its end is built.
      for (var i = 0; i < 3; i++) {
        final before = _list?.pixels;
        await Scrollable.ensureVisible(
          last ? all.evaluate().last : all.evaluate().first,
          alignment: .5,
        );
        await _still();
        if (_list?.pixels == before) break;
      }
      // A slip that dropped in from the top goes away by itself.
      for (var i = 0; i < 30 && all.hitTestable().evaluate().isEmpty; i++) {
        await wait(160);
      }
      // A finder in words looks at what it found before, which may be gone.
      expect(
        all.hitTestable(),
        findsWidgets,
        reason:
            '"${what is Finder ? what.describeMatch(Plurality.many) : what}" is covered or off the screen',
      );
    }
    return last ? all.hitTestable().last : all.hitTestable().first;
  }

  /// Whether a page still slides in or out. People wait for it.
  bool get _slides {
    ModalRoute<Object?>? top;
    tester.state<NavigatorState>(find.byType(Navigator).first).popUntil((r) {
      top = r is ModalRoute ? r : null;
      return true;
    });
    return (top?.animation?.isAnimating ?? false) ||
        (top?.secondaryAnimation?.isAnimating ?? false);
  }

  /// Waits until the list has stopped. While it moves, a tap would only stop it.
  Future<void> _still() async {
    do {
      await wait(100);
    } while (_list?.isScrollingNotifier.value ?? false);
  }

  /// Scrolls until [what] is in view, and fails when it is nowhere on the page.
  Future<void> look(Object what) => _reach(what);

  /// Presses [what] the way people do: the finger stays for a moment. When it is
  /// there more than once, the first is pressed, or with [last] the last one.
  /// Afterwards the app runs on for [then] milliseconds.
  Future<void> tap(Object what, {int then = 800, bool last = false}) async {
    final finger = await tester.startGesture(tester.getCenter(await _reach(what, last: last)));
    await tester.pump(const Duration(milliseconds: 60));
    await tester.pump(const Duration(milliseconds: 60));
    await finger.up();
    await wait(then);
  }

  /// Presses [what] and holds it for [ms] milliseconds.
  Future<void> hold(Object what, {required int ms, int then = 800}) async {
    final finger = await tester.startGesture(tester.getCenter(await _reach(what)));
    await wait(ms);
    await finger.up();
    await wait(then);
  }

  /// Drags by [by], as slowly as people do, and lets go. The finger starts in the
  /// middle of [what], or [from] away from there.
  Future<void> drag(Object what, Offset by, {int then = 800, Offset from = Offset.zero}) async {
    final finger = await tester.startGesture(tester.getCenter(await _reach(what)) + from);
    await tester.pump(const Duration(milliseconds: 40));
    for (var i = 1; i <= 14; i++) {
      await finger.moveBy(by / 14);
      await tester.pump(const Duration(milliseconds: 20));
    }
    await finger.up();
    await wait(then);
  }

  /// Writes [text] into the field with the label [into], or into the only field.
  Future<void> type(String text, {String? into}) async {
    final any = into == null
        ? find.byType(EditableText)
        : find.descendant(
            of: find.byWidgetPredicate(
              (w) => w is CampusField && w.label == into,
              description: 'field "$into"',
            ),
            matching: find.byType(EditableText),
          );
    await tester.enterText(
      any.hitTestable().evaluate().isEmpty
          ? await _reach(any, last: true)
          : any.hitTestable().first,
      text,
    );
    await wait(300);
  }

  /// Opens the tab called [label].
  Future<void> tab(String label) =>
      tap(find.descendant(of: find.byType(BloomNavBar), matching: find.text(label)));

  /// The number on the tab called [tab], for what waits there.
  int badge(String tab) => tester
      .widget<BloomNavBar>(find.byType(BloomNavBar))
      .items
      .firstWhere((i) => i.label == tab)
      .badge;

  /// Presses the back button of the page.
  Future<void> back() => tap(find.bySemanticsLabel('Back'));

  /// Back to the tabs, however many pages are open.
  Future<void> home() async {
    final nav = Navigator.of(tester.element(find.byType(BloomNavBar, skipOffstage: false)));
    nav.popUntil((r) => r.isFirst);
    // An iPhone takes half a second for that.
    await wait(600);
  }

  /// Changes to [role] directly, and starts on their first tab.
  Future<void> become(Role role) async {
    await home();
    tester.element(find.byType(BloomNavBar)).switchTo(role);
    await _travelled(role);
  }

  /// Taps the button on the page that leads to whoever has to act next, and fails
  /// when that is not [to]. It opens the same slip in their hands.
  Future<void> handOver(Role to) async {
    final next = await _reach(find.byType(Handoff));
    expect(tester.widget<Handoff>(next).to, to);
    await tap(next, then: 100);
    await _travelled(to);
  }

  /// Waits until the change of role is over, and checks that it led to [to].
  Future<void> _travelled(Role to) async {
    final curtain = tester.state<CurtainState>(find.byType(Curtain));
    do {
      await wait(400, 200);
    } while (curtain.travelling);
    expect(session.role, to);
  }

  /// Finds the action called [deed] with the search on the Campus tab, and opens
  /// it.
  Future<void> lookUp(String deed) async {
    await tab('Campus');
    await tap(find.bySemanticsLabel('Search the campus'));
    await type(deed);
    await tap(deed);
  }

  /// Opens the message called [title] from the inbox.
  Future<void> mail(Object title) async {
    await tap(find.byType(InboxBell));
    await tap(title);
  }

  /// Every message of whoever holds the phone, newest first.
  List<InboxItem> get letters => campus.inbox.of(me.id);

  /// The titles of the messages that are not read yet, newest first.
  List<String> get unread => [
    for (final m in letters)
      if (!m.read) m.title,
  ];

  /// Fails unless [what] is on the page, exactly [times] times if that is given.
  /// It need not be in view, but it has to be built: [look] scrolls to it. With
  /// `LOOK=small` nothing is checked on a page that scrolls.
  void sees(Object what, {int? times}) {
    // On a small phone it may lie further down, where nothing is built yet.
    if (looks.contains('small') && (_list?.maxScrollExtent ?? 0) > 0) return;
    // The words of a whole page take their time, so they are only read out when
    // something is wrong.
    final there = _of(what).evaluate().length;
    if (times == null ? there > 0 : there == times) return;
    expect(
      _of(what),
      times == null ? findsWidgets : findsNWidgets(times),
      reason: '${me.first} does not see "$what". On the screen: ${script()}',
    );
  }

  /// Fails if [what] is on the page. A long list builds only what is near, so
  /// something far below is not noticed.
  void misses(Object what) =>
      expect(_of(what), findsNothing, reason: '${me.first} should not see "$what"');

  /// All words on the page, in the order they were built, without the icons. The
  /// messages of failed tests quote it.
  String script() => [
    for (final e in find.byType(RichText).evaluate())
      if (_words(e.widget as RichText) case final s when s.isNotEmpty && s.runes.first < 0xE000) s,
  ].join(' | ');

  /// Writes a picture called [name] and prints the words on the page, but only
  /// when `PICTURES` is set. No test calls it: put it into a journey while you
  /// work on one.
  Future<void> shot(String name) async {
    if (!_pictures) return;
    await shoot(tester, name, dpr: 2);
    // ignore: avoid_print
    print('$name: ${script()}');
  }
}
