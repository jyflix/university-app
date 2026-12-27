import 'dart:math' as math;

import '../core.dart';

/// Draws one dish from the canteen menu. [r] is half its width. A dish without a
/// drawing of its own gets a covered plate.
void paintDish(Canvas canvas, String id, Offset at, double r) {
  canvas
    ..save()
    ..translate(at.dx, at.dy)
    ..scale(r / 50);
  (_dishes[id] ?? _covered)(FoodBrush(canvas));
  canvas.restore();
}

const _dishes = <String, void Function(FoodBrush)>{
  'dosa': _dosa,
  'idli': _idli,
  'poha': _poha,
  'paratha': _paratha,
  'thali': _thali,
  'rajma': _rajma,
  'chole': _chole,
  'biryani': _biryani,
  'roll': _roll, //
  'bhurji': _bhurji,
  'samosa': _samosa,
  'vadapav': _vadapav,
  'noodles': _noodles,
  'chai': _chai,
  'coffee': _coffee,
  'lassi': _lassi,
  'soda': _soda,
  'jamun': _jamun,
};

void _dosa(FoodBrush b) {
  b.bananaLeaf();
  b.at(-3, 7, -.3, () {
    b.box(const Color(0x33174D28), 1, 4, 92, 23, r: 11);
    b.box(const Color(0xFFB86A22), 0, 1, 92, 23, r: 11);
    b.box(const Color(0xFFE59B3B), 0, -1, 90, 20, r: 10);
    b.box(const Color(0xFFF6BE62), -2, -5, 80, 8, r: 4);
    for (var i = 0; i < 9; i++) {
      final x = -38 + i * 9.3;
      b.stroke(
        const Color(0xFFC9782A),
        1.3,
        Path()
          ..moveTo(x, -8)
          ..quadraticBezierTo(x + 5, 0, x + 1, 8),
      );
      b.dot(const Color(0xFFB5651F), x + 4, i.isEven ? 3 : -2, 1.3);
    }
    b.oval(const Color(0xFF9A5418), 44, 0, 9, 19);
    b.oval(const Color(0xFFF4D06C), 44.5, 0, 5.5, 13);
  });
  b.bowl(-17, -19, 14.5, const Color(0xFFD9691F));
  b.coriander(3, 3, -17, -19, 7);
  b.bowl(14, -24, 11.5, const Color(0xFFF7F2E4));
  b.dot(FoodBrush.chilli, 12, -25, 1.6);
  b.dot(const Color(0xFF3B2A20), 16, -22, 1.2);
  b.bowl(33, 20, 10, const Color(0xFF6FB552));
}

void _idli(FoodBrush b) {
  b.bananaLeaf();
  for (final (x, y) in const [(-20.0, 7.0), (7.0, 17.0)]) {
    b.dot(const Color(0x33174D28), x + 1, y + 3, 17);
    b.dot(const Color(0xFFDCD3C2), x, y + 1, 17);
    b.dot(const Color(0xFFFFFCF4), x - .8, y - .8, 15.4);
    b.scatter(
      x.toInt() + 40,
      7,
      x,
      y,
      10,
      (x, y, _, _) => b.dot(const Color(0xFFE9E1D0), x, y, 1.1),
    );
  }
  b.dot(const Color(0xFF7C3E14), 28, -7, 15);
  b.dot(const Color(0xFFC27428), 27.3, -8, 13.6);
  b.arc(const Color(0xFFE8A24A), 3, 27.3, -8, 9.6, 3.3, 1.5);
  b.dot(const Color(0xFF3C9650), 28, -7, 4.6);
  b.scatter(
    5,
    8,
    27.3,
    -8,
    12.4,
    (x, y, _, i) => i > 2 ? b.dot(const Color(0xFF7C3E14), x, y, 1) : null,
  );
  b.bowl(-9, -23, 13, const Color(0xFFD9691F));
  b.coriander(4, 3, -9, -23, 6);
}

