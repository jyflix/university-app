import 'dart:math' as math;
import 'dart:ui' as ui;

import '../../../core/core.dart';
import 'house_layout.dart';

/// The colours of Kaveri House, the same as on the campus map.
abstract final class HouseColor {
  static const wall = Color(0xFF7FC4C0);
  static const cream = Color(0xFFFFF4E2);
  static const shutter = Color(0xFF1D7470);
  static const shutterDark = Color(0xFF125552);
  static const shade = Color(0xFF2A1A3E);
  static const lamp = Color(0xFFFFCB7A);
}

/// Everything about the house that stands still: hills, walls, roof, stairs,
/// the way in and the garden. Windows and people are painted over it.
class HousePainter extends CustomPainter {
  HousePainter(this.layout, this.tone);
  final HouseLayout layout;
  final SkyTone tone;

  final _p = Paint();
  Paint _fill(Color c) => _p..color = tone.on(c);

  @override
  void paint(Canvas canvas, Size size) {
    final l = layout;
    paintHills(canvas, size, tone, y: l.ground - math.min(46, l.storey * .9), seed: 8);
    paintTree(
      canvas,
      Offset(size.width - 7, l.ground + 2),
      l.storey * .9 + 26,
      tone,
      far: .22,
      seed: 3,
    );
    _roof(canvas, l);
    _wall(canvas, l);
    _stairs(canvas, l);
    _garden(canvas, size, l);
    _porch(canvas, l);
  }

  void _wall(Canvas canvas, HouseLayout l) {
    final wall = Rect.fromLTRB(-4, l.top, l.right, l.ground);
    canvas
      ..drawRect(wall, _fill(HouseColor.wall))
      ..drawRect(
        Rect.fromLTRB(l.right - 7, l.top, l.right, l.ground),
        _fill(Color.lerp(HouseColor.wall, HouseColor.shade, .24)!),
      );
    // The top floors catch more of the sky.
    if (tone.night < .6) {
      canvas.drawRect(
        wall,
        Paint()
          ..shader = ui.Gradient.linear(wall.topLeft, wall.bottomLeft, [
            HouseColor.cream.withValues(alpha: .16 * (1 - tone.night)),
            HouseColor.cream.withValues(alpha: 0),
          ]),
      );
    }
    final thick = math.max(2.4, l.storey * .055);
    for (var f = 1; f <= HostelStore.floors; f++) {
      final y = l.slab(f);
      canvas
        ..drawRect(Rect.fromLTRB(-4, y, l.right + 2, y + thick), _fill(HouseColor.cream))
        ..drawRect(
          Rect.fromLTRB(-4, y + thick, l.right, y + thick * 1.9),
          _p..color = tone.on(HouseColor.shade).withValues(alpha: .16),
        );
      for (var i = 0; i < HostelStore.roomsPerFloor; i++) {
        _lintel(canvas, l, l.window(f, i));
      }
    }
    canvas.drawRect(
      Rect.fromLTRB(-4, l.slab(1) + thick, l.right, l.ground),
      _fill(const Color(0xFFB65F49)),
    );
    // Parapet.
    canvas
      ..drawRect(Rect.fromLTRB(-4, l.top - 6, l.right + 3, l.top + 1), _fill(HouseColor.cream))
      ..drawRect(
        Rect.fromLTRB(-4, l.top + 1, l.right, l.top + 3.4),
        _p..color = tone.on(HouseColor.shade).withValues(alpha: .2),
      );
  }

  /// The little concrete shade every window here has against the rain.
  void _lintel(Canvas canvas, HouseLayout l, Rect w) {
    final deep = math.max(2.0, l.storey * .035);
    final y = w.top - deep - 2;
    canvas
      ..drawRect(Rect.fromLTRB(w.left - 4, y, w.right + 4, y + deep), _fill(HouseColor.cream))
      ..drawPath(
        Path()
          ..moveTo(w.left - 4, y + deep)
          ..lineTo(w.right + 4, y + deep)
          ..lineTo(w.right + 6, y + deep * 2.4)
          ..lineTo(w.left, y + deep * 2.4)
          ..close(),
        _p..color = tone.on(HouseColor.shade).withValues(alpha: .18),
      );
  }

