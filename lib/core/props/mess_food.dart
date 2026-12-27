import 'dart:math' as math;

import '../core.dart';

/// Draws one thing the hostel mess serves, by its name. [r] is half its width.
/// A name that is not in the list becomes a bowl of curry.
void paintMessFood(Canvas canvas, String name, Offset at, double r) {
  final words = name.toLowerCase();
  final (_, draw) = _foods.firstWhere(
    (f) => f.$1.any(words.contains),
    orElse: () => (const [], _curry(const Color(0xFFD9822B))),
  );
  canvas
    ..save()
    ..translate(at.dx, at.dy)
    ..scale(r / 50);
  draw(FoodBrush(canvas));
  canvas.restore();
}

/// Whether a food is rice, bread or noodles. These come first on the tray.
bool isStaple(String name) => const [
  'rice',
  'phulka',
  'pulao',
  'biryani',
  'bhature',
  'puri',
  'khichdi',
  'noodles',
  'paratha',
  'kulche',
].any(name.toLowerCase().contains);

typedef _Draw = void Function(FoodBrush b);

/// Words to look for in the name, and how to draw that food. The first line with
/// a word that fits wins, so the special ones come first.
final _foods = <(List<String>, _Draw)>[
  (const ['masala dosa'], _dish('dosa')),
  (const ['aloo paratha'], _dish('paratha')),
  (const ['vada pav'], _dish('vadapav')),
  (const ['samosa'], _dish('samosa')),
  (const ['lassi'], _dish('lassi')),
  (const ['coffee'], _dish('coffee')),
  (const ['gulab jamun'], _dish('jamun')),
  (const ['idli'], _idlis),
  (
    const ['biryani'],
    _rice(
      const Color(0xFFF2B642),
      const [Color(0xFFFFE7A6), Color(0xFFE08A2A), Color(0xFFFFF6E0)],
      const [FoodBrush.leaf, Color(0xFF9A4A1E)],
    ),
  ),
  (
    const ['lemon rice'],
    _rice(
      const Color(0xFFF7D44E),
      const [Color(0xFFFFEE9E), Color(0xFFF1C22F)],
      const [Color(0xFF4A2F1B), FoodBrush.chilli],
    ),
  ),
  (
    const ['tawa pulao'],
    _rice(
      const Color(0xFFE8813A),
      const [Color(0xFFFFC07A), Color(0xFFD8602A)],
      const [FoodBrush.leaf, Color(0xFFFFE07A)],
    ),
  ),
  (
    const ['pulao'],
    _rice(
      const Color(0xFFF3E3B4),
      const [Color(0xFFFFFAEA), Color(0xFFE7CE8D)],
      const [Color(0xFF6DB44A), Color(0xFFE8793A)],
    ),
  ),
  (
    const ['jeera rice'],
    _rice(
      const Color(0xFFF3EBDA),
      const [Color(0xFFFFFDF6), Color(0xFFE6DAC0)],
      const [Color(0xFF6B4423)],
    ),
  ),
  (
    const ['rice'],
    _rice(const Color(0xFFF1ECE3), const [Color(0xFFFFFFFF), Color(0xFFE2DACB)], const []),
  ),
  (const ['tea', 'chai'], _dish('chai')),
  (
    const ['khichdi'],
    _rice(
      const Color(0xFFEFC95A),
      const [Color(0xFFF9E29A), Color(0xFFDFAE3A)],
      const [FoodBrush.leaf],
    ),
  ),
  (
    const ['poha'],
    _rice(
      const Color(0xFFF3C93A),
      const [Color(0xFFFFE98C), Color(0xFFE5AE1F)],
      const [FoodBrush.leaf, Color(0xFF9C5426)],
    ),
  ),
  (
    const ['upma'],
    _rice(
      const Color(0xFFF0DDAE),
      const [Color(0xFFFFF3D2), Color(0xFFDEC385)],
      const [FoodBrush.leaf, Color(0xFFE8793A)],
    ),
  ),
  (const ['noodles'], _noodles),
  (const ['phulka'], _breads(3, const Color(0xFFEBCB92))),
  (const ['bhature', 'puri'], _breads(2, const Color(0xFFE9A94A))),
  (const ['kulche'], _kulche),
  (const ['papad'], _papad),
  (const ['egg curry'], _eggCurry),
  (const ['egg'], _eggs),
  (const ['banana'], _banana),
  (const ['orange'], _orange),
  (const ['watermelon'], _watermelon),
  (const ['raita'], _curry(const Color(0xFFF7F2E8), const [FoodBrush.leaf, Color(0xFF8CC46A)])),
  (const ['curd'], _curry(const Color(0xFFFFFBF2))),
  (const ['chutney'], _curry(const Color(0xFFF2EEDC), const [Color(0xFF3B2A20), FoodBrush.chilli])),
  (const ['pickle'], _curry(const Color(0xFFC23A17), const [Color(0xFF7E9A2C), Color(0xFFE58A1F)])),
  (const ['kheer'], _curry(const Color(0xFFFFF1D6), const [Color(0xFFB87333), Color(0xFF7FA83A)])),
  (
    const ['custard'],
    _curry(const Color(0xFFFFDC7A), const [
      Color(0xFFD8301F),
      Color(0xFF7A9E35),
      Color(0xFFFFF4E2),
    ]),
  ),
  (const ['rasgulla'], _balls(const Color(0xFFEFE6D2), const Color(0xFFFFFDF6))),
  (const ['ice cream'], _balls(const Color(0xFFF4C9D4), const Color(0xFFFFE9B8))),
  (const ['jalebi'], _jalebi),
  (
    const ['brownie'],
    _slab(const Color(0xFF4A271A), const Color(0xFF6B3B27), const Color(0xFFE9C182)),
  ),
  (
    const ['meetha'],
    _slab(const Color(0xFFB5651F), const Color(0xFFE09B42), const Color(0xFFFFF4E2)),
  ),
  (const ['halwa'], _heap(const Color(0xFFE39A2D), const [Color(0xFFF6BE62), Color(0xFFB87333)])),
  (
    const ['kadhi'],
    _curry(const Color(0xFFF2C744), const [Color(0xFFB9701F), FoodBrush.chilli], 7),
  ),
  (const ['pakora', 'kachori'], _fritters),
  (const ['salad', 'onion'], _salad),
  (
    const ['aloo jeera', 'aloo sabzi'],
    _heap(const Color(0xFFE6B13C), const [Color(0xFFFFDE82), Color(0xFFF2C95A), FoodBrush.leaf]),
  ),
  (
    const ['bhindi', 'beans'],
    _heap(const Color(0xFF4F8F3A), const [Color(0xFF7DBB4E), Color(0xFF3B7630), Color(0xFFFFF4E2)]),
  ),
  (
    const ['cabbage'],
    _heap(const Color(0xFFD9D98A), const [Color(0xFFF4F1BE), Color(0xFFA9C368), Color(0xFFE8793A)]),
  ),
  (
    const ['corn', 'bhel'],
    _heap(const Color(0xFFF1C132), const [Color(0xFFFFE27A), FoodBrush.onion, FoodBrush.leaf]),
  ),
  (
    const ['manchurian'],
    _curry(const Color(0xFF8E2C16), const [Color(0xFFC4532A), FoodBrush.leaf], 9),
  ),
  (const ['rajma'], _curry(const Color(0xFFA8391C), const [Color(0xFF7A2314), FoodBrush.leaf], 6)),
  (const ['chole'], _curry(const Color(0xFFB5651F), const [Color(0xFFE9B867), FoodBrush.leaf], 6)),
  (const ['dal makhani'], _curry(const Color(0xFF6E2F1C), const [Color(0xFFFFF1DC)])),
  (const ['dal'], _curry(const Color(0xFFF0B62E), const [FoodBrush.chilli, FoodBrush.leaf])),
  (
    const ['bhaji', 'sambar'],
    _curry(const Color(0xFFD95F1F), const [FoodBrush.leaf, Color(0xFFFFE07A)]),
  ),
  (
    const ['mixed veg'],
    _curry(const Color(0xFFD98A2B), const [
      Color(0xFF6DB44A),
      Color(0xFFE8602A),
      Color(0xFFFFF4E2),
    ], 6),
  ),
  (const ['salan'], _curry(const Color(0xFFB98A45), const [Color(0xFF5C9A3D)], 6)),
  (const ['soup'], _curry(const Color(0xFFE2713A), const [FoodBrush.leaf])),
  (const ['fish'], _curry(const Color(0xFFE08426), const [Color(0xFFFFE9C9), FoodBrush.leaf], 9)),
  (
    const ['chicken'],
    _curry(const Color(0xFFC65320), const [Color(0xFF9A3B16), FoodBrush.leaf], 9),
  ),
];