void _poha(FoodBrush b) {
  b.bowl(
    0,
    0,
    47,
    const Color(0xFFF2C230),
    rim: const Color(0xFF3F78C9),
    edge: const Color(0xFF2B5698),
  );
  b.grains(8, 46, 0, 1, 31, const [
    Color(0xFFFFE07A),
    Color(0xFFE3A91C),
    Color(0xFFFFEFAF),
  ], size: 1.35);
  b.scatter(3, 7, 2, 1, 24, (x, y, turn, _) {
    b.oval(const Color(0xFFA9602A), x, y, 7.5, 5.4, turn);
    b.oval(const Color(0xFFD08E4E), x - .8, y - .8, 4.4, 2.6, turn);
  });
  b.coriander(6, 8, -2, 0, 27);
  b.scatter(
    9,
    14,
    -8,
    -10,
    13,
    (x, y, turn, _) => b.box(const Color(0xFFE8901E), x, y, 7, 1.5, turn: turn, r: 1),
  );
  _lime(b, 23, 19, 9, .5);
}

void _lime(FoodBrush b, double x, double y, double r, double turn) => b.at(x, y, turn, () {
  final wedge = Path()
    ..addArc(Rect.fromCircle(center: Offset.zero, radius: r), 0, math.pi)
    ..close();
  b.shape(const Color(0xFF6BA82F), wedge);
  b.at(0, 0, 0, () {
    b.canvas.scale(.82);
    b.shape(const Color(0xFFDDF0A0), wedge);
  });
  for (var i = 1; i < 4; i++) {
    b.stroke(
      const Color(0xFFF6FCDD),
      1,
      Path()
        ..moveTo(0, .6)
        ..lineTo(math.cos(i * math.pi / 4) * r * .74, math.sin(i * math.pi / 4) * r * .74),
    );
  }
});

void _paratha(FoodBrush b) {
  b.plate();
  b.bread(5, 6, 31, base: const Color(0xFFDDA251), spot: const Color(0xFF9A5520), seed: 4);
  b.bread(-4, -3, 31, base: const Color(0xFFEDB866), spot: const Color(0xFF9F5A22), seed: 7);
  b.scatter(
    12,
    6,
    -4,
    -3,
    20,
    (x, y, turn, _) => b.oval(FoodBrush.leafDark.withValues(alpha: .7), x, y, 3.6, 1.8, turn),
  );
  b.oval(const Color(0xFFFFE9A0), -4, -2, 24, 17, .3);
  b.box(const Color(0xFFFFFBEA), -5, -4, 12, 10, r: 2, turn: .3);
  b.box(const Color(0xFFFFF0B8), -4, 0, 12, 3, r: 1.5, turn: .3);
  b.bowl(31, 24, 12, const Color(0xFFB7281A));
  b.dot(const Color(0xFFE8901E), 29, 23, 2.4);
  b.dot(const Color(0xFF7E9A2C), 33, 26, 2);
}

void _thali(FoodBrush b) {
  b.plate(49.5);
  b.bread(-11, 20, 18, seed: 3);
  b.bread(-15, 15, 18, seed: 5);
  // Rice, moulded in a bowl.
  b.dot(const Color(0xFFDAD2C4), 20.6, 20, 14.6);
  b.dot(const Color(0xFFFFFDF6), 20, 19, 13.8);
  b.grains(4, 22, 20, 19, 12, const [Color(0xFFE8E0D0), Color(0xFFFFFFFF)]);
  b.coriander(2, 2, 20, 18, 4);
  b.bowl(-30, -13, 12, const Color(0xFFF0B323));
  b.coriander(4, 3, -30, -13, 5);
  b.bowl(-7, -29, 12, const Color(0xFF5B9A3A));
  b.scatter(
    5,
    5,
    -7,
    -29,
    6,
    (x, y, turn, _) => b.box(const Color(0xFFF6F0DC), x, y, 4.4, 3.4, turn: turn, r: 1),
  );
  b.bowl(18, -26, 12, const Color(0xFFD9591C));
  b.scatter(6, 4, 18, -26, 5, (x, y, _, _) => b.dot(const Color(0xFFF2A23C), x, y, 2.4));
  b.bowl(36, -6, 10.5, const Color(0xFFF9E3AE));
  b.dot(const Color(0xFF8A3B16), 36, -6, 5);
  b.dot(const Color(0xFFB65C28), 35, -7, 2.4);
}

