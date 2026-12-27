import 'dart:io';
import 'dart:math' as math;

import 'package:campus/app/app.dart';
import 'package:campus/core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shots.dart';
import '../support/stage.dart';

/// Somebody who presses, drags, types and goes back without thinking, while the
/// campus lives on around them. Whatever they do, nothing breaks and no text
/// runs out of its box.
///
/// Two of them play with every role: one in the morning, and one in the last
/// minutes of a day, on a small phone with large text and little motion.
///
/// `MONKEYS` is the range of seeds and `STEPS` how much each monkey does. With
/// `SAY` set, everything they did is printed:
///
///     MONKEYS=1-40 STEPS=400 flutter test test/app/monkey_test.dart
void main() {
  setUpAll(loadFonts);
  final env = Platform.environment;
  final steps = int.parse(env['STEPS'] ?? '110');
  final [from, to] = [for (final n in (env['MONKEYS'] ?? '1-2').split('-')) int.parse(n)];
  for (final role in Role.values) {
    for (var seed = from; seed <= to; seed++) {
      testWidgets(
        '${role.name}, monkey $seed',
        (tester) => _Monkey(tester, role, seed).play(steps),
        timeout: const Timeout(Duration(minutes: 5)),
      );
    }
  }
}

/// Plays with the app as [role]. The same [seed] always does the same.
class _Monkey {
  _Monkey(this.tester, this.role, this.seed);

  final WidgetTester tester;
  final Role role;
  final int seed;

  late final _dice = math.Random(seed * 101 + role.index);
  final _deeds = <String>[];

  /// The errors that Flutter reported on the way.
  final _faults = <FlutterErrorDetails>[];

  late Size _screen;

  static final _words = [
    'Tea',
    '',
    'For my cousin’s wedding in Nagpur, back on Sunday',
    '7',
    '4711',
    'ira',
    'गुलमोहर',
    'x' * 90,
  ];
  static const _hours = [9, 13, 18, 21, 3, 7];

  int _n(int max) => _dice.nextInt(max);
  X _one<X>(List<X> from) => from[_n(from.length)];

