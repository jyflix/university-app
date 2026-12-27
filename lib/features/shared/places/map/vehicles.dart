import 'dart:math' as math;

import '../../../../core/core.dart';
import 'iso.dart';

/// A campus bus seen from the hill. [toward] is its direction on the plan, one
/// of the four along the streets.
void paintIsoBus(IsoBrush b, Offset at, Offset toward, Color color) {
  const long = 23.0, wide = 9.0, high = 9.5;
  final along = toward.dx.abs() > toward.dy.abs();
  final body = Rect.fromCenter(center: at, width: along ? long : wide, height: along ? wide : long);
  final c = b.canvas;
  final ahead = along ? toward.dx > 0 : toward.dy > 0;
  final glass = b.lamps > .3 ? const Color(0xFFFFE4A3) : const Color(0xFFBFE3F2);
  Paint pane(bool dim) =>
      b.lamps > .3 ? b.glow(glass) : b.fill(dim ? IsoBrush.shade(glass, .2) : glass);

  b.shadow(body, 9);
  // Wheels first, so the skirt covers their tops.
  for (final k in const [.24, .78]) {
    final o = along
        ? iso(body.left + long * k, body.bottom, 1.7)
        : iso(body.right, body.top + long * k, 1.7);
    c
      ..drawOval(
        Rect.fromCenter(center: o, width: 4.2, height: 4.8),
        b.fill(const Color(0xFF241C30)),
      )
      ..drawOval(
        Rect.fromCenter(center: o, width: 1.7, height: 2),
        b.fill(const Color(0xFFD9D3E2)),
      );
  }
  b.box(body, high, color, z: 1.8, roof: IsoBrush.light(color, .45));

  void flank(double w, bool dim) {
    c.drawRect(
      Rect.fromLTRB(0, high * .62, w, high * .76),
      b.fill(dim ? IsoBrush.shade(IsoBrush.cream, .2) : IsoBrush.cream),
    );
    for (var i = 0; i < 5; i++) {
      c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(1.4 + i * (w - 2) / 5, 1.5, (w - 2) / 5 - 1, 3.6),
          const Radius.circular(.6),
        ),
        pane(dim),
      );
    }
  }

  void nose(double w, bool dim, bool front) {
    c.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(1, 1.3, w - 1, front ? 5.6 : 4.4),
        const Radius.circular(.8),
      ),
      pane(dim),
    );
    for (final x in [1.7, w - 1.7]) {
      c.drawCircle(
        Offset(x, high * .82),
        .8,
        b.glow(front ? const Color(0xFFFFF6D6) : const Color(0xFFB81F18)),
      );
    }
  }

  const top = high + 1.8;
  if (along) {
    b
      ..south(body, top, (w) => flank(w, false))
      ..east(body, top, (w) => nose(w, true, ahead));
  } else {
    b
      ..south(body, top, (w) => nose(w, false, ahead))
      ..east(body, top, (w) => flank(w, true));
  }
  // Headlights on the road.
  if (b.lamps > .3) b.pool(at + toward * (long * .5 + 9), 15, strength: .7);
}

/// The striped boom across the road. [open] runs from 0 to 1.
void paintBarrier(IsoBrush b, Offset hinge, double length, double open) {
  final a = open * math.pi * .44;
  final c = b.canvas;
  final foot = iso(hinge.dx, hinge.dy), pivot = iso(hinge.dx, hinge.dy, 5);
  c.drawLine(foot, pivot, b.line(const Color(0xFF3A3448), 2.6));
  final end = iso(hinge.dx + math.cos(a) * length, hinge.dy, 5 + math.sin(a) * length);
  c.drawLine(pivot, end, b.line(IsoBrush.cream, 1.9));
  for (var i = 0; i < 5; i++) {
    c.drawLine(
      Offset.lerp(pivot, end, .06 + i * .2)!,
      Offset.lerp(pivot, end, .15 + i * .2)!,
      b.line(const Color(0xFFDB3515), 1.9),
    );
  }
}