void _rajma(FoodBrush b) {
  b.plate();
  b.dot(const Color(0xFFDDD5C6), -9, 2, 30);
  b.dot(const Color(0xFFFFFDF6), -10, 0, 29);
  b.grains(14, 44, -10, 0, 27, const [
    Color(0xFFEAE3D4),
    Color(0xFFFFFFFF),
    Color(0xFFF3EDDF),
  ], size: 1.2);
  final curry = Path()
    ..moveTo(4, -30)
    ..cubicTo(30, -34, 41, -10, 36, 8)
    ..cubicTo(32, 28, 10, 37, -4, 30)
    ..cubicTo(-14, 24, 0, 14, -6, 3)
    ..cubicTo(-12, -8, -8, -26, 4, -30)
    ..close();
  b.shape(const Color(0xFF7E2415), curry);
  b.canvas
    ..save()
    ..translate(1, -1.4);
  b.canvas.scale(.95);
  b.shape(const Color(0xFFAE3A1E), curry);
  b.canvas.restore();
  b.scatter(6, 13, 14, 1, 22, (x, y, turn, _) {
    b.oval(const Color(0xFF6B1812), x, y + .8, 10, 6.4, turn);
    b.oval(const Color(0xFF982A1D), x, y, 9.4, 5.6, turn);
    b.oval(const Color(0xFFD67A5E), x - 1, y - 1, 3.6, 1.4, turn);
  });
  b.coriander(8, 5, 14, 0, 15);
  b.ring(FoodBrush.onion, -22, 18, 7, 2.2);
  b.ring(const Color(0xFFF0B9D2), -22, 18, 4, 1.4);
}

void _chole(FoodBrush b) {
  b.plate();
  for (final (x, y, r, s) in const [(-14.0, -12.0, 25.0, 3), (18.0, -16.0, 21.0, 8)]) {
    b.dot(const Color(0xFFA9642A), x + 1, y + 2, r);
    b.dot(const Color(0xFFE9AC52), x, y, r);
    b.dot(const Color(0xFFFAD48A), x - r * .22, y - r * .24, r * .6);
    b.scatter(
      s,
      6,
      x,
      y,
      r * .8,
      (x, y, turn, _) => b.oval(const Color(0xFFBF7A34).withValues(alpha: .7), x, y, 5, 3, turn),
    );
    b.oval(const Color(0xCCFFF6DD), x - r * .36, y - r * .44, r * .34, r * .18, -.6);
  }
  b.bowl(8, 20, 21, const Color(0xFF7A3516));
  b.scatter(5, 12, 8, 20, 13, (x, y, _, _) {
    b.dot(const Color(0xFF5B2610), x + .4, y + 1, 3.6);
    b.dot(const Color(0xFFD9A35B), x, y, 3.3);
    b.dot(const Color(0xFFF1CB8C), x - .9, y - 1, 1.2);
  });
  b.coriander(4, 4, 8, 20, 10);
  b.ring(FoodBrush.onion, -24, 21, 7.4, 2.4);
  b.ring(const Color(0xFFF0B9D2), -23, 22, 4.2, 1.5);
  b.oval(FoodBrush.leafDark, -31, 10, 14, 3.4, -.9);
}

void _biryani(FoodBrush b) {
  b.bowl(
    0,
    0,
    47,
    const Color(0xFFF0B24A),
    rim: const Color(0xFFC9743B),
    edge: const Color(0xFF8C4720),
  );
  for (final s in const [-1.0, 1.0]) {
    b.box(const Color(0xFF8C4720), s * 47, 0, 6, 17, r: 3);
  }
  b.grains(3, 72, 0, 1, 33, const [
    Color(0xFFFFF7E0),
    Color(0xFFF7C95C),
    Color(0xFFFFFFFF),
    Color(0xFFE88A2A),
  ], size: 1.3);
  for (final (x, y, turn) in const [(-12.0, -8.0, .5), (13.0, 7.0, -.7), (-6.0, 17.0, 2.6)]) {
    b.at(x, y, turn, () {
      b.box(const Color(0xFFF6EBDD), 14, 0, 14, 4, r: 2);
      b.dot(const Color(0xFFFFF7EC), 21, -1.6, 2.6);
      b.dot(const Color(0xFFFFF7EC), 21, 1.8, 2.6);
      b.oval(const Color(0xFF7C2E10), 0, 1.2, 24, 16);
      b.oval(const Color(0xFFB4501E), -.5, -.4, 22, 14);
      b.oval(const Color(0xFFDD8038), -3, -3, 10, 4);
    });
  }
  b.coriander(7, 7, 1, -1, 27);
  b.scatter(
    11,
    7,
    2,
    -12,
    16,
    (x, y, turn, _) => b.stroke(
      const Color(0xFF7A3516),
      1.6,
      Path()
        ..moveTo(x - 4, y)
        ..quadraticBezierTo(x, y - 4 + turn, x + 4, y + 1),
    ),
  );
}

