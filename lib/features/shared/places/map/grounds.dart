import 'dart:math' as math;

import '../../../../core/core.dart';
import 'iso.dart';
import 'layout.dart';

/// Lawns, streets and everything around the campus wall: the hills behind, the
/// lake in front, fields on one side and Old Town on the other.
void paintGrounds(IsoBrush b) {
  final c = b.canvas, tone = b.tone;
  const s = planSize;
  const left = -900.0, width = 1800.0;
  c
    ..save()
    ..translate(left, -400);
  paintHills(c, const Size(width, 1500), tone, y: 394, seed: 11);
  c.restore();

  const lawn = Color(0xFF6AAE5C),
      bright = Color(0xFF7CBD66),
      sand = Color(0xFFEBD6AC),
      asphalt = Color(0xFF8D88A0);
  final land = Path()..moveTo(left, 8);
  for (var i = 0; i <= 36; i++) {
    land.lineTo(left + width * i / 36, 2 + math.sin(i * .9) * 5);
  }
  c.drawPath(
    land
      ..lineTo(left + width, 1100)
      ..lineTo(left, 1100)
      ..close(),
    b.fill(lawn),
  );

  b.flat(0, () {
    _fields(b);
    // The lake, and Lake Road beside it.
    final lake = Path()
      ..moveTo(-s * .62, s * 1.2)
      ..cubicTo(-s * .2, s * 1.12, s * .28, s * 1.13, s * .44, s * 1.3)
      ..cubicTo(s * .62, s * 1.5, s * .5, s * 2.1, 0, s * 2.2)
      ..cubicTo(-s * .6, s * 2.3, -s * 1.3, s * 1.4, -s * .62, s * 1.2)
      ..close();
    c
      ..drawPath(lake, b.line(const Color(0xFFE6D6A8), 9))
      ..drawPath(lake, b.fill(const Color(0xFF58B4D6)));
    c
      ..drawLine(
        const Offset(-s * 1.5, s * 1.06),
        const Offset(s * 2.4, s * 1.06),
        b.line(sand, 21),
      )
      ..drawLine(
        const Offset(-s * 1.5, s * 1.06),
        const Offset(s * 2.4, s * 1.06),
        b.line(asphalt, 16),
      );
    for (var x = -s * 1.5; x < s * 2.4; x += 17) {
      c.drawLine(Offset(x, s * 1.06), Offset(x + 8, s * 1.06), b.line(const Color(0xFFF6EFD9), 1));
    }

    // Inside the wall.
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTRB(s * .015, 0, s * .985, s * .96),
        const Radius.circular(10),
      ),
      b.fill(bright),
    );
    for (final (x, y, w, h) in const [
      (.09, .39, .28, .02),
      (.63, .4, .22, .02),
      (.08, .6, .27, .02),
      (.66, .63, .26, .02),
      (.42, .5, .16, .05),
      (.06, .05, .24, .08),
    ]) {
      c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x * s, y * s, w * s, h * s + 4),
          const Radius.circular(6),
        ),
        b.fill(const Color(0xFF8ACB72)),
      );
    }
    void lay(Color color, double extra) {
      for (final (from, to) in Layout.paths) {
        final wide = const {'out', 'gate', 'south', 'bus'}.containsAll([from, to]);
        c.drawLine(Layout.node(from), Layout.node(to), b.line(color, (wide ? 11 : 7.5) + extra));
      }
      c.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTRB(s * .395, s * .577, s * .605, s * .755),
          const Radius.circular(8),
        ),
        b.fill(color),
      );
    }

    lay(const Color(0xFFD3B887), 1.8);
    lay(sand, 0);
    // The way the buses take.
    c
      ..drawLine(
        const Offset(s * .5, s * 1.03),
        const Offset(s * .5, s * .86),
        b.line(asphalt, 9.4),
      )
      ..drawLine(
        const Offset(s * .5, s * .86),
        const Offset(s * .7, s * .86),
        b.line(asphalt, 9.4),
      );
    // Flower beds around the tower.
    for (final (x, y) in const [(.413, .594), (.587, .594), (.413, .737), (.587, .737)]) {
      final o = Offset(x * s, y * s);
      c.drawCircle(o, 4, b.fill(const Color(0xFF4F9A5C)));
      for (var i = 0; i < 5; i++) {
        c.drawCircle(
          o + Offset.fromDirection(i * 1.257, 2.4),
          1.1,
          b.fill(i.isEven ? const Color(0xFFF2B21E) : const Color(0xFFE8456B)),
        );
      }
    }
  });

  // Light on the water.
  for (final (x, y, w) in const [
    (-.1, 1.3, 26.0),
    (.18, 1.42, 18.0),
    (-.25, 1.5, 22.0),
    (.3, 1.6, 26.0),
    (0.0, 1.7, 20.0),
    (-.5, 1.45, 24.0),
  ]) {
    final o = iso(x * s, y * s);
    c.drawLine(o, o + Offset(w, 0), b.line(const Color(0xFFBFE6F0), 1.3));
  }
  for (final (x, y, sail) in const [
    (.06, 1.36, Color(0xFFFFF4E2)),
    (-.3, 1.36, Color(0xFFF2B21E)),
    (.2, 1.72, Color(0xFFE8456B)),
  ]) {
    _sail(b, iso(x * s, y * s), sail);
  }
  _oldTown(b);
  _woods(b);
  _wall(b, const Offset(s * .015, 0), const Offset(s * .985, 0));
  _wall(b, const Offset(s * .015, 0), const Offset(s * .015, s * .96));
}

