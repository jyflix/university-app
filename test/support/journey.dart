import 'dart:io';

import 'package:campus/app/app.dart';
import 'package:campus/core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'shots.dart';
import 'stage.dart';

/// The whole app in the hands of one person after the other. It is pressed
/// where a finger would press it: what is covered, gone or below the edge of
/// the screen has to be brought into view first, and a tap that hits nothing
/// fails.
class Journey {
  Journey._(this.tester, this.campus, this.session);
  final WidgetTester tester;
  final Campus campus;
  final Session session;

  /// Pictures of every station are written when `PICTURES` is set.
  static final _pictures = Platform.environment.containsKey('PICTURES');

  static Future<Journey> begin(WidgetTester tester, Role role, {DateTime? at, Size size = const Size(390, 844), void Function(Campus c)? before}) async {
    usePhone(tester, size: size);
    WidgetController.hitTestWarningShouldBeFatal = true;
    addTearDown(() => WidgetController.hitTestWarningShouldBeFatal = false);
    final t = testCampus(at: at, role: role);
    before?.call(t.campus);
    await tester.pumpWidget(RepaintBoundary(key: shotKey, child: CampusApp(campus: t.campus, session: t.session, alive: false)));
    final j = Journey._(tester, t.campus, t.session);
    await j.wait(700);
    return j;
  }

  Person get me => session.me;

  /// Lets the app run on, in steps that are long enough to be quick.
  Future<void> wait([int ms = 800]) async {
    await tester.pump();
    for (var left = ms; left > 0; left -= 160) {
      await tester.pump(Duration(milliseconds: left < 160 ? left : 160));
    }
  }

  /// Lets time pass on campus.
  Future<void> later(Duration by) async {
    campus.clock.shift += by;
    await wait(300);
  }

  /// The words of a piece of text, without the pictures in it, and with plain
  /// spaces only.
  static String _words(RichText t) => _plain(t.text.toPlainText(includePlaceholders: false).trim());
  static String _plain(String s) => s.replaceAll('\u00A0', ' ');

  /// A whole piece of text, a pattern in one, an icon, or any other finder.
  static Finder _of(Object what) => switch (what) {
        final Finder f => f,
        final IconData icon => find.byIcon(icon),
        final RegExp p => find.byWidgetPredicate((w) => w is RichText && p.hasMatch(_words(w)), description: '$p'),
        final String s => find.byWidgetPredicate((w) => w is RichText && _words(w) == _plain(s), description: '"$s"'),
        _ => throw ArgumentError('Nothing to look for: $what'),
      };

  /// The list on the page on top.
  ScrollPosition? get _list {
    final all = [for (final e in find.byType(Scrollable).hitTestable().evaluate()) (e as StatefulElement).state as ScrollableState];
    final down = [for (final s in all) if (s.position.axis == Axis.vertical && s.widget.physics is! NeverScrollableScrollPhysics) s.position];
    return down.isEmpty ? null : down.reduce((a, b) => b.viewportDimension > a.viewportDimension ? b : a);
  }

  /// Finds [what] on the page on top, scrolling to it when it has to.
  Future<Finder> _reach(Object what, {bool last = false}) async {
    final all = _of(what);
    // Long lists build only what is near.
    for (final way in [1, -1]) {
      while (all.evaluate().isEmpty) {
        final list = _list, to = list == null ? 0.0 : (list.pixels + way * 320).clamp(list.minScrollExtent, list.maxScrollExtent);
        if (list == null || to == list.pixels) break;
        list.jumpTo(to);
        await _still();
      }
    }
    expect(all, findsWidgets, reason: 'On the screen: ${script()}');
    if (last || all.hitTestable().evaluate().isEmpty) {
      await Scrollable.ensureVisible(last ? all.evaluate().last : all.evaluate().first, alignment: .5);
      await _still();
      expect(all.hitTestable(), findsWidgets, reason: '"$what" is covered or off the screen');
    }
    return last ? all.hitTestable().last : all.hitTestable().first;
  }