  void _roof(Canvas canvas, HouseLayout l) {
    final y = l.top - 5;
    // Two water tanks on their stands.
    for (final (at, r) in [(l.bay(1), 9.5), (l.bay(1) + 23, 7.5)]) {
      canvas
        ..drawRect(
          Rect.fromLTRB(at - r * .8, y - 4, at + r * .8, y),
          _fill(const Color(0xFFB9A18E)),
        )
        ..drawRRect(
          RRect.fromLTRBR(at - r, y - 4 - r * 1.35, at + r, y - 4, const Radius.circular(2.5)),
          _fill(const Color(0xFF3B3548)),
        )
        ..drawRRect(
          RRect.fromLTRBR(
            at - r * .5,
            y - 6.5 - r * 1.35,
            at + r * .5,
            y - 3 - r * 1.35,
            const Radius.circular(1.6),
          ),
          _fill(const Color(0xFF5A5270)),
        )
        ..drawRect(
          Rect.fromLTRB(at - r * .72, y - 4 - r * 1.1, at - r * .4, y - 6),
          _fill(const Color(0xFF6B6382)),
        );
    }
    // The stairs come out on the roof.
    final s = l.stairs;
    canvas
      ..drawRect(Rect.fromLTRB(s.left, s.top, s.right, l.top), _fill(const Color(0xFFD9EDE6)))
      ..drawRect(Rect.fromLTRB(s.left - 3, s.top - 4, s.right + 3, s.top), _fill(HouseColor.cream));
  }

  void _stairs(Canvas canvas, HouseLayout l) {
    final s = l.stairs;
    canvas
      ..drawRect(
        Rect.fromLTRB(s.left, l.top - 6, s.right, l.ground),
        _fill(const Color(0xFFD9EDE6)),
      )
      ..drawRect(
        Rect.fromLTRB(s.right - 4, s.top, s.right, l.ground),
        _fill(const Color(0xFFA9CDC6)),
      );
    final glow = Color.lerp(
      tone.on(const Color(0xFF6FA5A5)),
      const Color(0xFFE9B567),
      ((tone.night - .1) / .5).clamp(0, 1),
    )!;
    final deep = Color.lerp(glow, HouseColor.shade, .32)!;
    for (var f = 1; f <= HostelStore.floors; f++) {
      final w = landing(l, f);
      canvas
        ..drawRect(w.inflate(1.8), _fill(HouseColor.cream))
        ..drawRect(w, _p..color = glow);
      // The flight of stairs inside, going up to the right.
      final steps = Path()..moveTo(w.left, w.bottom);
      const n = 5;
      for (var i = 0; i < n; i++) {
        final x = w.left + w.width * (i + 1) / n, up = w.bottom - w.height * .74 * (i + 1) / n;
        steps
          ..lineTo(w.left + w.width * i / n, up)
          ..lineTo(x, up);
      }
      canvas.drawPath(
        steps
          ..lineTo(w.right, w.bottom)
          ..close(),
        _p..color = deep,
      );
    }
  }

  /// The opening in the wall of the stairs on [floor], through which somebody
  /// who climbs can be seen.
  static Rect landing(HouseLayout l, int floor) {
    final w = l.window(floor, 0);
    final s = l.stairs;
    return Rect.fromLTRB(s.left + s.width * .16, w.top, s.right - s.width * .2, l.slab(floor));
  }

  /// The way in, where the lowest flight of stairs begins.
  static Rect doorOf(HouseLayout l) => Rect.fromLTRB(
    l.stairs.left + 7,
    l.slab(1) - l.storey * .1 - math.min(l.windowTall, 60) + 8,
    l.stairs.right - 7,
    l.ground,
  );

  void _garden(Canvas canvas, Size size, HouseLayout l) {
    final g = l.ground;
    canvas
      ..drawPath(
        Path()
          ..moveTo(0, g - 1)
          ..quadraticBezierTo(size.width * .5, g + 2, size.width, g - 2)
          ..lineTo(size.width, size.height)
          ..lineTo(0, size.height)
          ..close(),
        _fill(const Color(0xFF5E9C57)),
      )
      ..drawPath(
        Path()
          ..moveTo(l.stairs.left - 3, g)
          ..lineTo(l.stairs.right + 3, g)
          ..quadraticBezierTo(l.stairs.right + 16, g + 24, l.stairs.right + 58, size.height)
          ..lineTo(l.stairs.left - 34, size.height)
          ..quadraticBezierTo(l.stairs.left - 12, g + 24, l.stairs.left - 3, g)
          ..close(),
        _fill(const Color(0xFFE6C9A0)),
      );
    // A low hedge on both sides of the door.
    final d = Dice(12);
    final hedge = _fill(const Color(0xFF3E8250));
    for (var x = -2.0; x < l.right; x += 7.5) {
      if ((x - l.stairs.center.dx).abs() < l.pitch * .95) continue;
      canvas.drawCircle(Offset(x, g - 1.5), 4.6 + d.unit() * 2, hedge);
    }
    final dot = _fill(const Color(0xFFF6A9C8));
    for (var x = 4.0; x < l.right; x += 17) {
      if ((x - l.stairs.center.dx).abs() < l.pitch) continue;
      canvas.drawCircle(Offset(x + d.unit() * 9, g - 3.5 + d.unit() * 3), 1.3, dot);
    }
    _bicycle(canvas, Offset(l.bay(5) - 2, g + 11), const Color(0xFFDB3515));
    _bicycle(canvas, Offset(l.bay(6) - 5, g + 12), const Color(0xFFF2B21E));
  }

