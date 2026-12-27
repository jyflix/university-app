import '../../../../core/core.dart';
import 'campus_life.dart';
import 'iso.dart';
import 'vehicles.dart';

/// The two towers of Banyan Gate and the arch between them.
void paintGate(IsoBrush b, Rect r) {
  const stone = Color(0xFFE58F5A), trim = Color(0xFFFFF1DC);
  final q = r.top, c = b.canvas;
  final left = Rect.fromLTWH(planSize * .5 - 23, q, 9, 9),
      right = Rect.fromLTWH(planSize * .5 + 14, q, 9, 9);
  final hut = Rect.fromLTWH(right.right + 5, q - 2, 13, 11);
  b
    ..shadow(left, 26)
    ..shadow(hut, 14)
    ..box(left, 23, stone)
    ..box(right, 23, stone);
  for (final p in [left, right]) {
    b
      ..south(
        p,
        23,
        (w) => c.drawRRect(
          RRect.fromLTRBAndCorners(
            2.4,
            5,
            w - 2.4,
            19,
            topLeft: const Radius.circular(3),
            topRight: const Radius.circular(3),
          ),
          b.fill(IsoBrush.shade(stone, .2)),
        ),
      )
      ..box(p.inflate(1), 2, trim, z: 0);
  }
  final beam = Rect.fromLTRB(left.left - 2, q + .5, right.right + 2, q + 8.5);
  b
    ..box(beam, 8, stone, z: 22)
    ..south(beam, 30, (w) {
      c
        ..drawRect(Rect.fromLTRB(0, 0, w, 1.4), b.fill(trim))
        ..drawRect(Rect.fromLTRB(w * .2, 2.6, w * .8, 6.6), b.fill(const Color(0xFF2448C8)));
      for (var i = 0; i < 6; i++) {
        c.drawRect(Rect.fromLTWH(w * .26 + i * w * .083, 4, w * .055, 1.3), b.fill(trim));
      }
    });
  for (final p in [left, right]) {
    b
      ..drum(p.center, 3.1, 4, trim, z: 30)
      ..dome(p.center, 4, 6, const Color(0xFFDB3515), z: 34);
  }
  b
    ..box(hut, 11, IsoBrush.cream)
    ..south(hut, 11, (w) => b.windows(w, 1.5, 7, 1, 2, (_, _) => 1, fillX: .7, fillY: .74))
    ..east(
      hut,
      11,
      (w) => b.windows(w, 1.5, 7, 1, 1, (_, _) => 1, east: true, fillX: .6, fillY: .74),
    )
    ..spire(hut.inflate(2.4), 11, 7, const Color(0xFF2448C8));
}