  /// While a list still moves, a finger would only stop it.
  Future<void> _still() async {
    do {
      await wait(100);
    } while (_list?.isScrollingNotifier.value ?? false);
  }

  /// Scrolls until [what] is in view.
  Future<void> look(Object what) => _reach(what);

  /// Presses [what] the way people do: the finger stays for a moment. When it
  /// is there more than once, the first is pressed, or the [last].
  Future<void> tap(Object what, {int then = 800, bool last = false}) async {
    final finger = await tester.startGesture(tester.getCenter(await _reach(what, last: last)));
    await tester.pump(const Duration(milliseconds: 60));
    await tester.pump(const Duration(milliseconds: 60));
    await finger.up();
    await wait(then);
  }

  /// Presses and holds.
  Future<void> hold(Object what, {required int ms, int then = 800}) async {
    final finger = await tester.startGesture(tester.getCenter(await _reach(what)));
    await wait(ms);
    await finger.up();
    await wait(then);
  }

  /// Drags from [what] by [by], as slow as people do, and lets go.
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

  /// Writes into the field called [into], or into the only one.
  Future<void> type(String text, {String? into}) async {
    final box = into == null ? find.byType(EditableText).hitTestable() : find.descendant(of: find.byWidgetPredicate((w) => w is CampusField && w.label == into, description: 'field "$into"'), matching: find.byType(EditableText));
    if (into != null && box.evaluate().isEmpty) await _reach(box);
    expect(box, findsWidgets, reason: 'Nowhere to write. On the screen: ${script()}');
    await tester.enterText(box.first, text);
    await wait(300);
  }

  Future<void> tab(String label) => tap(find.descendant(of: find.byType(BloomNavBar), matching: find.text(label)));

  /// The number on a tab.
  int badge(String tab) => tester.widget<BloomNavBar>(find.byType(BloomNavBar)).items.firstWhere((i) => i.label == tab).badge;

  Future<void> back() => tap(find.bySemanticsLabel('Back'));

  /// Back to the tabs, however many pages are open.
  Future<void> home() async {
    final nav = Navigator.of(tester.element(find.byType(BloomNavBar, skipOffstage: false)));
    nav.popUntil((r) => r.isFirst);
    await wait(500);
  }

  /// Becomes somebody else, and starts on their first tab.
  Future<void> become(Role role) async {
    await home();
    tester.element(find.byType(BloomNavBar)).switchTo(role);
    await _travelled(role);
  }

  /// Goes to whoever has to act next, the way the page offers it.
  Future<void> handOver(Role to) async {
    final next = await _reach(find.byType(Handoff));
    expect(tester.widget<Handoff>(next).to, to);
    await tap(next, then: 100);
    await _travelled(to);
  }

  Future<void> _travelled(Role to) async {
    await wait(2400);
    expect(session.role, to);
  }

  /// Looks [deed] up on the last tab, for whoever does not know where it is.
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

  /// What the bell still counts.
  List<String> get unread => [for (final m in letters) if (!m.read) m.title];

  void sees(Object what, {int? times}) => expect(_of(what), times == null ? findsWidgets : findsNWidgets(times), reason: '${me.first} does not see "$what". On the screen: ${script()}');
  void misses(Object what) => expect(_of(what), findsNothing, reason: '${me.first} should not see "$what"');

  /// All words on the page, in the order they were built.
  String script() => [
        for (final e in find.byType(RichText).evaluate())
          if (_words(e.widget as RichText) case final s when s.isNotEmpty && s.runes.first < 0xE000) s,
      ].join(' | ');

  /// Takes a picture of the station when pictures are wanted.
  Future<void> shot(String name) async {
    if (!_pictures) return;
    await shoot(tester, name, dpr: 2);
    // ignore: avoid_print
    print('$name: ${script()}');
  }
}