void _fields(IsoBrush b) {
  const s = planSize;
  const rows = [
    Color(0xFF9CC25E),
    Color(0xFFE3C25A),
    Color(0xFF86B65A),
    Color(0xFFD0B35A),
    Color(0xFF79AE5E),
  ];
  for (final (i, r) in const [
    Rect.fromLTWH(-.34, .46, .28, .16),
    Rect.fromLTWH(-.46, .66, .4, .14),
    Rect.fromLTWH(-.46, .84, .4, .13),
    Rect.fromLTWH(-.72, .84, .22, .13),
    Rect.fromLTWH(-.2, .3, .14, .13),
  ].indexed) {
    final box = Rect.fromLTWH(r.left * s, r.top * s, r.width * s, r.height * s);
    b.canvas.drawRRect(RRect.fromRectAndRadius(box, const Radius.circular(3)), b.fill(rows[i]));
    for (var y = box.top + 5; y < box.bottom - 2; y += 7) {
      b.canvas.drawLine(
        Offset(box.left + 4, y),
        Offset(box.right - 4, y),
        b.line(IsoBrush.shade(rows[i], .1), 1.6),
      );
    }
  }
}

void _sail(IsoBrush b, Offset o, Color color) {
  b
    ..poly([o + const Offset(-1, -2), o + const Offset(-1, -17), o + const Offset(8, -3.4)], color)
    ..poly([
      o + const Offset(-2.4, -3),
      o + const Offset(-2.4, -13),
      o + const Offset(-8, -3),
    ], IsoBrush.shade(color, .12))
    ..poly([
      o + const Offset(-9, -1.6),
      o + const Offset(10, -1.6),
      o + const Offset(6, 2),
      o + const Offset(-5, 2),
    ], const Color(0xFF8A4A35));
}

/// The edge of the forest behind the cricket field.
void _woods(IsoBrush b) {
  final d = Dice(17);
  final spots =
      [for (var i = 0; i < 62; i++) (.42 + d.unit() * 1.7, -.95 + d.unit() * .86, d.unit())]
          .where((t) => t.$1 + t.$2 > .16 && t.$1 < 1.02 - t.$2 * 1.4)
          .toList()
        ..sort((a, z) => (a.$1 + a.$2).compareTo(z.$1 + z.$2));
  for (final (x, y, k) in spots) {
    paintPlant(b, (x, y, k > .86 ? Plant.gulmohar : Plant.round, 22 + k * 14));
  }
}