void _roll(FoodBrush b) {
  b.plate();
  for (final (x, y) in const [(-10.0, -10.0), (8.0, 13.0)]) {
    b.at(x, y, -.55, () {
      b.box(const Color(0x331C1030), 2, 3, 66, 20, r: 9);
      b.box(const Color(0xFFC98B45), 1, 1, 64, 20, r: 9);
      b.box(const Color(0xFFF0C987), 0, -1, 64, 17, r: 8);
      b.scatter(
        5,
        7,
        8,
        -1,
        16,
        (x, y, turn, _) => b.oval(const Color(0xFFB9763A), x, y * .4, 4.6, 2.6, turn),
      );
      // The open end.
      b.oval(const Color(0xFFB06D2C), 31, 0, 10, 19);
      b.oval(const Color(0xFF6FB552), 31.5, 0, 7.4, 15);
      b.box(const Color(0xFFFFFBF0), 31, -3.6, 5, 5, r: 1);
      b.box(const Color(0xFFFFF3D8), 32.4, 2.6, 4.6, 5, r: 1);
      b.box(FoodBrush.onion, 30, 6, 5, 1.6, r: 1);
      // Paper around the other half.
      b.box(const Color(0xFFFFFFFF), -19, 0, 29, 21.5, r: 3);
      b.box(const Color(0xFFE0452A), -9, 0, 3, 21.5, r: 0);
      b.box(const Color(0xFFE0452A), -15, 0, 1.4, 21.5, r: 0);
    });
  }
  b.bowl(-27, 23, 10, const Color(0xFF5FAE4A));
}

void _pav(FoodBrush b, double x, double y, double w, [double turn = 0]) => b.at(x, y, turn, () {
  b.box(const Color(0xFF9C5519), .6, 1.6, w, w * .92, r: w * .3);
  b.box(const Color(0xFFD98C37), 0, 0, w, w * .9, r: w * .3);
  b.box(const Color(0xFFF0B25C), -w * .06, -w * .08, w * .7, w * .56, r: w * .22);
  b.oval(const Color(0x99FFF0CC), -w * .16, -w * .2, w * .3, w * .13, -.4);
});

void _bhurji(FoodBrush b) {
  b.plate();
  b.dot(const Color(0xFFD79A1C), -8, 3, 28);
  b.scatter(
    5,
    26,
    -8,
    2,
    25,
    (x, y, turn, i) => b.oval(
      const [Color(0xFFFFDC5E), Color(0xFFF7C53A), Color(0xFFFFE98F)][i % 3],
      x,
      y,
      13,
      9,
      turn,
    ),
  );
  b.scatter(
    9,
    9,
    -8,
    2,
    22,
    (x, y, turn, _) => b.box(FoodBrush.chilli, x, y, 4.4, 3.2, turn: turn, r: 1),
  );
  b.scatter(
    15,
    7,
    -8,
    2,
    20,
    (x, y, turn, _) => b.box(FoodBrush.onion, x, y, 5, 1.8, turn: turn, r: 1),
  );
  b.coriander(10, 8, -8, 2, 23);
  _pav(b, 25, -18, 25, .2);
  _pav(b, 27, 12, 25, -.12);
}

