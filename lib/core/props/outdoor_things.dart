import 'dart:math' as math;

import '../core.dart';
import 'thing_brush.dart';

const _cream = Color(0xFFFFF4E2);
const _iron = Color(0xFF2E2640);
const _steel = Color(0xFFB9C3D0);
const _yellow = Color(0xFFF2B21E);
const _wood = Color(0xFFD6965E);
const _woodDark = Color(0xFFA5683C);

/// Draws the things that break outdoors, the bus and the fence, in the same box
/// as those in a room.
class OutdoorBrush extends ThingBrush {
  OutdoorBrush(super.c, super.light, super.t, super.fault, super.run);

  /// The campus bus from the side with the door. The box shows its front half,
  /// which has everything a driver checks before a trip. The rest goes on to the
  /// left, out of the box.
  void bus() {
    final body = Path()
      ..moveTo(-156, 86)
      ..lineTo(-156, 1)
      ..lineTo(70, 1)
      ..quadraticBezierTo(83, 1, 86.5, 16)
      ..lineTo(95, 53)
      ..quadraticBezierTo(96, 57, 96, 62)
      ..lineTo(96, 86)
      ..close();
    c
      ..drawPath(body, fill(_yellow))
      ..save()
      ..clipPath(body)
      ..drawRect(const Rect.fromLTRB(-156, 0, 96, 7), fill(const Color(0xFFF8D27C)))
      ..drawRect(const Rect.fromLTRB(-156, 54, 96, 66), fill(_cream))
      ..drawRect(const Rect.fromLTRB(-156, 72, 96, 90), fill(const Color(0xFFC08C20)))
      ..restore();
    for (var i = 0; i < 5; i++) {
      _pane(1 - 36.6 * i);
    }
    c.drawPath(
      Path()
        ..moveTo(74, 14)
        ..lineTo(81.5, 14)
        ..lineTo(89.5, 49)
        ..lineTo(74, 49)
        ..close(),
      fill(const Color(0xFFBFE3F2)),
    );
    _aid();
    _extinguisher();
    _door();
    // The lamp lights up when somebody tries it.
    final dark = fault == Fault.lamp;
    final lit = dark ? (beat(2.6) < .07 ? .8 : 0.0) : run;
    if (lit > 0) {
      c.drawPath(
        Path()
          ..moveTo(94, 66)
          ..lineTo(118, 58)
          ..lineTo(118, 86)
          ..lineTo(94, 76)
          ..close(),
        glow(const Color(0xFFFFF0B8).withValues(alpha: .6 * lit)),
      );
    }
    box(88, 65, 96, 77, 3, _cream);
    box(
      89.6,
      66.6,
      95.4,
      75.4,
      2.4,
      Color.lerp(
        dark ? const Color(0xFF6F6880) : const Color(0xFFE4EEF2),
        const Color(0xFFFFE28A),
        lit,
      )!,
    );
    _wheel(const Offset(-108, 85.5), fine: true);
    _wheel(const Offset(20, 85.5));
  }

  void _pane(double x) {
    box(x - 1.6, 12.4, x + 33.6, 50.6, 5, _cream);
    box(x, 14, x + 32, 49, 4, const Color(0xFFBFE3F2));
    c.drawPath(
      Path()
        ..moveTo(x + 4, 49)
        ..lineTo(x + 15, 14)
        ..lineTo(x + 20, 14)
        ..lineTo(x + 9, 49)
        ..close(),
      glow(Colors.white.withValues(alpha: .22)),
    );
  }

  /// The green first-aid box in the window. It stands open when something is
  /// missing from it.
  void _aid() {
    final open = fault == Fault.aid;
    box(7, 33, 29, 50, 2.5, const Color(0xFF1B7F4C));
    about(
      const Offset(7, 33),
      open ? -.55 + math.sin(t * 1.3) * .03 : 0,
      () => box(7, 30, 29, 37, 2.5, const Color(0xFF2A9A60)),
    );
    box(16.3, 38.5, 19.7, 48.5, .6, Colors.white);
    if (!open) box(13, 41.8, 23, 45.2, .6, Colors.white);
  }

  void _extinguisher() => about(
    const Offset(38.5, 20),
    fault == Fault.extinguisher ? .3 + math.sin(t * 1.7) * .06 : 0,
    () {
      c.drawLine(const Offset(38.5, 21), const Offset(43, 20), line(_iron, 1.6));
      box(36.9, 20, 40.1, 25, 1, _iron);
      box(34.8, 24, 42.2, 49, 3, const Color(0xFFD8301F));
      box(34.8, 33, 42.2, 39, 0, _cream);
    },
  );

  /// The door, in two halves that fold away. A broken one sticks half open and
  /// trembles.
  void _door() {
    final open = fault == Fault.door ? .42 + math.sin(t * 23) * (beat(1.9) < .5 ? .02 : 0) : run;
    box(45.4, 12.6, 72.6, 85.4, 3, _cream);
    box(47, 14, 71, 84, 1.5, const Color(0xFF3A3148));
    box(47, 67, 71, 71, 0, const Color(0xFFD9CDB8));
    box(47, 77, 71, 81, 0, const Color(0xFFB9AC97));
    final wide = 11.6 - 8.2 * open;
    for (final x in [47.0, 71 - wide]) {
      box(x, 14, x + wide, 84, 1.6, const Color(0xFFDFA31C));
      if (wide > 5.4) box(x + 1.8, 18, x + wide - 1.8, 66, 1.6, const Color(0xFFBFE3F2));
    }
  }