  /// A parked bicycle. [at] is the point on the ground between the wheels.
  void _bicycle(Canvas canvas, Offset at, Color color) {
    const r = 6.2, half = 9.0;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 1.5
      ..color = tone.on(const Color(0xFF2F2A3D));
    final back = at + const Offset(-half, -r), front = at + const Offset(half, -r);
    final hub = at + const Offset(-.5, -r + 1),
        seat = at + const Offset(-3.6, -r - 9),
        head = at + const Offset(6, -r - 9);
    canvas
      ..drawCircle(back, r, line)
      ..drawCircle(front, r, line)
      ..drawPath(
        Path()
          ..moveTo(back.dx, back.dy)
          ..lineTo(hub.dx, hub.dy)
          ..lineTo(head.dx, head.dy)
          ..lineTo(seat.dx + .6, seat.dy + 1.5)
          ..lineTo(back.dx, back.dy)
          ..moveTo(hub.dx, hub.dy)
          ..lineTo(seat.dx, seat.dy)
          ..moveTo(front.dx, front.dy)
          ..lineTo(head.dx - .8, head.dy - 3),
        line
          ..strokeWidth = 1.9
          ..color = tone.on(color),
      )
      ..drawLine(
        seat + const Offset(-3, -1),
        seat + const Offset(2.6, -1),
        line
          ..strokeWidth = 2.4
          ..color = tone.on(const Color(0xFF2F2A3D)),
      )
      ..drawLine(
        head + const Offset(-1, -3),
        head + const Offset(3.4, -4.6),
        line..strokeWidth = 1.7,
      );
  }

  void _porch(Canvas canvas, HouseLayout l) {
    final s = l.stairs, g = l.ground;
    final door = doorOf(l), top = door.top - 6;
    final curve = Radius.circular(door.width / 2);
    final arch = RRect.fromRectAndCorners(door, topLeft: curve, topRight: curve);
    canvas
      ..drawRect(Rect.fromLTRB(s.left - 2, top, s.right + 2, g), _fill(const Color(0xFFF3E4CB)))
      ..drawRRect(arch.inflate(2), _fill(HouseColor.cream))
      ..drawRRect(
        arch,
        _p
          ..color = Color.lerp(
            tone.on(const Color(0xFF7C4531)),
            const Color(0xFFFFC46B),
            (tone.night * 1.2).clamp(0, 1),
          )!,
      )
      ..drawRect(
        Rect.fromLTRB(door.center.dx - .6, door.top + 1, door.center.dx + .6, g),
        _p..color = tone.on(HouseColor.shade).withValues(alpha: .4),
      );
    // Canopy, pillars and two steps.
    canvas
      ..drawRRect(
        RRect.fromLTRBR(s.left - 9, top - 4, s.right + 9, top + 2, const Radius.circular(1.6)),
        _fill(const Color(0xFFC9523A)),
      )
      ..drawRect(Rect.fromLTRB(s.left - 6, top + 2, s.left - 2.6, g), _fill(HouseColor.cream))
      ..drawRect(Rect.fromLTRB(s.right + 2.6, top + 2, s.right + 6, g), _fill(HouseColor.cream))
      ..drawRRect(
        RRect.fromLTRBR(s.left - 9, g - 3.4, s.right + 9, g + 1, const Radius.circular(1)),
        _fill(const Color(0xFFF7E6CC)),
      )
      ..drawRRect(
        RRect.fromLTRBR(s.left - 12, g + 1, s.right + 12, g + 5, const Radius.circular(1)),
        _fill(const Color(0xFFDDBE9B)),
      );
    if (tone.night > .15) {
      final at = Offset(s.center.dx, g + 4);
      final k = ((tone.night - .15) / .5).clamp(0.0, 1.0);
      canvas
        ..save()
        ..translate(at.dx, at.dy)
        ..scale(1, .36)
        ..drawCircle(
          Offset.zero,
          62,
          Paint()
            ..shader = ui.Gradient.radial(Offset.zero, 62, [
              HouseColor.lamp.withValues(alpha: .55 * k),
              HouseColor.lamp.withValues(alpha: 0),
            ]),
        )
        ..restore();
    }
  }

  @override
  bool shouldRepaint(HousePainter old) => old.layout != layout || old.tone != tone;
}