_Draw _dish(String id) =>
    (b) => paintDish(b.canvas, id, Offset.zero, 50);

/// A bowl of something with a sauce, and [bits] of [size] in it.
_Draw _curry(Color sauce, [List<Color> bits = const [], double size = 3.6]) => (b) {
  b.bowl(0, 0, 45, sauce);
  if (bits.isEmpty) return;
  b.scatter(
    sauce.hashCode % 89,
    size > 5 ? 9 : 13,
    1,
    2,
    26,
    (x, y, turn, i) => b.oval(bits[i % bits.length], x, y, size * 2.4, size * 1.6, turn),
  );
};

_Draw _rice(Color base, List<Color> grains, List<Color> bits) => (b) {
  b.oval(const Color(0x331C1030), 1, 7, 92, 76);
  b.oval(Color.lerp(base, const Color(0xFF7A4A1E), .28)!, 0, 3, 92, 76);
  b.oval(base, 0, 0, 90, 74);
  b.oval(Color.lerp(base, const Color(0xFFFFFFFF), .3)!, -8, -8, 58, 42);
  b.grains(7, 66, 0, 0, 37, grains, size: 1.25);
  if (bits.isNotEmpty) {
    b.scatter(
      4,
      14,
      0,
      0,
      33,
      (x, y, turn, i) => b.oval(bits[i % bits.length], x, y, 6.5, 3.4, turn),
    );
  }
};

