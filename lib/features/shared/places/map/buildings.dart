import 'dart:math' as math;

import '../../../../core/core.dart';
import 'campus_life.dart';
import 'iso.dart';
import 'layout.dart';
import 'open_air.dart';

/// Paints one place where it stands on the plan.
void paintPlace(IsoBrush b, String id, CampusLife life) {
  final r = Layout.plot(id);
  switch (id) {
    case 'kaveri':
      _hostel(
        b,
        r,
        const Color(0xFF7FC4C0),
        5,
        (floor, bay) => life.rooms.contains('${floor}0${bay + 1}') ? 1 : 0,
        laundry: true,
      );
    case 'narmada':
      _hostel(
        b,
        r,
        const Color(0xFFF09C92),
        4,
        (floor, bay) => stableHash('n$floor$bay') % 10 < 6 ? 1 : 0,
        byDay: false,
      );
    case 'canteen':
      _canteen(b, r);
    case 'clinic':
      _clinic(b, r);
    case 'banyan':
      _academic(b, r, life.classrooms);
    case 'library':
      _library(b, r, life.seats);
    case 'admin':
      _clockTower(b, r, life.hour);
    case 'hall':
      _auditorium(b, r, life.onNow.contains(id));
    case 'gate':
      paintGate(b, r);
    case 'ground':
      paintGround(b, r, life.onNow.contains(id));
    case 'bus':
      paintBusBay(b, r, life.parked);
  }
}

/// A black water tank, as on every roof in the country.
void _tank(IsoBrush b, Offset at, double z) {
  b.drum(at, 2.9, 6, const Color(0xFF3B3548), z: z, lid: const Color(0xFF5A5270));
  b.drum(at, 1.2, 1, const Color(0xFF3B3548), z: z + 6, lid: const Color(0xFF6B6382));
}

void _door(
  IsoBrush b,
  double x,
  double bottom,
  double w,
  double h, {
  Color color = const Color(0xFF6B3F2E),
  bool round = true,
}) {
  final curve = Radius.circular(round ? w / 2 : .6);
  final shape = RRect.fromRectAndCorners(
    Rect.fromLTWH(x - w / 2, bottom - h, w, h),
    topLeft: curve,
    topRight: curve,
  );
  b.canvas
    ..drawRRect(shape.inflate(1.1), b.fill(IsoBrush.cream))
    ..drawRRect(shape, b.fill(color));
  if (b.lamps > 0) b.canvas.drawRRect(shape, b.glow(const Color(0xFFFFCF7A), .8 * b.lamps));
}

/// Five floors of eight rooms: four windows on each side you can see. In
/// Kaveri House every window is a real room.
void _hostel(
  IsoBrush b,
  Rect r,
  Color wall,
  int floors,
  double Function(int floor, int bay) lit, {
  bool laundry = false,
  bool byDay = true,
}) {
  const storey = 9.6, base = 6.0;
  final h = base + floors * storey;
  final c = b.canvas;
  b
    ..shadow(r, h)
    ..box(r, h, wall)
    ..south(r, h, (w) {
      b.windows(
        w,
        1,
        floors * storey,
        floors,
        4,
        (row, col) => lit(floors - row, col),
        byDay: byDay,
        fillX: .5,
        fillY: .54,
      );
      // Balconies along the sunny side.
      for (var i = 1; i <= floors; i++) {
        c.drawRect(Rect.fromLTWH(0, i * storey + .1, w, 1.5), b.fill(IsoBrush.light(wall, .62)));
      }
      _door(b, w * .5, h, 5, 5.4);
    })
    ..east(r, h, (w) {
      b.windows(
        w,
        1,
        floors * storey,
        floors,
        4,
        (row, col) => lit(floors - row, col + 4),
        east: true,
        byDay: byDay,
        fillX: .5,
        fillY: .54,
      );
      for (var i = 1; i <= floors; i++) {
        c.drawRect(Rect.fromLTWH(0, i * storey + .1, w, 1.1), b.fill(IsoBrush.shade(wall, .06)));
      }
    })
    ..terrace(r, h, wall);
  // The stairs come out on the roof.
  final hut = Rect.fromLTWH(r.left + 5, r.top + 5, 11, 9);
  b
    ..box(hut, 7, IsoBrush.light(wall, .3), z: h)
    ..south(hut, h + 7, (w) => _door(b, w * .5, 7, 3, 4.6, round: false));
  _tank(b, Offset(r.right - 9, r.top + 9), h + .5);
  if (laundry) {
    const wear = [
      Color(0xFFDB3515),
      Color(0xFFFFFFFF),
      Color(0xFFF2B21E),
      Color(0xFF2F6FE0),
      Color(0xFFD65A9E),
    ];
    final from = iso(r.left + 7, r.bottom - 7, h + 8), to = iso(r.right - 6, r.bottom - 7, h + 8);
    c
      ..drawLine(from, from + const Offset(0, 8), b.line(const Color(0xFF6B6382), .8))
      ..drawLine(to, to + const Offset(0, 8), b.line(const Color(0xFF6B6382), .8))
      ..drawLine(from, to, b.line(const Color(0xFF6B6382), .5));
    for (final (i, w) in wear.indexed) {
      final o = Offset.lerp(from, to, (i + .7) / 5.6)!;
      b.poly([
        o,
        o + const Offset(3.6, 1.8),
        o + Offset(3.6, 6.2 + i % 2),
        o + Offset(0, 4.4 + i % 2),
      ], w);
    }
  }
}