/// The cricket field with its stand and floodlights.
void paintGround(IsoBrush b, Rect r, bool floodlit) {
  const grass = Color(0xFF7DBB5C);
  final c = b.canvas;
  final field = Rect.fromLTRB(r.left + 3, r.top + 4, r.right - 3, r.bottom - 3);
  b.flat(0, () {
    c
      ..drawOval(field.inflate(4), b.fill(const Color(0xFFDDA566)))
      ..drawOval(field, b.fill(grass))
      ..save()
      ..clipPath(Path()..addOval(field));
    for (var i = 0; i < 6; i++) {
      c.drawRect(
        Rect.fromLTWH(field.left + field.width * i / 6, field.top, field.width / 12, field.height),
        b.fill(const Color(0xFF8CC768)),
      );
    }
    c.restore();
    c
      ..drawOval(field.deflate(4), b.line(IsoBrush.cream, .9))
      ..drawOval(
        Rect.fromCenter(center: field.center, width: 50, height: 34),
        b.line(const Color(0xB3FFF4E2), .6),
      )
      ..drawRect(
        Rect.fromCenter(center: field.center, width: 26, height: 6),
        b.fill(const Color(0xFFE2C08A)),
      );
    for (final x in [-11.0, 11.0]) {
      c.drawLine(
        field.center + Offset(x, -3),
        field.center + Offset(x, 3),
        b.line(IsoBrush.cream, .7),
      );
    }
  });
  for (final x in [-12.4, 12.4]) {
    final o = iso(field.center.dx + x, field.center.dy);
    for (final d in const [-1.3, 0.0, 1.3]) {
      c.drawLine(o + Offset(d, d * .3), o + Offset(d, d * .3 - 4.6), b.line(IsoBrush.cream, .7));
    }
  }
  final stand = Rect.fromLTWH(r.left + 30, r.top - 4, 40, 8);
  b
    ..box(stand, 6, const Color(0xFFF4EDE2))
    ..south(stand, 6, (w) {
      for (var i = 0; i < 9; i++) {
        c.drawRect(
          Rect.fromLTWH(1.5 + i * 4.2, 1.4, 2.8, 3),
          b.fill(const [Color(0xFF2F6FE0), Color(0xFFDB3515), Color(0xFFF2B21E)][i % 3]),
        );
      }
    })
    ..box(stand.inflate(1.4), 1.2, const Color(0xFF2F6FE0), z: 11, roof: const Color(0xFF5F92EE));
  for (final (x, y) in [
    (r.left + 5, r.top + 8),
    (r.right - 5, r.top + 8),
    (r.left + 5, r.bottom - 6),
    (r.right - 5, r.bottom - 6),
  ]) {
    final foot = iso(x, y), head = iso(x, y, 32);
    c
      ..drawLine(foot, head, b.line(const Color(0xFF6B6382), 1.1))
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: head, width: 8, height: 4),
          const Radius.circular(1),
        ),
        b.fill(const Color(0xFFD9D3E2)),
      );
    if (floodlit || b.lamps > 0) {
      final k = floodlit ? 1.0 : b.lamps * .4;
      c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: head, width: 7, height: 3),
          const Radius.circular(1),
        ),
        b.glow(const Color(0xFFFFF6D8), k),
      );
      if (floodlit) {
        c.drawCircle(
          head,
          13,
          Paint()
            ..shader = RadialGradient(
              colors: [
                const Color(0xFFFFF6D8).withValues(alpha: .5 * b.lamps),
                const Color(0x00FFF6D8),
              ],
            ).createShader(Rect.fromCircle(center: head, radius: 13)),
        );
      }
    }
  }
}

/// Where the bus of a route stands on the plan while it is parked.
Offset _bayOf(int route) => Offset(planSize * (.725 + route * .085), planSize * .862);

/// The bay with its roof and the buses that are in.
void paintBusBay(IsoBrush b, Rect r, List<int> parked) {
  final c = b.canvas;
  b.flat(0, () {
    c.drawRRect(
      RRect.fromRectAndRadius(r, const Radius.circular(5)),
      b.fill(const Color(0xFF85809A)),
    );
    for (var i = 0; i < 4; i++) {
      final x = planSize * (.6825 + i * .085);
      c.drawLine(Offset(x, r.top + 13), Offset(x, r.bottom - 8), b.line(IsoBrush.cream, 1));
    }
  });
  final deck = Rect.fromLTWH(r.left + 4, r.top + 1, r.width - 8, 9);
  for (var i = 0; i < 4; i++) {
    final x = deck.left + 3 + (deck.width - 6) * i / 3;
    c.drawLine(
      iso(x, deck.bottom - 1.5),
      iso(x, deck.bottom - 1.5, 13),
      b.line(const Color(0xFF5B5470), 1.3),
    );
  }
  b
    ..box(
      Rect.fromLTRB(deck.left + 4, deck.top + 2, deck.right - 4, deck.top + 5),
      3,
      const Color(0xFFD9774F),
    )
    ..box(deck, 2.4, const Color(0xFF2E9CCB), z: 13, roof: const Color(0xFF63BFE6));
  for (final i in parked) {
    paintIsoBus(b, _bayOf(i), const Offset(0, 1), busColors[i]);
  }
}