void _samosa(FoodBrush b) {
  b.plate();
  for (final (x, y, turn) in const [(12.0, -9.0, .5), (-13.0, 5.0, -.28)]) {
    b.at(x, y, turn, () {
      Path tri(double k) => Path()
        ..moveTo(0, -27 * k)
        ..quadraticBezierTo(4 * k, -26 * k, 25 * k, 13 * k)
        ..quadraticBezierTo(27 * k, 20 * k, 19 * k, 20 * k)
        ..lineTo(-19 * k, 20 * k)
        ..quadraticBezierTo(-27 * k, 20 * k, -25 * k, 13 * k)
        ..quadraticBezierTo(-4 * k, -26 * k, 0, -27 * k)
        ..close();
      b.shape(const Color(0x331C1030), tri(1).shift(const Offset(2, 4)));
      b.shape(const Color(0xFF9E5617), tri(1));
      b.shape(const Color(0xFFE09A3C), tri(.94).shift(const Offset(-.6, -.6)));
      b.shape(
        const Color(0xFFF4BF69),
        Path()
          ..moveTo(-1, -22)
          ..quadraticBezierTo(-16, 2, -20, 13)
          ..quadraticBezierTo(-6, 8, 2, -4)
          ..close(),
      );
      for (var i = 0; i < 7; i++) {
        b.stroke(
          const Color(0xFF9E5617),
          1.5,
          Path()
            ..moveTo(-17 + i * 5.6, 18.6)
            ..lineTo(-15 + i * 5.6, 13.4),
        );
      }
      b.scatter(4, 5, 2, 4, 12, (x, y, _, _) => b.dot(const Color(0xFFB86A22), x, y, 1.3));
    });
  }
  b.bowl(22, 24, 13.5, const Color(0xFF6E2414));
  b.oval(const Color(0x88F0A080), 19, 20, 6, 2.6, -.5);
}

void _vadapav(FoodBrush b) {
  b.plate();
  b.at(0, 0, -.12, () {
    b.box(const Color(0x331C1030), 1, 14, 62, 34, r: 14);
    b.shape(
      const Color(0xFFC67A2B),
      Path()..addRRect(
        RRect.fromLTRBAndCorners(
          -30,
          8,
          30,
          29,
          topLeft: const Radius.circular(5),
          topRight: const Radius.circular(5),
          bottomLeft: const Radius.circular(13),
          bottomRight: const Radius.circular(13),
        ),
      ),
    );
    b.box(const Color(0xFFFFE6B8), 0, 9, 59, 5, r: 2);
    b.oval(const Color(0xFFA9581A), 0, 1, 56, 24);
    b.oval(const Color(0xFFE39A2E), 0, -1, 53, 20);
    b.scatter(6, 11, 0, -1, 21, (x, y, _, _) => b.dot(const Color(0xFFC0711E), x, y * .4, 1.8));
    b.stroke(
      const Color(0xFF4F9F3E),
      4,
      Path()
        ..moveTo(-26, 8)
        ..quadraticBezierTo(-12, 13, 0, 8)
        ..quadraticBezierTo(14, 13, 26, 8),
    );
    b.shape(
      const Color(0xFFD98C37),
      Path()
        ..moveTo(-31, -4)
        ..cubicTo(-34, -34, 34, -34, 31, -4)
        ..quadraticBezierTo(0, -10, -31, -4)
        ..close(),
    );
    b.oval(const Color(0xFFF3B964), -8, -20, 28, 9, -.12);
  });
  b.oval(FoodBrush.leafDark, 32, 24, 22, 5, -.7);
  b.scatter(3, 14, -28, 25, 8, (x, y, _, _) => b.dot(const Color(0xFFC23A1C), x, y, 1.7));
}

void _noodles(FoodBrush b) {
  b.bowl(
    0,
    0,
    47,
    const Color(0xFFE9A92B),
    rim: const Color(0xFFF6CF3E),
    edge: const Color(0xFFD9A516),
  );
  b.canvas
    ..save()
    ..clipPath(Path()..addOval(Rect.fromCircle(center: const Offset(1, 2), radius: 34)));
  final d = Dice(31);
  for (var i = 0; i < 17; i++) {
    final c = Offset((d.unit() - .5) * 46, (d.unit() - .5) * 46);
    final curl = Path()..moveTo(c.dx - 20, c.dy);
    for (var k = 0; k < 5; k++) {
      curl.quadraticBezierTo(
        c.dx - 16 + k * 8,
        c.dy + (k.isEven ? -7 : 7),
        c.dx - 12 + k * 8,
        c.dy,
      );
    }
    b.canvas
      ..save()
      ..translate(c.dx, c.dy)
      ..rotate(d.unit() * 3)
      ..translate(-c.dx, -c.dy);
    b.stroke(const Color(0xFFD08F18), 4.4, curl);
    b.stroke(i.isEven ? const Color(0xFFFFDD72) : const Color(0xFFF8C948), 2.8, curl);
    b.canvas.restore();
  }
  b.canvas.restore();
  b.scatter(8, 9, 1, 2, 26, (x, y, _, _) {
    b.dot(FoodBrush.leafDark, x + .3, y + .7, 3);
    b.dot(const Color(0xFF6DB84A), x, y, 2.7);
  });
  b.scatter(
    13,
    5,
    1,
    2,
    22,
    (x, y, turn, _) => b.box(const Color(0xFFE8662A), x, y, 5, 4, turn: turn, r: 1),
  );
  b.scatter(
    17,
    6,
    1,
    2,
    24,
    (x, y, turn, _) => b.box(FoodBrush.onion, x, y, 6, 1.7, turn: turn, r: 1),
  );
}