void _canteen(IsoBrush b, Rect r) {
  const wall = Color(0xFFFFD98A), tiles = Color(0xFFCB5F3E);
  final c = b.canvas;
  final stack = Rect.fromLTWH(r.left + 9, r.top + 3, 6, 6);
  b
    ..shadow(r, 22)
    ..box(r, 14, wall)
    ..south(r, 14, (w) {
      // The serving counter, open to the terrace.
      final hatch = RRect.fromLTRBR(5, 4, w - 13, 11, const Radius.circular(.8));
      c
        ..drawRRect(hatch.inflate(1), b.fill(IsoBrush.cream))
        ..drawRRect(hatch, b.fill(const Color(0xFF9A4A32)))
        ..drawRRect(hatch, b.glow(const Color(0xFFFFC65C), .35 + .6 * b.lamps))
        // Someone behind the counter.
        ..drawCircle(const Offset(15, 7.4), 1.6, b.fill(const Color(0xFF8D5A3B)))
        ..drawRect(const Rect.fromLTWH(13.2, 4.8, 3.6, 1.6), b.fill(const Color(0xFFFFFFFF)))
        ..drawRect(const Rect.fromLTWH(13, 8.8, 4, 2.2), b.fill(const Color(0xFFFFFFFF)));
      _door(b, w - 6, 14, 5, 9);
    })
    ..east(r, 14, (w) => b.windows(w, 2, 9, 1, 3, (_, _) => 1, east: true));
  // The chimney stands behind the ridge, so the roof hides its foot.
  b
    ..box(stack, 25, const Color(0xFFB9573A), z: 10)
    ..box(stack.inflate(.8), 2, IsoBrush.cream, z: 34)
    ..gable(r.inflate(2.5), 13, 12, tiles, end: const Color(0xFFE9B768));
  for (var i = 1; i < 8; i++) {
    final x = r.left - 2.5 + (r.width + 5) * i / 8;
    c.drawLine(
      iso(x, r.center.dy, 25),
      iso(x, r.bottom + 2.5, 13),
      b.line(IsoBrush.shade(tiles, .14), .7),
    );
  }
  // The awning.
  const n = 9;
  for (var i = 0; i < n; i++) {
    final a = r.left + 3 + (r.width - 15) * i / n, z = r.left + 3 + (r.width - 15) * (i + 1) / n;
    b.poly([
      iso(a, r.bottom, 12),
      iso(z, r.bottom, 12),
      iso(z, r.bottom + 7, 8),
      iso(a, r.bottom + 7, 8),
    ], i.isEven ? const Color(0xFFE8456B) : IsoBrush.cream);
  }
}

