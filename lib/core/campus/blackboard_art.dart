import 'dart:math' as math;

import 'blackboards.dart';
import 'store.dart';

/// Section, course, heading and drawing of the boards of the example day. Two
/// of one course are its last class and the one before.
List<(String, String, String, List<BoardMark>)> exampleBoards() => [
  ('CS-2A', 'CS201', 'Stacks: last in, first out', _stack()),
  ('CS-2A', 'CS201', 'Turning a list round', _list()),
  ('CS-2A', 'CS205', 'Four colours are enough', _colours()),
  ('CS-2A', 'MA202', 'Bayes, drawn as a tree', _bayes()),
  ('CS-2A', 'CS203', 'Five stages, one tick each', _pipeline()),
  ('CS-2A', 'HS204', 'What a thali should cost', _thali()),
  ('CS-4A', 'CS401', 'Take what ends first', _greedy()),
];

const _white = ChalkColor.white,
    _yellow = ChalkColor.yellow,
    _pink = ChalkColor.pink,
    _blue = ChalkColor.blue;

typedef _At = (num, num);

/// Collects the marks of a drawing. Its lines are a little shaky, as if drawn
/// by hand, but the same for the same seed.
class _Hand {
  _Hand(int seed) : _dice = Dice(seed);
  final Dice _dice;
  final marks = <BoardMark>[];

  int _near(num v) => v.round() + _dice.between(-3, 3);

  void line(ChalkColor c, List<_At> through) {
    final p = <int>[];
    for (var i = 0; i + 1 < through.length; i++) {
      final (ax, ay) = through[i];
      final (bx, by) = through[i + 1];
      final n = math.max(1, (math.sqrt(math.pow(bx - ax, 2) + math.pow(by - ay, 2)) / 70).round());
      for (var k = i == 0 ? 0 : 1; k <= n; k++) {
        p
          ..add(_near(ax + (bx - ax) * k / n))
          ..add(_near(ay + (by - ay) * k / n));
      }
    }
    marks.add(BoardLine(c, p));
  }

  /// A curve from [a] to [b] that is [by] away from the straight line at most.
  void bow(ChalkColor c, _At a, _At b, num by, {bool arrow = false}) {
    final (ax, ay) = a;
    final (bx, by2) = b;
    final d = math.sqrt(math.pow(bx - ax, 2) + math.pow(by2 - ay, 2));
    final mx = (ax + bx) / 2 + (by2 - ay) / d * by * 2,
        my = (ay + by2) / 2 - (bx - ax) / d * by * 2;
    final p = <int>[];
    for (var k = 0; k <= 9; k++) {
      final t = k / 9, u = 1 - t;
      p
        ..add(_near(ax * u * u + mx * 2 * u * t + bx * t * t))
        ..add(_near(ay * u * u + my * 2 * u * t + by2 * t * t));
    }
    marks.add(BoardLine(c, p));
    if (arrow) _head(c, (mx, my), b);
  }

  void arrow(ChalkColor c, _At a, _At b) {
    line(c, [a, b]);
    _head(c, a, b);
  }

  void _head(ChalkColor c, _At from, _At tip) {
    final (x, y) = tip;
    final a = math.atan2(y - from.$2, x - from.$1);
    _At back(double turn) => (x - 38 * math.cos(a + turn), y - 38 * math.sin(a + turn));
    line(c, [back(.5), tip, back(-.5)]);
  }

  void box(ChalkColor c, num x, num y, num w, num h) =>
      line(c, [(x, y), (x + w, y), (x + w, y + h), (x, y + h), (x, y - 4)]);

  /// A circle whose end runs a little past its beginning, as in handwriting.
  void ring(ChalkColor c, num x, num y, num r) {
    final p = <int>[];
    for (var k = 0; k <= 17; k++) {
      final a = -1.9 + k / 16 * math.pi * 2;
      p
        ..add(_near(x + r * math.cos(a)))
        ..add(_near(y + r * .96 * math.sin(a)));
    }
    marks.add(BoardLine(c, p));
  }