/// Something dry in a loose pile.
_Draw _heap(Color base, List<Color> bits) => (b) {
  b.oval(const Color(0x331C1030), 1, 6, 82, 68);
  b.oval(Color.lerp(base, const Color(0xFF3A1E10), .3)!, 0, 2, 80, 66);
  b.oval(base, 0, 0, 77, 62);
  b.scatter(
    11,
    26,
    0,
    -1,
    33,
    (x, y, turn, i) => b.box(bits[i % bits.length], x, y, 13, 7, turn: turn),
  );
};

_Draw _breads(int n, Color base) => (b) {
  for (var i = 0; i < n; i++) {
    b.bread(-6 + i * (12 / (n - 1)), 7 - i * (14 / (n - 1)), 40, base: base, seed: i + 2);
  }
};

_Draw _balls(Color syrup, Color ball) => (b) {
  b.bowl(0, 0, 45, syrup);
  for (final (x, y) in const [(-12.0, -8.0), (13.0, -4.0), (-1.0, 14.0)]) {
    b.dot(const Color(0x33402010), x + 1, y + 3, 14);
    b.dot(ball, x, y, 14);
    b.dot(const Color(0xCCFFFFFF), x - 4, y - 5, 3.4);
  }
};

_Draw _slab(Color side, Color top, Color bits) =>
    (b) => b.at(0, 0, -.18, () {
      b.box(const Color(0x331C1030), 2, 8, 70, 52, r: 6);
      b.box(side, 0, 5, 70, 52, r: 6);
      b.box(top, 0, -3, 70, 48, r: 6);
      b.scatter(9, 9, 0, -3, 22, (x, y, turn, i) => b.oval(bits, x * 1.2, y, 7, 4, turn));
    });

