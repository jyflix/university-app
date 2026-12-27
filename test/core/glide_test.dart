import 'dart:math' as math;

import 'package:campus/core/core.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shots.dart';

const _tall = 60.0;
const _frame = Duration(milliseconds: 16);

/// Shows a list with a row for every letter in [parts]: [_tall] high for a small
/// letter, twice as high for a capital. A longer string is one part of the page:
/// its first letter is the key of the part, the others are the rows in it.
Future<void> _show(
  WidgetTester tester,
  List<String> parts, {
  double wide = 400,
  double letters = 1,
  bool calm = false,
  ScrollController? scroll,
}) => tester.pumpWidget(
  Directionality(
    textDirection: TextDirection.ltr,
    child: MediaQuery(
      data: MediaQueryData(
        size: Size(wide, 600),
        textScaler: TextScaler.linear(letters),
        disableAnimations: calm,
      ),
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: wide,
          height: 600,
          child: CustomScrollView(
            controller: scroll,
            slivers: [
              GlideList(
                children: [
                  for (final part in parts)
                    if (part.length == 1)
                      _Row(part, key: ValueKey(part.toLowerCase()))
                    else
                      Column(
                        key: ValueKey(part[0]),
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final name in part.substring(1).split(''))
                            Glide(key: ValueKey(name), child: _Row(name)),
                        ],
                      ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  ),
);

class _Row extends StatelessWidget {
  const _Row(this.name, {super.key});
  final String name;

  /// The words are 20 high, and more with larger letters.
  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: (name == name.toLowerCase() ? 1 : 2) * _tall - 20),
    child: Text(name.toLowerCase(), style: const TextStyle(fontSize: 20, height: 1)),
  );
}

double _top(WidgetTester tester, String name) => tester.getTopLeft(find.text(name)).dy;

/// The upper and lower edge of everything that is coming or going, or with
/// [grown] of everything that is growing. `Glide` clips these, and leaves 24
/// pixels at the side for shadows: that is how the clips are found.
List<(double, double)> _passing(WidgetTester tester, {bool grown = false}) => [
  for (final open in tester.layers.whereType<ClipRectLayer>())
    if (open.clipRect!.left == -24 && (open.firstChild is OpacityLayer) != grown)
      (_down(open) + open.clipRect!.top + 24, _down(open) + open.clipRect!.bottom),
];

/// How far down the screen a layer begins.
double _down(Layer layer) => switch (layer.parent) {
  null => 0,
  final OffsetLayer up => up.offset.dy + _down(up),
  final up => _down(up),
};

/// `GlideList` and `Glide`: when a row comes, goes or grows, the others move to
/// their new places without a jump.
void main() {
  setUpAll(loadFonts);

  testWidgets('the others close over a row that goes', (tester) async {
    await _show(tester, ['a', 'b', 'c', 'd']);
    await _show(tester, ['a', 'c', 'd']);
    expect(_passing(tester), [(_tall, 2 * _tall + 12)], reason: 'nobody sees a hole');
    expect(_top(tester, 'c'), 2 * _tall);
    for (var last = 2 * _tall, i = 0; i < 24; i++) {
      await tester.pump(_frame);
      final top = _top(tester, 'c');
      expect(top, lessThanOrEqualTo(last));
      expect(_top(tester, 'd') - top, moreOrLessEquals(_tall));
      for (final (_, bottom) in _passing(tester)) {
        expect(bottom, lessThanOrEqualTo(top + 12.01));
      }
      last = top;
    }
    expect(_top(tester, 'c'), _tall);
    expect(_top(tester, 'a'), 0);
    expect(_passing(tester), isEmpty);
    expect(tester.binding.hasScheduledFrame, isFalse, reason: 'nothing runs once all lie still');
  });

  testWidgets('a row that comes opens its room', (tester) async {
    await _show(tester, ['a', 'c']);
    await _show(tester, ['a', 'b', 'c']);
    expect(_top(tester, 'c'), _tall);
    var seen = false;
    for (var i = 0; i < 24; i++) {
      await tester.pump(_frame);
      for (final (_, bottom) in _passing(tester)) {
        seen = true;
        expect(bottom, lessThanOrEqualTo(_top(tester, 'c') + 12.01));
      }
    }
    expect(seen, isTrue);
    expect([for (final name in 'abc'.split('')) _top(tester, name)], [0, _tall, 2 * _tall]);
    expect(_passing(tester), isEmpty);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  for (final (what, before, after, passing) in [
    ('several at once', ['a', 'b', 'c', 'd', 'e'], ['a', 'x', 'y', 'd', 'z', 'e'], 5),
    ('one in the place of another', ['a', 'b', 'c'], ['a', 'x', 'c'], 2),
    ('rows on one part of the page', ['a', '1bcd', 'e'], ['a', '1bxd', 'e'], 2),
    ('the end of a part, and a part after it', ['a', '1bc', 'd'], ['a', '1b', 'x', 'd'], 2),
    ('a longer part, and none after it', ['a', '1bc', 'd', 'e'], ['a', '1bcx', 'e'], 2),
    (
      'one that changes its place among the others',
      ['a', 'b', 'c', 'd', 'e'],
      ['a', 'd', 'b', 'c', 'e'],
      2,
    ),
    (
      'rows from below the edge of the screen',
      'abcdefghijklmnopq'.split(''),
      'afghijklmnopq'.split(''),
      4,
    ),
  ]) {
    testWidgets('nothing lies over anything else on the way: $what', (tester) async {
      await _show(tester, before);
      await tester.pump(_frame);
      await _show(tester, after);
      final kept = {...before.join().split('')}.intersection({...after.join().split('')})
        ..removeWhere(
          (name) =>
              find.text(name).evaluate().isEmpty ||
              what.startsWith('one that changes') && name == 'd',
        );
      var most = 0;
      for (var i = 0; i < 24; i++) {
        most = math.max(most, _passing(tester).length);
        final all = [
          for (final name in kept) (_top(tester, name), _top(tester, name) + 20),
          ..._passing(tester),
        ]..sort((a, b) => a.$1.compareTo(b.$1));
        for (var k = 1; k < all.length; k++) {
          expect(all[k].$1, greaterThanOrEqualTo(all[k - 1].$2 - 12.5), reason: 'frame $i: $all');
        }
        await tester.pump(_frame);
      }
      expect(most, passing, reason: 'all that come and go are seen');
    });
  }

  testWidgets('something that grows is uncovered', (tester) async {
    await _show(tester, ['a', 'b', 'c']);
    await tester.pump(_frame);
    await _show(tester, ['a', 'B', 'c']);
    var frames = 0;
    for (var i = 0; i < 24; i++) {
      final c = _top(tester, 'c');
      for (final (top, bottom) in _passing(tester, grown: true)) {
        frames++;
        expect(top, _tall);
        expect(bottom, lessThanOrEqualTo(c + 12.01));
        expect(bottom, greaterThanOrEqualTo(c - .01), reason: 'and there is no gap');
      }
      await tester.pump(_frame);
    }
    expect(frames, greaterThan(15));
    expect(_top(tester, 'c'), 3 * _tall);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('a second change on the way lets nothing jump', (tester) async {
    await _show(tester, ['a', 'b', 'c', 'd', 'e']);
    await _show(tester, ['a', 'c', 'd', 'e']);
    var last = _top(tester, 'e');
    for (var i = 0; i < 40; i++) {
      i == 6 ? await _show(tester, ['a', 'd', 'e']) : await tester.pump(_frame);
      final top = _top(tester, 'e');
      expect((top - last).abs(), lessThan(24), reason: 'frame $i');
      last = top;
    }
    expect(last, 2 * _tall);
  });

  testWidgets('a page that turns, larger letters and a finger move nothing', (tester) async {
    Future<void> still(String what) async {
      final now = [for (final name in 'abc'.split('')) _top(tester, name)];
      await tester.pump(_frame);
      await tester.pump(_frame);
      expect([for (final name in 'abc'.split('')) _top(tester, name)], now, reason: what);
      expect(tester.binding.hasScheduledFrame, isFalse, reason: what);
    }

    await _show(tester, ['a', 'b', 'c']);
    await _show(tester, ['a', 'b', 'c'], letters: 2.4);
    expect(_top(tester, 'c'), greaterThan(2 * _tall + 16));
    await still('larger letters');
    await _show(tester, ['a', 'b', 'c'], letters: 1, wide: 700);
    expect(_top(tester, 'c'), 2 * _tall);
    await still('turned');
  });

  testWidgets('a page scrolls to where something will be, not to where it is on its way', (
    tester,
  ) async {
    final scroll = PageScroll(), names = 'abcdefghijklmnopqrstuvwxyz'.split('');
    addTearDown(scroll.dispose);
    await _show(tester, names, scroll: scroll);
    await tester.pump(_frame);
    await _show(tester, names.sublist(4), scroll: scroll);
    expect(_top(tester, 'f'), 5 * _tall, reason: 'it has only begun to move');
    await Scrollable.ensureVisible(tester.element(find.text('f')));
    expect(scroll.offset, _tall);
  });

  testWidgets('without motion everything is in its place at once', (tester) async {
    await _show(tester, ['a', 'b', 'c'], calm: true);
    await _show(tester, ['a', 'c', 'd'], calm: true);
    expect([for (final name in 'acd'.split('')) _top(tester, name)], [0, _tall, 2 * _tall]);
    expect(_passing(tester), isEmpty);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('what was scrolled away is not seen going', (tester) async {
    await _show(tester, [for (var i = 0; i < 26; i++) String.fromCharCode(97 + i)]);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
    for (var i = 0; i < 12; i++) {
      await tester.pump(_frame);
      expect(_passing(tester), isEmpty);
    }
  });

  group('what is taken somewhere else', () {
    final row = GlobalKey(), scroll = PageScroll();
    Future<void> put(WidgetTester tester, int? part) => tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: const MediaQueryData(),
          child: CustomScrollView(
            controller: scroll,
            slivers: [
              GlideList(
                children: [
                  for (var i = 0; i < 2; i++)
                    Column(
                      children: [
                        if (part == i) Glide(key: row, child: const _Row('a')),
                        const _Row('b'),
                      ],
                    ),
                  const SizedBox(height: 700),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    testWidgets('leaves nothing behind', (tester) async {
      await put(tester, 0);
      await put(tester, 1);
      expect(_passing(tester), isEmpty);
    });

    testWidgets('may go from there before anybody has seen it', (tester) async {
      await put(tester, 0);
      scroll.jumpTo(200);
      await tester.pump(_frame);
      await put(tester, 1);
      await put(tester, null);
      expect(tester.takeException(), isNull);
      expect(_passing(tester), isEmpty);
    });
  });
}