  void word(ChalkColor c, String text, num x, num y, [int size = 62]) =>
      marks.add(BoardWord(c, text, x.round(), y.round(), size));
}

List<BoardMark> _stack() {
  final h = _Hand(5)..line(_white, [(330, 190), (330, 700), (640, 700), (640, 190)]);
  for (final (c, letter, y) in const [(_white, 'A', 588), (_blue, 'B', 478), (_yellow, 'C', 368)]) {
    h
      ..box(c, 356, y, 258, 88)
      ..word(c, letter, 485, y + 46);
  }
  h
    ..bow(_pink, (190, 150), (430, 322), 70, arrow: true)
    ..word(_pink, 'push', 106, 150)
    ..bow(_pink, (552, 322), (800, 146), 70, arrow: true)
    ..word(_pink, 'pop', 882, 142)
    ..arrow(_yellow, (790, 412), (672, 412))
    ..word(_yellow, 'top', 854, 412)
    ..word(_white, 'one step each', 826, 640, 54)
    ..line(_white, [(690, 684), (962, 680)]);
  return h.marks;
}

List<BoardMark> _list() {
  final h = _Hand(9)..word(_white, 'before', 118, 118, 54);
  for (final (row, c, words) in const [
    (200, _white, ['3', '7', '1', '9']),
    (536, _yellow, ['3', '7', '1', '9']),
  ]) {
    for (var i = 0; i < 4; i++) {
      final x = 70 + 232.0 * i;
      h
        ..box(c, x, row, 146, 106)
        ..word(c, words[i], x + 73, row + 55, 68);
      if (i == 3) continue;
      row == 200
          ? h.arrow(_white, (x + 152, row + 53), (x + 226, row + 53))
          : h.arrow(_yellow, (x + 226, row + 53), (x + 152, row + 53));
    }
  }
  h
    ..word(_yellow, 'after', 104, 456, 54)
    ..bow(_pink, (420, 330), (420, 518), -34, arrow: true)
    ..word(_pink, 'three hands, one walk', 726, 424, 54)
    ..word(_white, 'the last one leads now', 640, 730, 54);
  return h.marks;
}

List<BoardMark> _colours() {
  final h = _Hand(13);
  const at = <(num, num, ChalkColor)>[
    (210, 210, _yellow),
    (500, 130, _blue),
    (800, 240, _pink),
    (300, 510, _pink),
    (560, 390, _white),
    (830, 570, _blue),
    (520, 670, _yellow),
  ];
  const edges = [
    (0, 1),
    (1, 2),
    (0, 3),
    (0, 4),
    (1, 4),
    (2, 4),
    (3, 4),
    (3, 6),
    (4, 6),
    (4, 5),
    (2, 5),
    (5, 6),
  ];
  for (final (a, b) in edges) {
    final (ax, ay, _) = at[a];
    final (bx, by, _) = at[b];
    final d = math.sqrt(math.pow(bx - ax, 2) + math.pow(by - ay, 2));
    final ux = (bx - ax) / d * 66, uy = (by - ay) / d * 66;
    h.line(_white, [(ax + ux, ay + uy), (bx - ux, by - uy)]);
  }
  for (final (x, y, c) in at) {
    h
      ..ring(c, x, y, 54)
      ..word(c, '${const {_white: 1, _yellow: 2, _pink: 3, _blue: 4}[c]}', x, y + 2, 60);
  }
  return (h..word(_white, 'no two neighbours alike', 520, 774, 52)).marks;
}