void _kulche(FoodBrush b) {
  b.bread(-14, -8, 32, base: const Color(0xFFF1DDB2), seed: 3);
  b.bowl(14, 12, 30, const Color(0xFFB5651F));
  b.scatter(
    6,
    9,
    14,
    13,
    18,
    (x, y, turn, i) =>
        b.oval(i % 3 == 0 ? FoodBrush.leaf : const Color(0xFFE9B867), x, y, 9, 7, turn),
  );
}

void _idlis(FoodBrush b) {
  for (final (x, y) in const [(-15.0, -12.0), (17.0, -5.0), (-3.0, 17.0)]) {
    b.dot(const Color(0x331C1030), x + 1, y + 4, 23);
    b.dot(const Color(0xFFDCD3C2), x, y + 1.5, 23);
    b.dot(const Color(0xFFFFFCF4), x - .8, y - 1, 21);
    b.scatter(
      x.toInt() + 40,
      7,
      x,
      y,
      14,
      (x, y, _, _) => b.dot(const Color(0xFFE9E1D0), x, y, 1.4),
    );
  }
}

void _noodles(FoodBrush b) {
  b.oval(const Color(0x331C1030), 1, 7, 90, 76);
  b.oval(const Color(0xFFB86A22), 0, 2, 90, 74);
  for (var i = 0; i < 13; i++) {
    b.arc(
      i.isEven ? const Color(0xFFF2B95A) : const Color(0xFFDB923A),
      4,
      math.sin(i * 2.4) * 17,
      math.cos(i * 1.7) * 12,
      14 + i % 4 * 4,
      i * 1.1,
      3.6,
    );
  }
  b.scatter(
    8,
    13,
    0,
    0,
    32,
    (x, y, turn, i) => b.box(
      const [FoodBrush.leaf, Color(0xFFE8602A), Color(0xFFFFF4E2)][i % 3],
      x,
      y,
      10,
      3,
      r: 1.5,
      turn: turn,
    ),
  );
}

void _papad(FoodBrush b) {
  b.dot(const Color(0x331C1030), 1, 4, 41);
  b.dot(const Color(0xFFD99A3C), 0, 0, 41);
  b.dot(const Color(0xFFF5C76E), -1, -1.5, 39);
  b.scatter(
    3,
    24,
    0,
    0,
    35,
    (x, y, turn, i) => i % 3 == 0
        ? b.dot(const Color(0xFFFFE3A6), x, y, 4.4)
        : b.oval(const Color(0xFF4A2F1B), x, y, 3.4, 1.8, turn),
  );
}

void _egg(FoodBrush b, double x, double y, double turn) => b.at(x, y, turn, () {
  b.oval(const Color(0x331C1030), 1, 4, 40, 30);
  b.oval(const Color(0xFFFFFDF7), 0, 0, 40, 30);
  b.dot(const Color(0xFFF39A1E), 1, 0, 9.5);
  b.dot(const Color(0xFFFFC04A), 0, -1.5, 6.5);
});

void _eggs(FoodBrush b) {
  _egg(b, -14, -14, -.5);
  _egg(b, 13, 14, .3);
}

void _eggCurry(FoodBrush b) {
  _curry(const Color(0xFFC2571E), const [FoodBrush.leaf])(b);
  _egg(b, -9, -9, -.5);
  _egg(b, 10, 12, .4);
}