/// Roofs of the town beyond the wall.
void _oldTown(IsoBrush b) {
  const s = planSize;
  const walls = [
    Color(0xFFF4DDBB),
    Color(0xFFE9B7A2),
    Color(0xFFBFD9DD),
    Color(0xFFF3C987),
    Color(0xFFD9C6E8),
  ];
  final d = Dice(29);
  for (var row = 0; row < 5; row++) {
    for (var col = 0; col < 5; col++) {
      final r = Rect.fromLTWH(
        s * (1.09 + col * .13 + d.unit() * .02),
        s * (-.24 + row * .19 + d.unit() * .03),
        20 + d.unit() * 9,
        19 + d.unit() * 8,
      );
      final h = 11 + d.unit() * 15;
      final wall = d.pick(walls);
      final lamp = d.unit();
      b
        ..shadow(r, h)
        ..box(r, h, wall)
        ..south(
          r,
          h,
          (w) => b.windows(
            w,
            2,
            h - 3,
            h > 18 ? 2 : 1,
            3,
            (y, x) => (lamp * 7 + x + y) % 2 > .8 ? 1 : 0,
          ),
        )
        ..east(
          r,
          h,
          (w) => b.windows(
            w,
            2,
            h - 3,
            h > 18 ? 2 : 1,
            2,
            (y, x) => (lamp * 5 + x + y) % 2 > 1 ? 1 : 0,
            east: true,
          ),
        );
      if (d.chance(.66)) {
        b.gable(r.inflate(1.6), h, 8, const Color(0xFFC9684A), end: wall);
      } else {
        b.terrace(r, h, wall);
      }
    }
  }
}

/// A piece of the low campus wall.
void _wall(IsoBrush b, Offset from, Offset to) {
  final r = Rect.fromPoints(from, to).inflate(1.3);
  b
    ..box(r, 4.6, const Color(0xFFE5A07E))
    ..box(r.inflate(.6), 1.2, IsoBrush.cream, z: 4.6);
}

/// The near side of the wall, in front of everything on campus.
void paintNearWall(IsoBrush b) {
  const s = planSize;
  const q = s * .96, p = s * .985;
  _wall(b, const Offset(p, 0), const Offset(p, s * .31));
  _wall(b, const Offset(p, s * .36), const Offset(p, q));
  for (final y in const [s * .31, s * .36]) {
    b
      ..box(Rect.fromCenter(center: Offset(p, y), width: 5, height: 5), 10, const Color(0xFFE58F5A))
      ..box(
        Rect.fromCenter(center: Offset(p, y), width: 6.4, height: 6.4),
        1.6,
        IsoBrush.cream,
        z: 10,
      );
  }
  _wall(b, const Offset(s * .015, q), const Offset(s * .425, q));
  _wall(b, const Offset(s * .575, q), const Offset(p, q));
}

/// The kinds of tree on the map.
enum Plant { gulmohar, round, neem, palm }

/// Every tree on campus, back to front: where it stands on the plan, from 0 to
/// 1 each way, its kind, and its height in plan units.
const trees = <(double, double, Plant, double)>[
  (.05, .06, Plant.round, 30),
  (.24, .06, Plant.gulmohar, 34),
  (.33, .05, Plant.round, 26),
  (.52, .06, Plant.round, 28),
  (.055, .2, Plant.palm, 38),
  (.30, .22, Plant.gulmohar, 34),
  (.53, .27, Plant.gulmohar, 32),
  (.955, .1, Plant.round, 28),
  (.95, .27, Plant.round, 26), //
  (.06, .39, Plant.gulmohar, 36),
  (.3, .385, Plant.round, 24),
  (.735, .23, Plant.neem, 44),
  (.72, .39, Plant.gulmohar, 32),
  (.92, .4, Plant.gulmohar, 38),
  (.055, .52, Plant.round, 28),
  (.37, .43, Plant.palm, 34),
  (.62, .39, Plant.round, 20),
  (.88, .5, Plant.palm, 40),
  (.945, .56, Plant.round, 30),
  (.06, .63, Plant.gulmohar, 36),
  (.29, .625, Plant.gulmohar, 32),
  (.36, .67, Plant.round, 22),
  (.66, .64, Plant.gulmohar, 36),
  (.79, .65, Plant.round, 26),
  (.92, .67, Plant.gulmohar, 36),
  (.05, .78, Plant.round, 28),
  (.345, .77, Plant.palm, 36),
  (.445, .81, Plant.gulmohar, 32),
  (.56, .81, Plant.gulmohar, 32),
  (.63, .73, Plant.round, 20),
  (.07, .91, Plant.gulmohar, 34),
  (.22, .92, Plant.round, 24),
  (.355, .915, Plant.neem, 42),
  (.64, .925, Plant.gulmohar, 32),
];