List<BoardMark> _bayes() {
  final h = _Hand(21)
    ..line(_yellow, [(90, 410), (370, 220)])
    ..word(_yellow, 'ill .01', 176, 268, 56)
    ..line(_white, [(90, 410), (370, 610)])
    ..word(_white, 'well .99', 158, 560, 56);
  for (final (y, up, down) in const [(220, '+ .90', '− .10'), (610, '+ .05', '− .95')]) {
    final c = y == 220 ? _yellow : _white;
    h
      ..line(c, [(390, y), (640, y - 92)])
      ..word(c, up, 736, y - 96, 56)
      ..line(_white, [(390, y), (640, y + 92)])
      ..word(_white, down, 736, y + 96, 56);
  }
  h
    ..ring(_yellow, 736, 124, 92)
    ..ring(_pink, 736, 514, 92)
    ..word(_pink, 'if it says +, only', 236, 694, 48)
    ..word(_pink, '15% are ill', 236, 752, 62)
    ..line(_pink, [(96, 792), (376, 788)]);
  return h.marks;
}

List<BoardMark> _pipeline() {
  final h = _Hand(34);
  for (var t = 0; t < 7; t++) {
    h.word(_white, '${t + 1}', 246 + 108 * t, 112, 48);
  }
  h.line(_white, [(186, 152), (950, 150)]);
  for (final (r, (name, c)) in const [
    ('load', _yellow),
    ('add', _white),
    ('store', _blue),
  ].indexed) {
    final y = 196.0 + 142 * r;
    h.word(c, name, 98, y + 48, 54);
    for (var i = 0; i < 5; i++) {
      final x = 196.0 + 108 * (i + r);
      h
        ..box(c, x, y, 98, 98)
        ..word(c, 'FDXMW'[i], x + 49, y + 51, 58);
    }
  }
  h
    ..ring(_pink, 568, 246, 74)
    ..bow(_pink, (560, 322), (470, 420), 26, arrow: true)
    ..word(_pink, 'add needs this first', 340, 690, 56)
    ..word(_pink, 'so it waits a tick', 330, 758, 56);
  return h.marks;
}

List<BoardMark> _thali() {
  final h = _Hand(55)
    ..arrow(_white, (170, 690), (170, 90))
    ..arrow(_white, (170, 690), (930, 690))
    ..word(_white, 'price', 86, 128, 52)
    ..word(_white, 'thalis a day', 800, 752, 52)
    ..bow(_yellow, (240, 610), (860, 170), 46)
    ..word(_yellow, 'cook', 896, 118, 58)
    ..bow(_blue, (240, 170), (860, 610), 46)
    ..word(_blue, 'eat', 912, 610, 58);
  for (var k = 0; k < 5; k++) {
    h.line(_pink, [(190 + 66 * k, 392), (222 + 66 * k, 392)]);
  }
  for (var k = 0; k < 5; k++) {
    h.line(_pink, [(527, 412 + 58 * k), (527, 440 + 58 * k)]);
  }
  h
    ..ring(_pink, 527, 392, 36)
    ..word(_pink, '₹85', 92, 392, 66)
    ..word(_pink, '46', 527, 752, 66);
  return h.marks;
}

List<BoardMark> _greedy() {
  final h = _Hand(89)
    ..arrow(_white, (80, 700), (930, 700))
    ..word(_white, 'time', 890, 752, 52);
  for (final (x, w, y, c) in const [
    (110, 210, 150, _yellow),
    (180, 330, 240, _white),
    (90, 520, 330, _white),
    (350, 200, 420, _yellow),
    (470, 330, 510, _white),
    (590, 230, 600, _yellow),
  ]) {
    h
      ..line(c, [(x, y), (x + w, y)])
      ..line(c, [(x, y - 24), (x, y + 24)])
      ..line(c, [(x + w, y - 24), (x + w, y + 24)]);
    if (c == _yellow) {
      h.line(_yellow, [(x + w + 26, y - 4), (x + w + 44, y + 18), (x + w + 84, y - 34)]);
    }
  }
  return (h
        ..word(_pink, 'why is it best?', 786, 176, 56)
        ..word(_pink, 'swap and see', 786, 242, 56))
      .marks;
}