/// A glass seen from the side, [top] and [foot] wide.
Path _glass(double top, double foot, double from, double to, {double corner = 3}) => Path()
  ..moveTo(-top / 2, from)
  ..lineTo(top / 2, from)
  ..lineTo(foot / 2 + .4, to - corner)
  ..quadraticBezierTo(foot / 2, to, foot / 2 - corner, to)
  ..lineTo(-foot / 2 + corner, to)
  ..quadraticBezierTo(-foot / 2, to, -foot / 2 - .4, to - corner)
  ..close();

void _shadow(FoodBrush b, double w, [double y = 41]) =>
    b.oval(const Color(0xFF1C1030).withValues(alpha: .14), 1, y, w, w * .2);

void _chai(FoodBrush b) {
  _shadow(b, 48);
  final glass = _glass(42, 30, -27, 41);
  b.shape(const Color(0xFFE6EFF2), glass);
  b.canvas
    ..save()
    ..clipPath(glass);
  b.box(const Color(0xFFB8682E), 0, 13, 50, 50, r: 0);
  b.box(const Color(0xFFD48A48), 0, -11, 50, 5, r: 0);
  for (var i = 0; i < 5; i++) {
    b.box(const Color(0x40FFE3BC), -15 + i * 7.6, 18, 2.4, 60, r: 1);
  }
  b.box(const Color(0x33FFFFFF), 0, 36, 50, 9, r: 0);
  b.box(const Color(0x66FFFFFF), -14.5, 6, 3.4, 52, r: 2);
  b.canvas.restore();
  b.stroke(
    const Color(0xFFC9D6DB),
    1.6,
    Path()
      ..moveTo(-21, -27)
      ..lineTo(21, -27),
  );
  b.scatter(
    3,
    6,
    0,
    -12,
    13,
    (x, _, _, i) => b.dot(const Color(0xFFE9B177), x, -12.5 + i % 2, 1.7),
  );
}

void _coffee(FoodBrush b) {
  _shadow(b, 74);
  // The wide bowl it is cooled in.
  b.shape(FoodBrush.steelDark, _glass(66, 46, 16, 41, corner: 6));
  b.shape(FoodBrush.steel, _glass(66, 46, 16, 41, corner: 6).shift(const Offset(-1.6, -.6)));
  b.box(FoodBrush.steelLight, -23, 27, 4, 17, r: 2, turn: -.3);
  b.box(FoodBrush.steelDeep, 0, 16, 70, 3.4, r: 1.7);
  final cup = _glass(38, 32, -26, 28);
  b.shape(FoodBrush.steel, cup);
  b.canvas
    ..save()
    ..clipPath(cup);
  b.box(FoodBrush.steelDark, 13, 0, 13, 70, r: 0);
  b.box(FoodBrush.steelLight, -11, 0, 5, 70, r: 0);
  b.canvas.restore();
  b.box(FoodBrush.steelDeep, 0, 27.6, 34, 2, r: 1);
  b.box(FoodBrush.steelDeep, 0, -26, 42, 4, r: 2);
  // Froth above the rim.
  b.shape(
    const Color(0xFFC98C54),
    Path()
      ..moveTo(-18, -27)
      ..cubicTo(-17, -38, 17, -39, 18, -27)
      ..close(),
  );
  for (final (x, y, r) in const [
    (-10.0, -31.0, 4.0),
    (-2.0, -34.0, 4.6),
    (7.0, -32.0, 4.2),
    (13.0, -29.6, 2.8),
  ]) {
    b.dot(const Color(0xFFE9C092), x, y, r);
  }
}