  Future<void> play(int steps) async {
    final second = seed.isEven;
    _screen = second ? const Size(360, 640) : const Size(390, 844);
    usePhone(tester, size: _screen, dpr: 1);
    tester.platformDispatcher.textScaleFactorTestValue = second ? 1.3 : 1;
    tester.platformDispatcher.platformBrightnessTestValue = seed % 4 > 1
        ? Brightness.dark
        : Brightness.light;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    // The second one plays on past midnight.
    final t = testCampus(
      role: role,
      at: second
          ? DateTime(2026, 7, 14, 23, 57)
          : DateTime(2026, 7, 14, _hours[(seed ~/ 2) % _hours.length], 20),
    );
    t.session.calm = seed % 4 == 2;
    final live = LiveCampus(t.campus, t.session, seed: seed);
    await tester.pumpWidget(CampusApp(campus: t.campus, session: t.session, alive: false));
    await settle(tester, const Duration(milliseconds: 900));

    final report = FlutterError.onError;
    FlutterError.onError = _faults.add;
    try {
      for (var i = 0; i < steps && _faults.isEmpty; i++) {
        _deeds.add(await _deed());
        t.campus.clock.shift += const Duration(seconds: 3);
        live.beat();
        for (var frames = 1 + _n(3); frames > 0; frames--) {
          await tester.pump(Duration(milliseconds: _one(const [16, 60, 160, 420])));
        }
      }
      // Whatever is still moving comes to its end.
      await settle(tester, const Duration(seconds: 1));
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 8));
    } finally {
      FlutterError.onError = report;
    }
    if (Platform.environment['SAY'] != null) print(_deeds.join('\n')); // ignore: avoid_print
    if (_faults.isEmpty) return;
    final f = _faults.first;
    final lines = '${f.stack}'.split('\n'),
        ours = [
          for (final line in lines)
            if (line.contains('package:campus')) line.trim(),
        ];
    final where = (ours.isEmpty ? lines.take(16) : ours.take(6)).join('\n');
    fail(
      '${f.exceptionAsString()}\n${f.context ?? ''}\n$where\nStep ${_deeds.length}, after:\n${_deeds.skip(math.max(0, _deeds.length - 14)).join('\n')}',
    );
  }

  Offset get _anywhere =>
      Offset(_dice.nextDouble() * _screen.width, _dice.nextDouble() * _screen.height);

  /// Everything on the screen that answers to a finger, and what is written on
  /// it.
  List<(Offset, String)> get _things {
    final all = <(Offset, String)>[];
    for (final e
        in find
            .byWidgetPredicate(
              (w) =>
                  w is GestureDetector &&
                  (w.onTap ??
                          w.onTapUp ??
                          w.onPanUpdate ??
                          w.onVerticalDragUpdate ??
                          w.onHorizontalDragUpdate) !=
                      null,
            )
            .evaluate()) {
      final box = e.renderObject! as RenderBox;
      if (!box.attached || !box.hasSize || box.size.isEmpty) continue;
      final at = box.localToGlobal(box.size.center(Offset.zero));
      if (at.isFinite && _screen.contains(at)) all.add((at, _said(e)));
    }
    return all;
  }

  String _said(Element e) {
    final says = StringBuffer();
    void read(Element e) {
      if (says.length > 40) return;
      if (e.widget case final RichText t) {
        says.write('${t.text.toPlainText(includePlaceholders: false)} ');
      }
      e.visitChildren(read);
    }

    read(e);
    return '$says'.trim();
  }

  Future<String> _deed() async {
    final things = _things;
    switch (_n(100)) {
      case < 48 when things.isNotEmpty:
        final (at, says) = _one(things);
        await tester.tapAt(at);
        return 'pressed "$says" at ${_at(at)}';
      case < 58:
        final at = _anywhere;
        await tester.tapAt(at);
        return 'tapped at ${_at(at)}';
      case < 68 when things.isNotEmpty:
        final (at, says) = _one(things);
        final by = Offset(_n(300) - 150, _n(300) - 150);
        await tester.timedDragFrom(at, by, Duration(milliseconds: 80 + _n(200)), frequency: 30);
        return 'dragged "$says" at ${_at(at)} by ${_at(by)}';
      case < 78:
        final by = Offset(0, (_n(3) == 0 ? 1 : -1) * (120.0 + _n(400)));
        await tester.timedDragFrom(
          _screen.center(Offset.zero),
          by,
          Duration(milliseconds: 80 + _n(200)),
          frequency: 30,
        );
        return 'scrolled by ${_at(by)}';
      case < 82:
        final at = _anywhere, by = Offset(_n(2) == 0 ? 220 : -220, 0);
        await tester.flingFrom(at, by, 900);
        return 'flung ${_at(at)} by ${_at(by)}';
      case < 86:
        final at = _anywhere, finger = await tester.startGesture(at);
        await tester.pump(const Duration(milliseconds: 600));
        await tester.pump(const Duration(milliseconds: 600));
        await finger.up();
        return 'held ${_at(at)}';
      case < 88:
        final mid = _screen.center(Offset.zero);
        final a = await tester.startGesture(mid - const Offset(40, 0)),
            b = await tester.startGesture(mid + const Offset(40, 0));
        final by = Offset(_n(200) - 60, 0);
        await a.moveBy(-by / 2);
        await b.moveBy(by / 2);
        await tester.pump(const Duration(milliseconds: 16));
        await a.up();
        await b.up();
        return 'pinched by ${by.dx}';
      case < 94 when find.byType(EditableText).hitTestable().evaluate().isNotEmpty:
        final box = find.byType(EditableText).hitTestable(), text = _one(_words);
        await tester.enterText(box.at(_n(box.evaluate().length)), text);
        await tester.testTextInput.receiveAction(TextInputAction.done);
        return 'wrote "$text"';
      case _:
        // Nobody is faster than the next frame.
        await tester.pump();
        await tester.binding.handlePopRoute();
        return 'went back';
    }
  }

  static String _at(Offset o) => '${o.dx.round()}, ${o.dy.round()}';
}