/// Trees on the far side of Lake Road and out in the fields, written like
/// [trees].
const outside = <(double, double, Plant, double)>[
  (-.16, .22, Plant.round, 26),
  (-.05, .12, Plant.round, 28),
  (-.38, .52, Plant.round, 26),
  (-.5, .7, Plant.round, 28),
  (-.035, .52, Plant.round, 24),
  (-.04, .72, Plant.palm, 38),
  (-.48, .99, Plant.round, 28),
  (-.05, .99, Plant.gulmohar, 34), //
  (.6, 1.13, Plant.round, 26),
  (.76, 1.12, Plant.gulmohar, 34),
  (.98, 1.14, Plant.round, 28),
  (1.2, 1.12, Plant.gulmohar, 38),
  (1.06, .78, Plant.round, 28),
  (1.05, .97, Plant.palm, 40),
  (1.25, .8, Plant.gulmohar, 36),
  (1.5, .86, Plant.round, 30),
  (.8, 1.35, Plant.gulmohar, 38),
  (1.1, 1.4, Plant.round, 32),
];

/// Paints one tree from a list like [trees].
void paintPlant(IsoBrush b, (double, double, Plant, double) tree, {double time = 0}) {
  final (x, y, kind, h) = tree;
  final o = iso(x * planSize, y * planSize);
  final seed = (x * 1000 + y * 77).round();
  b.canvas.drawOval(
    Rect.fromCenter(center: o + Offset(h * .16, 0), width: h * .84, height: h * .26),
    b.glow(const Color(0xFF16143A), .15),
  );
  switch (kind) {
    case Plant.gulmohar:
      paintGulmohar(b.canvas, o, h, b.tone, seed: seed, time: time);
    case Plant.round:
      paintTree(b.canvas, o, h, b.tone, seed: seed);
    case Plant.neem:
      paintTree(b.canvas, o, h, b.tone, seed: seed, leaf: const Color(0xFF6FA845));
    case Plant.palm:
      _palm(b, o, h);
  }
}

void _palm(IsoBrush b, Offset o, double h) {
  final top = o + Offset(h * .07, -h * .82);
  b.canvas.drawPath(
    Path()
      ..moveTo(o.dx, o.dy)
      ..quadraticBezierTo(o.dx - h * .02, o.dy - h * .5, top.dx, top.dy),
    b.line(const Color(0xFF8A6A52), h * .055),
  );
  for (var i = 0; i < 7; i++) {
    final a = -math.pi * (i + .4) / 7.2;
    final end = top + Offset(math.cos(a) * h * .34, math.sin(a) * h * .16 + h * .1);
    final mid = top + Offset(math.cos(a) * h * .2, math.sin(a) * h * .26 - h * .04);
    b.canvas.drawPath(
      Path()
        ..moveTo(top.dx, top.dy)
        ..quadraticBezierTo(mid.dx, mid.dy - h * .035, end.dx, end.dy)
        ..quadraticBezierTo(mid.dx, mid.dy + h * .06, top.dx, top.dy)
        ..close(),
      b.fill(i.isEven ? const Color(0xFF3F8A52) : const Color(0xFF56A05A)),
    );
  }
}

/// Street lamps along the paths: where they stand on the plan, from 0 to 1 each
/// way.
const lamps = <(double, double)>[
  (.47, .895),
  (.53, .83),
  (.43, .845),
  (.27, .845),
  (.62, .845),
  (.38, .72),
  (.62, .60),
  (.38, .56),
  (.30, .592),
  (.66, .592),
  (.38, .41),
  (.62, .41),
  (.30, .35),
  (.50, .35),
  (.70, .35),
  (.90, .35),
];