void _lassi(FoodBrush b) {
  _shadow(b, 46);
  final glass = _glass(40, 30, -32, 41);
  b.shape(const Color(0xFFFFF1D0), glass);
  b.canvas
    ..save()
    ..clipPath(glass);
  b.box(const Color(0xFFF9B21E), 0, 14, 50, 74, r: 0);
  b.shape(
    const Color(0xFFFFCF57),
    Path()
      ..moveTo(-24, 8)
      ..cubicTo(-8, -4, 6, 20, 24, 4)
      ..lineTo(24, -24)
      ..lineTo(-24, -24)
      ..close(),
  );
  b.box(const Color(0x66FFFFFF), -12.5, 4, 3.6, 62, r: 2);
  b.canvas.restore();
  b.shape(
    const Color(0xFFFFFBF0),
    Path()
      ..moveTo(-22, -26)
      ..cubicTo(-26, -40, -10, -44, -3, -39)
      ..cubicTo(6, -48, 25, -40, 22, -26)
      ..quadraticBezierTo(0, -20, -22, -26)
      ..close(),
  );
  b.scatter(
    5,
    6,
    0,
    -33,
    11,
    (x, y, turn, i) => b.box(
      i.isEven ? const Color(0xFF8FBF4C) : const Color(0xFFE8662A),
      x,
      y * .4 - 20,
      4.6,
      1.8,
      turn: turn,
      r: 1,
    ),
  );
  b.box(const Color(0xFFF9A81A), 15, -36, 13, 11, r: 3, turn: .4);
  b.box(const Color(0xFFFFCB4F), 14, -38, 9, 5, r: 2, turn: .4);
}

void _soda(FoodBrush b) {
  _shadow(b, 44);
  b.box(const Color(0xFFE0452A), 11, -30, 4, 42, r: 2, turn: .22);
  final glass = _glass(38, 30, -31, 41);
  b.shape(const Color(0xCCE4F2EE), glass);
  b.canvas
    ..save()
    ..clipPath(glass);
  b.box(const Color(0xFFCBE7A8), 0, 14, 50, 70, r: 0);
  for (final (x, y, t) in const [(-7.0, -12.0, .3), (8.0, -8.0, -.4), (-1.0, 4.0, .9)]) {
    b.box(const Color(0xB3F6FFF2), x, y, 13, 13, r: 3, turn: t);
  }
  b.scatter(
    7,
    16,
    0,
    12,
    24,
    (x, y, _, i) => b.dot(const Color(0xCCFFFFFF), x * .6, y, 1.1 + i % 3 * .5),
  );
  b.box(const Color(0x66FFFFFF), -12, 6, 3.4, 60, r: 2);
  b.canvas.restore();
  for (final (r, c) in const [
    (13.0, Color(0xFF6BA82F)),
    (11.0, Color(0xFFF1F9CF)),
    (9.6, Color(0xFFC6E07A)),
  ]) {
    b.dot(c, -17, -28, r);
  }
  for (var i = 0; i < 4; i++) {
    b.stroke(
      const Color(0xFFF1F9CF),
      1.2,
      Path()
        ..moveTo(-17 + math.cos(i * math.pi / 4) * 9, -28 + math.sin(i * math.pi / 4) * 9)
        ..lineTo(-17 - math.cos(i * math.pi / 4) * 9, -28 - math.sin(i * math.pi / 4) * 9),
    );
  }
}

void _jamun(FoodBrush b) {
  b.bowl(0, 2, 42, const Color(0xFFE0A03A));
  b.oval(const Color(0xFFF1BE5F), -8, -8, 34, 20, -.4);
  for (final (x, y) in const [(-12.0, 4.0), (13.0, 5.0)]) {
    b.dot(const Color(0xFF9A5A14), x + 1, y + 3, 16.4);
    b.dot(const Color(0xFF6B2A10), x, y, 16);
    b.dot(const Color(0xFF96451C), x - 1.6, y - 2, 13);
    b.oval(const Color(0xCCF5C9A0), x - 5, y - 8, 9, 4.6, -.6);
    b.scatter(
      x.toInt() + 20,
      4,
      x + 1,
      y,
      7,
      (x, y, turn, _) => b.box(const Color(0xFF8FBF4C), x, y, 4.6, 1.9, turn: turn, r: 1),
    );
  }
}

void _covered(FoodBrush b) {
  b.plate();
  b.dot(FoodBrush.steelDark, 0, 1, 35);
  b.dot(FoodBrush.steelLight, -1, 0, 33);
  b.dot(FoodBrush.steel, 2, 3, 28);
  b.dot(FoodBrush.steelDeep, 0, 0, 6);
  b.dot(FoodBrush.steelLight, -1, -1, 4);
}