void _banana(FoodBrush b) {
  final skin = Path()
    ..moveTo(-40, -12)
    ..cubicTo(-28, 18, 14, 26, 40, -6)
    ..cubicTo(44, -12, 38, -18, 33, -12)
    ..cubicTo(14, 4, -14, 0, -30, -18)
    ..cubicTo(-35, -24, -43, -20, -40, -12)
    ..close();
  b.shape(const Color(0x331C1030), skin.shift(const Offset(2, 9)));
  b.shape(const Color(0xFFD8991C), skin.shift(const Offset(0, 4)));
  b.shape(const Color(0xFFFBD13B), skin);
  b.dot(const Color(0xFF6B4423), 38, -12, 4);
  b.dot(const Color(0xFF6B4423), -37, -17, 3.4);
}

void _orange(FoodBrush b) {
  b.dot(const Color(0x331C1030), 2, 6, 36);
  b.dot(const Color(0xFFE0761A), 0, 1, 36);
  b.dot(const Color(0xFFF8962B), -2, -2, 32);
  b.oval(const Color(0x88FFFFFF), -13, -15, 13, 7, -.7);
  b.oval(FoodBrush.leaf, 9, -30, 22, 10, -.5);
  b.dot(FoodBrush.leafDark, 0, -27, 3.4);
}

void _watermelon(FoodBrush b) => b.at(0, -12, .12, () {
  Path wedge(double r) => Path()
    ..moveTo(-r, 0)
    ..arcToPoint(Offset(r, 0), radius: Radius.circular(r), clockwise: false)
    ..close();
  b.shape(const Color(0x331C1030), wedge(43).shift(const Offset(2, 6)));
  b.shape(const Color(0xFF2F8A43), wedge(43));
  b.shape(const Color(0xFFE9F3D2), wedge(37));
  b.shape(const Color(0xFFEF4B4B), wedge(33));
  for (final (x, y) in const [(-18.0, 8.0), (-6.0, 19.0), (6.0, 8.0), (16.0, 15.0)]) {
    b.oval(const Color(0xFF3A1A1A), x, y, 3.6, 6);
  }
});

void _jalebi(FoodBrush b) {
  for (final (x, y) in const [(-13.0, -10.0), (13.0, 11.0)]) {
    for (final (color, wide) in const [
      (Color(0xFFC4620F), 8.0),
      (Color(0xFFFF9A24), 5.0),
      (Color(0xFFFFD07A), 1.4),
    ]) {
      b.ring(color, x, y, 22, wide);
      b.ring(color, x + 2, y, 12, wide);
      b.arc(color, wide, x, y, 4, 0, 4);
    }
  }
}

void _fritters(FoodBrush b) {
  for (final (i, (x, y)) in const [
    (-17.0, -13.0),
    (16.0, -14.0),
    (-14.0, 16.0),
    (17.0, 15.0),
  ].indexed) {
    b.dot(const Color(0x331C1030), x + 1, y + 4, 18);
    b.dot(const Color(0xFF9E5A1B), x, y, 18);
    b.dot(const Color(0xFFD98E33), x - 1.5, y - 2, 15);
    b.scatter(
      i + 3,
      6,
      x,
      y,
      12,
      (x, y, turn, n) =>
          b.oval(n.isEven ? const Color(0xFFF2BC63) : FoodBrush.leafDark, x, y, 6, 3, turn),
    );
  }
}

void _salad(FoodBrush b) {
  for (final (i, (x, y)) in const [
    (-17.0, -12.0),
    (12.0, -17.0),
    (-10.0, 16.0),
    (18.0, 12.0),
  ].indexed) {
    if (i.isEven) {
      b.dot(const Color(0xFF3F8F45), x, y, 17);
      b.dot(const Color(0xFFDDF0BE), x, y, 14.5);
      b.scatter(
        i + 2,
        6,
        x,
        y,
        7,
        (x, y, turn, _) => b.oval(const Color(0xFFB9D98A), x, y, 4, 2, turn),
      );
    } else {
      b.ring(FoodBrush.onion, x, y, 15, 4);
      b.ring(const Color(0xFFF0BCD4), x, y, 9, 3);
    }
  }
}