void _clinic(IsoBrush b, Rect r) {
  const wall = Color(0xFFFBF6EE), green = Color(0xFF2E9E6B);
  final c = b.canvas;
  b
    ..shadow(r, 16)
    ..box(r, 15, wall)
    ..south(r, 15, (w) {
      c.drawRect(Rect.fromLTWH(0, 0, w, 2.6), b.fill(green));
      b.windows(w, 4, 8, 1, 4, (_, col) => col == 2 ? 0 : 1, fillX: .5, fillY: .7);
      _door(b, w * .625, 15, 5.4, 8.6, color: green, round: false);
    })
    ..east(r, 15, (w) {
      c.drawRect(Rect.fromLTWH(0, 0, w, 2.6), b.fill(IsoBrush.shade(green)));
      b.windows(w, 4, 8, 1, 2, (_, _) => 1, east: true, fillX: .5, fillY: .7);
    })
    ..terrace(r, 15, wall);
  // The sign stands on the roof and is lit all night.
  final sign = Rect.fromLTWH(r.left + 4, r.bottom - 6, 13, 2);
  b
    ..box(sign, 13, green, z: 18)
    ..south(sign, 31, (w) {
      final on = Color.lerp(b.tone.on(IsoBrush.cream), const Color(0xFFFFFFFF), b.lamps)!;
      c
        ..drawRect(Rect.fromCenter(center: Offset(w / 2, 6.5), width: 3, height: 9), b.glow(on))
        ..drawRect(Rect.fromCenter(center: Offset(w / 2, 6.5), width: 9, height: 3), b.glow(on));
    });
}

void _academic(IsoBrush b, Rect r, Set<String> rooms) {
  const wall = Color(0xFFF1A878);
  const floors = 4, storey = 10.0, h = 42.0;
  final c = b.canvas;
  final open = {
    for (final room in rooms)
      if (room.startsWith('Banyan ')) room.substring(7),
    if (rooms.contains('Lab 3')) '103',
  };
  double lit(int floor, int bay) =>
      open.any((n) => n.startsWith('$floor') && int.parse(n.substring(1)) % 11 == bay) ? 1 : 0;
  b
    ..shadow(r, h)
    ..box(r, h, wall)
    ..south(r, h, (w) {
      b.windows(
        w,
        1.5,
        (floors - 1) * storey,
        floors - 1,
        8,
        (row, col) => lit(floors - row, col),
        byDay: true,
        fillX: .54,
      );
      c.drawRect(Rect.fromLTWH(0, h - 11, w, 1.4), b.fill(IsoBrush.cream));
      b.windows(
        w,
        h - 9.6,
        9.6,
        1,
        8,
        (_, col) => lit(1, col),
        byDay: true,
        arch: true,
        fillX: .62,
        fillY: .86,
      );
    })
    ..east(r, h, (w) {
      b.windows(
        w,
        1.5,
        (floors - 1) * storey,
        floors - 1,
        3,
        (row, col) => lit(floors - row, col + 8),
        east: true,
        byDay: true,
      );
      c.drawRect(Rect.fromLTWH(0, h - 11, w, 1.4), b.fill(IsoBrush.shade(IsoBrush.cream, .16)));
      b.windows(
        w,
        h - 9.6,
        9.6,
        1,
        3,
        (_, col) => lit(1, col + 8),
        east: true,
        byDay: true,
        arch: true,
        fillX: .62,
        fillY: .86,
      );
    })
    ..terrace(r, h, wall);
  // Solar panels, tilted south.
  for (var i = 0; i < 4; i++) {
    final x = r.left + 9 + i * 9.0;
    for (final y in [r.top + 9, r.top + 19]) {
      b.poly([
        iso(x, y, h + 6),
        iso(x + 7.4, y, h + 6),
        iso(x + 7.4, y + 6, h + 3),
        iso(x, y + 6, h + 3),
      ], const Color(0xFF2F4F8F));
      c.drawLine(
        iso(x + 3.7, y, h + 6),
        iso(x + 3.7, y + 6, h + 3),
        b.line(const Color(0xFF9CC6D9), .5),
      );
    }
  }
  _tank(b, Offset(r.right - 8, r.top + 8), h + .5);
  _tank(b, Offset(r.right - 8, r.top + 17), h + .5);
  // A portico at the door.
  final porch = Rect.fromLTWH(r.left + r.width * .5 - 8, r.bottom - 1, 16, 7);
  b
    ..box(porch, 14, IsoBrush.cream, roof: const Color(0xFFFFFFFF))
    ..south(porch, 14, (w) {
      c.drawRect(Rect.fromLTRB(1.8, 3, w - 1.8, 14), b.fill(const Color(0xFF8A4A35)));
      if (b.lamps > 0) {
        c.drawRect(Rect.fromLTRB(1.8, 3, w - 1.8, 14), b.glow(IsoBrush.lamp, .7 * b.lamps));
      }
      for (final x in [4.6, 8.0, 11.4]) {
        c.drawRect(
          Rect.fromCenter(center: Offset(x, 8.5), width: 1.4, height: 11),
          b.fill(IsoBrush.cream),
        );
      }
    });
}