  void _wheel(Offset at, {bool fine = false}) {
    final flat = !fine && fault == Fault.tyre, hot = !fine && fault == Fault.brakes;
    c
      ..drawPath(
        Path()
          ..addArc(Rect.fromCircle(center: Offset(at.dx, 86), radius: 19), math.pi, math.pi)
          ..close(),
        fill(const Color(0xFF241C30)),
      )
      ..save()
      ..translate(at.dx, 100)
      ..scale(flat ? 1.08 : 1, flat ? .86 : 1)
      ..translate(0, -14.5)
      ..drawCircle(Offset.zero, 14.5, fill(_iron))
      ..drawCircle(Offset.zero, 9, fill(_steel))
      ..drawCircle(Offset.zero, 6.4, fill(const Color(0xFF8D97A8)));
    // The brakes are behind the rim. Bad ones glow.
    if (hot) {
      c.drawCircle(
        Offset.zero,
        7.6,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6
          ..color = Color.lerp(
            const Color(0xFFB3261C),
            const Color(0xFFFF7A3D),
            .5 + .5 * math.sin(t * 4),
          )!,
      );
    }
    for (var i = 0; i < 5; i++) {
      c.drawCircle(Offset.fromDirection(i * math.pi * .4 + run * 5, 4.2), 1.1, fill(_cream));
    }
    c.restore();
    if (hot) {
      for (final (i, a) in const [-2.5, -2.0, -1.1, -.6].indexed) {
        final d = Offset.fromDirection(a), far = 22 + beat(.7, i * .17) * 5;
        c.drawLine(at + d * far, at + d * (far + 5), line(const Color(0xFFD8301F), 1.8));
      }
    }
    if (flat) {
      // The nail, and what still comes out beside it.
      about(const Offset(31, 93), .5, () {
        box(30, 87, 32, 97, .6, _steel);
        box(27.6, 85.4, 34.4, 88, 1, const Color(0xFFDCE3EA));
      });
      for (var i = 0; i < 3; i++) {
        final b = beat(1.5, i * .5);
        c.drawCircle(
          Offset(35 + b * 11, 91 - b * 8),
          1 + b * 2.4,
          glow(Colors.white.withValues(alpha: .8 * (1 - b))),
        );
      }
    }
  }

  /// A fence along a path, with a street light behind it.
  void grounds() {
    _lantern();
    final off = fault == Fault.fence;
    // The path.
    for (final (i, x) in const [56.0, 70.0].indexed) {
      about(
        Offset(x + 6, 100),
        fault == Fault.stone && i == 1 ? -.24 + math.sin(t * 2.1) * .05 : 0,
        () => box(
          x,
          95.6,
          x + 12.6,
          100,
          1.4,
          i == 0 ? const Color(0xFFCDBFB2) : const Color(0xFFB9A899),
        ),
      );
    }
    if (off) {
      // The rail has snapped and one board hangs from its last nail.
      about(const Offset(2, 66), .1, () => box(0, 64, 24, 68, 1, _woodDark));
      box(38, 64, 56, 68, 1, _woodDark);
    } else {
      box(0, 64, 56, 68, 1, _woodDark);
    }
    box(0, 83, 56, 87, 1, _woodDark);
    void board(double x, {double tall = 46, Color color = _wood}) => c.drawPath(
      Path()
        ..moveTo(x, 100)
        ..lineTo(x, 104 - tall)
        ..lineTo(x + 4, 100 - tall)
        ..lineTo(x + 8, 104 - tall)
        ..lineTo(x + 8, 100)
        ..close(),
      fill(color),
    );
    for (final x in const [1.0, 12.0]) {
      board(x);
    }
    if (off) {
      about(
        const Offset(27, 85),
        .62 + math.sin(t * 1.4) * .05,
        () => board(23, color: const Color(0xFFC07F4C)),
      );
    } else {
      board(23);
    }
    board(34);
    board(46, tall: 52, color: const Color(0xFFC07F4C));
    // Grass grows up to it.
    for (final (x, lean) in const [(8.0, -.2), (20.5, .15), (32.0, -.1), (44.5, .2)]) {
      for (final a in const [-.35, 0.0, .3]) {
        c.drawLine(
          Offset(x, 100),
          Offset(x, 100) + Offset.fromDirection(-math.pi / 2 + a + lean + math.sin(t + x) * .05, 8),
          line(const Color(0xFF5E9A4B), 1.6),
        );
      }
    }
  }

  void _lantern() {
    final out = fault == Fault.lantern;
    final lit = out ? (beat(3.1) < .06 ? .8 : 0.0) : math.max(run, light.night ? 1.0 : .25);
    if (lit > 0) {
      c.drawPath(
        Path()
          ..moveTo(49, 15)
          ..lineTo(61, 15)
          ..lineTo(78, 100)
          ..lineTo(32, 100)
          ..close(),
        glow(const Color(0xFFFFE08A).withValues(alpha: .34 * lit)),
      );
    }
    box(69, 12, 73, 100, 1.6, const Color(0xFF3F4A66));
    box(66.6, 88, 75.4, 100, 2, const Color(0xFF2F3850));
    c.drawPath(
      Path()
        ..moveTo(71, 13)
        ..quadraticBezierTo(70, 4, 57, 7),
      line(const Color(0xFF3F4A66), 3),
    );
    about(const Offset(57, 7), out ? .32 + math.sin(t * 1.9) * .05 : 0, () {
      c.drawPath(
        Path()
          ..moveTo(52, 6)
          ..lineTo(58, 6)
          ..lineTo(63, 13)
          ..lineTo(47, 13)
          ..close(),
        fill(const Color(0xFF3F4A66)),
      );
      box(
        48.6,
        12.4,
        61.4,
        16,
        1.8,
        Color.lerp(const Color(0xFF8E8794), const Color(0xFFFFF2C2), lit)!,
      );
    });
  }
}