/// The library. Its reading room has 48 seats and 24 windows, so every window
/// stands for two seats.
void _library(IsoBrush b, Rect r, Set<int> seats) {
  const wall = Color(0xFFF6E7CB), copper = Color(0xFF3F9C8F);
  const h = 25.0;
  final c = b.canvas;
  double lit(int i) => ((seats.contains(i * 2) ? 1 : 0) + (seats.contains(i * 2 + 1) ? 1 : 0)) / 2;
  b
    ..shadow(r, h + 6)
    // A broad step all round.
    ..box(r.inflate(3), 2, const Color(0xFFE6D2B4))
    ..box(r, h, wall)
    ..south(r, h, (w) {
      b
        ..windows(w * .4, 3, 10, 1, 4, (_, col) => lit(col), byDay: true, fillX: .6, fillY: .8)
        ..windows(
          w * .4,
          13,
          11,
          1,
          4,
          (_, col) => lit(col + 4),
          byDay: true,
          arch: true,
          fillX: .66,
          fillY: .86,
        );
      c.translate(w * .6, 0);
      b
        ..windows(w * .4, 3, 10, 1, 4, (_, col) => lit(col + 8), byDay: true, fillX: .6, fillY: .8)
        ..windows(
          w * .4,
          13,
          11,
          1,
          4,
          (_, col) => lit(col + 12),
          byDay: true,
          arch: true,
          fillX: .66,
          fillY: .86,
        );
    })
    ..east(r, h, (w) {
      b
        ..windows(
          w,
          3,
          10,
          1,
          4,
          (_, col) => lit(col + 16),
          byDay: true,
          east: true,
          fillX: .6,
          fillY: .8,
        )
        ..windows(
          w,
          13,
          11,
          1,
          4,
          (_, col) => lit(col + 20),
          byDay: true,
          east: true,
          arch: true,
          fillX: .66,
          fillY: .86,
        );
    })
    ..terrace(r, h, wall, floor: const Color(0xFFD9C9A8));
  // The entrance: columns under a pediment, and steps.
  final porch = Rect.fromLTWH(r.left + r.width * .5 - 6.5, r.bottom - 1, 13, 6);
  b
    ..box(
      Rect.fromLTRB(porch.left - 2, porch.bottom - 2, porch.right + 2, porch.bottom + 5),
      1.2,
      const Color(0xFFEBDCC2),
    )
    ..box(porch, 20, const Color(0xFFFFF8EA))
    ..south(porch, 20, (w) {
      final inside = Rect.fromLTRB(1.4, 4, w - 1.4, 20);
      c.drawRect(inside, b.fill(const Color(0xFF7A4A34)));
      if (b.lamps > 0) c.drawRect(inside, b.glow(IsoBrush.lamp, .75 * b.lamps));
      for (final x in [2.2, 5.1, 7.9, 10.8]) {
        c.drawRect(
          Rect.fromCenter(center: Offset(x, 12), width: 1.4, height: 16),
          b.fill(const Color(0xFFFFF8EA)),
        );
      }
    });
  final l = iso(porch.left - 1, porch.bottom, 20), e = iso(porch.right + 1, porch.bottom, 20);
  b.poly([l, e, Offset((l.dx + e.dx) / 2, (l.dy + e.dy) / 2 - 7)], copper);
  // The dome over the reading room.
  final mid = r.center;
  b
    ..drum(mid, 12, 5, wall, z: h + 1)
    ..dome(mid, 11.4, 14, copper, z: h + 6)
    ..drum(mid, 1.6, 2.4, IsoBrush.cream, z: h + 19.4);
  if (b.lamps > 0) c.drawCircle(iso(mid.dx, mid.dy, h + 22), 1.4, b.glow(IsoBrush.lamp, b.lamps));
}

void _clockTower(IsoBrush b, Rect r, double hour) {
  const brick = Color(0xFFC96A4A), stone = Color(0xFFFFF1DC);
  final c = b.canvas;
  b
    ..shadow(r, 24)
    ..box(r.inflate(2.4), 1.6, const Color(0xFFE6D2B4))
    ..box(r, 21, stone, side: const Color(0xFFCDB3A6))
    ..south(r, 21, (w) {
      b
        ..windows(w, 1.4, 9, 1, 7, (_, col) => col.isEven ? 1 : 0)
        ..windows(
          w,
          11,
          10,
          1,
          7,
          (_, col) => col == 3 ? 0 : .8,
          arch: true,
          fillX: .62,
          fillY: .84,
        );
      _door(b, w / 2, 21, 5, 8.6);
    })
    ..east(r, 21, (w) {
      b
        ..windows(w, 1.4, 9, 1, 5, (_, col) => col == 1 ? 0 : 1, east: true)
        ..windows(w, 11, 10, 1, 5, (_, _) => .8, east: true, arch: true, fillX: .62, fillY: .84);
    })
    ..terrace(r, 21, stone, floor: const Color(0xFFE3BFA6));

  final shaft = Rect.fromCenter(center: r.center, width: 15, height: 15);
  b
    ..box(shaft.inflate(2), 4, stone, z: 21, side: const Color(0xFFCDB3A6))
    ..box(shaft, 42, brick, z: 24);
  void slits(double w, {bool east = false}) {
    for (var i = 0; i < 3; i++) {
      final s = RRect.fromRectAndCorners(
        Rect.fromCenter(center: Offset(w / 2, 8 + i * 12), width: 3, height: 7),
        topLeft: const Radius.circular(1.5),
        topRight: const Radius.circular(1.5),
      );
      c.drawRRect(s, b.fill(IsoBrush.shade(brick, east ? .6 : .45)));
      if (b.lamps > 0) c.drawRRect(s, b.glow(IsoBrush.lamp, b.lamps));
    }
  }

  b
    ..south(shaft, 66, slits)
    ..east(shaft, 66, (w) => slits(w, east: true))
    ..box(shaft.inflate(2), 2.4, stone, z: 66, side: const Color(0xFFCDB3A6));
  final head = shaft.inflate(1);
  b.box(head, 18, brick, z: 68.4);
  void clock(double w) {
    final o = Offset(w / 2, 9), r = w * .39;
    c
      ..drawCircle(o, r * 1.14, b.fill(stone))
      ..drawCircle(
        o,
        r,
        b.glow(Color.lerp(b.tone.on(const Color(0xFFFFFBF2)), const Color(0xFFFFE7A6), b.lamps)!),
      );
    void hand(double turn, double len, double wide) => c.drawLine(
      o,
      o + Offset.fromDirection(turn * 2 * math.pi - math.pi / 2, r * len),
      b.line(const Color(0xFF2A2030), wide),
    );
    hand(hour % 12 / 12, .52, 1.3);
    hand(hour % 1, .8, .9);
  }

  b
    ..south(head, 86.4, clock)
    ..east(head, 86.4, clock)
    ..box(head.inflate(2), 2.6, stone, z: 86.4, side: const Color(0xFFCDB3A6))
    ..dome(r.center, 8.2, 13, const Color(0xFF3F9C8F), z: 89);
  final tip = iso(r.center.dx, r.center.dy, 102);
  c
    ..drawLine(tip, tip - const Offset(0, 6), b.line(const Color(0xFFF2B21E), 1.1))
    ..drawCircle(tip, 1.4, b.fill(const Color(0xFFF2B21E)));
}

void _auditorium(IsoBrush b, Rect r, bool on) {
  const front = Color(0xFFFFE9D2), shell = Color(0xFF8E6BC9), side = Color(0xFFE7B9A0);
  const wall = 13.0, rise = 19.0;
  final c = b.canvas;
  b
    ..shadow(r, 28)
    ..box(r, wall, side);
  b.east(r, wall, (w) => b.windows(w, 2, 9, 1, 5, (_, _) => on ? 1 : .35, east: true, arch: true));
  // The vault, in bands that turn away from the light.
  const n = 12;
  Offset rib(int i, double q) {
    final a = math.pi * i / n;
    return iso(r.center.dx - math.cos(a) * r.width * .52, q, wall + math.sin(a) * rise);
  }

  for (var i = 0; i < n; i++) {
    final turn = (i + .5) / n;
    final tint = turn < .5
        ? IsoBrush.light(shell, .34 * (1 - turn * 1.4).clamp(0, 1))
        : IsoBrush.shade(shell, (turn - .42) * .62);
    b.poly([
      rib(i, r.top - 1),
      rib(i + 1, r.top - 1),
      rib(i + 1, r.bottom + 1.5),
      rib(i, r.bottom + 1.5),
    ], tint);
  }
  b.south(r, wall + rise, (w) {
    final arch = Path()
      ..moveTo(0, wall + rise)
      ..lineTo(0, rise)
      ..arcTo(Rect.fromLTRB(0, 0, w, rise * 2), math.pi, math.pi, false)
      ..lineTo(w, wall + rise)
      ..close();
    c
      ..drawPath(arch, b.fill(front))
      ..save()
      ..clipPath(arch);
    // A fan window over the doors.
    final o = Offset(w / 2, rise + .5);
    c
      ..drawCircle(o, 15, b.fill(IsoBrush.cream))
      ..drawCircle(o, 13.4, b.fill(const Color(0xFFE58A6B)));
    if (b.lamps > 0) c.drawCircle(o, 13.4, b.glow(IsoBrush.lamp, b.lamps * (on ? 1 : .55)));
    for (var i = 1; i < 7; i++) {
      c.drawLine(o, o + Offset.fromDirection(-math.pi * i / 7, 14), b.line(IsoBrush.cream, 1.2));
    }
    c
      ..drawCircle(o, 4.2, b.fill(IsoBrush.cream))
      ..drawRect(Rect.fromLTRB(0, rise + .5, w, wall + rise), b.fill(front))
      ..drawRect(Rect.fromLTRB(0, rise - .4, w, rise + 1.6), b.fill(shell));
    for (final x in [w * .36, w * .5, w * .64]) {
      _door(b, x, wall + rise, 5.4, 9.4, color: const Color(0xFF7B2F4A), round: false);
    }
    // Two poster frames.
    for (final (x, tint) in [
      (w * .15, const Color(0xFFE8456B)),
      (w * .85, const Color(0xFF2F6FE0)),
    ]) {
      c
        ..drawRect(
          Rect.fromCenter(center: Offset(x, rise + 7), width: 8, height: 8.6),
          b.fill(IsoBrush.cream),
        )
        ..drawRect(
          Rect.fromCenter(center: Offset(x, rise + 7), width: 6.4, height: 7),
          b.fill(tint),
        )
        ..drawCircle(Offset(x, rise + 6.4), 1.8, b.fill(const Color(0xFFFFC42E)));
    }
    c.restore();
  });
  final step = Rect.fromLTWH(r.left + r.width * .26, r.bottom, r.width * .48, 5);
  b.box(step, 1.6, const Color(0xFFE6D2B4));
}
