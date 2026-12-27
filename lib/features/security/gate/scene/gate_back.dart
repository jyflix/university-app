import 'dart:ui' as ui;

import '../../../../core/core.dart';
import 'gate_layout.dart';

/// What lies behind the bar: the drive up to the clock tower, lawns and trees.
class CampusBeyond extends CustomPainter {
  CampusBeyond(this.gate, this.tone, this.hour);
  final GateLayout gate;
  final SkyTone tone;
  final double hour;

  @override
  void paint(Canvas canvas, Size size) {
    final floor = gate.floor, tall = gate.tall, w = size.width;
    final far = floor - tall * .27;
    final p = Paint();
    paintHills(canvas, size, tone, y: far - 12, seed: 6);
    canvas.drawRect(
      Rect.fromLTRB(0, far, w, size.height),
      p..color = tone.on(const Color(0xFF6DAA5E)),
    );
    paintBlock(
      canvas,
      Rect.fromLTWH(gate.x(.2), far - tall * .2, tall * .42, tall * .21),
      tone,
      const Block(wall: Color(0xFFF1B98C), floors: 2, bays: 5, arches: true, door: false, seed: 3),
      far: .2,
    );
    paintBlock(
      canvas,
      Rect.fromLTWH(gate.x(.86), far - tall * .17, tall * .44, tall * .18),
      tone,
      const Block(wall: Color(0xFFE79A86), floors: 2, bays: 5, door: false, seed: 9),
      far: .22,
    );
    paintClockTower(canvas, Offset(gate.x(.8), far + 1), tall * .52, tone, hour: hour, far: .08);
    paintTree(canvas, Offset(gate.x(.1), far + 3), tall * .3, tone, far: .16, seed: 5);
    paintTree(canvas, Offset(gate.x(1.12), far + 3), tall * .34, tone, far: .16, seed: 8);
    paintTree(canvas, Offset(gate.x(-.24), far + 5), tall * .42, tone, far: .1, seed: 2);
    // The drive, narrow at the tower and as wide as the gate here.
    canvas.drawPath(
      Path()
        ..moveTo(gate.x(.76), far)
        ..lineTo(gate.x(.83), far)
        ..quadraticBezierTo(gate.x(.78), floor - tall * .1, gate.x(.97), floor)
        ..lineTo(gate.x(.03), floor)
        ..quadraticBezierTo(gate.x(.62), floor - tall * .12, gate.x(.76), far)
        ..close(),
      p..color = tone.on(const Color(0xFFE6CDA6)),
    );
    paintGulmohar(canvas, Offset(gate.x(.02), floor - tall * .14), tall * .6, tone, seed: 5);
    if (tone.night > .25) {
      for (final (x, y, h) in [(.62, .19, .28), (.92, .17, .28)]) {
        paintLamp(canvas, Offset(gate.x(x), floor - tall * y), tall * h, tone);
      }
    }
  }

  @override
  bool shouldRepaint(CampusBeyond old) =>
      old.gate != gate || old.tone != tone || (old.hour * 60).floor() != (hour * 60).floor();
}

/// The gate itself: wall, pillars, the iron arch with the name, and the booth
/// with whoever is on duty in the window.
class GateFront extends CustomPainter {
  GateFront(this.gate, this.tone, this.guard);
  final GateLayout gate;
  final SkyTone tone;
  final Face guard;

  double get _lamp => ((tone.night - .2) / .4).clamp(0, 1);

  @override
  void paint(Canvas canvas, Size size) {
    _wall(canvas);
    _road(canvas, size);
    if (_lamp > 0) _light(canvas);
    _arch(canvas);
    _pillar(canvas, gate.left);
    _pillar(canvas, gate.right);
    _booth(canvas);
  }

  void _wall(Canvas c) {
    final floor = gate.floor, high = gate.tall * .3;
    final p = Paint();
    for (final (l, r) in [(-4.0, gate.w * .085), (gate.right, gate.w + 4)]) {
      c
        ..drawRect(
          Rect.fromLTRB(l, floor - high, r, floor + 2),
          p..color = tone.on(const Color(0xFFD98F66)),
        )
        ..drawRect(
          Rect.fromLTRB(l, floor - high - 5, r, floor - high + 2),
          p..color = tone.on(const Color(0xFFF3D9B4)),
        );
    }
  }

  void _road(Canvas c, Size size) {
    final floor = gate.floor, w = size.width;
    final p = Paint();
    c
      ..drawRect(
        Rect.fromLTRB(0, floor, w, size.height),
        p..color = tone.on(const Color(0xFFDACDBD)),
      )
      ..drawPath(
        Path()
          ..moveTo(gate.x(.03), floor)
          ..lineTo(gate.x(.97), floor)
          ..lineTo(gate.x(1.06), floor + 15)
          ..lineTo(gate.x(-.06), floor + 15)
          ..close(),
        p..color = tone.on(const Color(0xFFE6CDA6)),
      )
      ..drawRect(
        Rect.fromLTRB(0, floor + 13, w, size.height),
        p..color = tone.on(const Color(0xFF7B7688)),
      )
      ..drawRect(
        Rect.fromLTRB(0, floor + 12, w, floor + 16),
        p..color = tone.on(const Color(0xFFF3E6D2)),
      );
    final joint = Paint()
      ..color = tone.on(const Color(0xFFBBAC9A))
      ..strokeWidth = 1.3;
    for (var x = 12.0; x < w; x += 38) {
      if (x > gate.x(-.04) && x < gate.x(1.04)) continue;
      c.drawLine(Offset(x, floor + 1), Offset(x - 5, floor + 12), joint);
    }
  }

  /// The lamp over the bar throws a warm pool on the drive.
  void _light(Canvas c) {
    final from = Offset(gate.booth.left - 12, gate.booth.top + 11);
    final at = Offset(gate.x(.56), gate.floor + 6);
    c
      ..drawPath(
        Path()
          ..moveTo(from.dx - 4, from.dy)
          ..lineTo(at.dx - gate.gap * .5, at.dy)
          ..lineTo(at.dx + gate.gap * .42, at.dy)
          ..lineTo(from.dx + 4, from.dy)
          ..close(),
        Paint()
          ..shader = ui.Gradient.linear(from, at, [
            const Color(0xFFFFE2A0).withValues(alpha: .42 * _lamp),
            const Color(0xFFFFE2A0).withValues(alpha: .08 * _lamp),
          ]),
      )
      ..drawOval(
        Rect.fromCenter(center: at, width: gate.gap * 1.02, height: 34),
        Paint()..color = const Color(0xFFFFD98A).withValues(alpha: .4 * _lamp),
      )
      ..drawOval(
        Rect.fromCenter(center: at, width: gate.gap * .66, height: 20),
        Paint()..color = const Color(0xFFFFE9B8).withValues(alpha: .32 * _lamp),
      );
  }

  void _pillar(Canvas c, double x) {
    final floor = gate.floor, tall = gate.tall, half = tall * .082;
    final p = Paint();
    final body = Rect.fromLTRB(x - half, floor - tall, x + half, floor + 5);
    c
      ..drawRect(body, p..color = tone.on(const Color(0xFFC9714C)))
      ..drawRect(
        Rect.fromLTRB(x + half * .25, body.top, x + half, body.bottom),
        p..color = tone.on(const Color(0xFFB05B3B)),
      );
    final joint = Paint()
      ..color = tone.on(const Color(0xFFDE9A76))
      ..strokeWidth = 1.3;
    final row = tall * .068;
    var i = 0;
    for (var y = body.top + row; y < body.bottom - 8; y += row, i++) {
      c.drawLine(Offset(body.left, y), Offset(body.right, y), joint);
      final cut = x + (i.isEven ? -.3 : .32) * half;
      c.drawLine(Offset(cut, y), Offset(cut, y + row), joint);
    }
    // A band of cream stone, the cap, and on top a stone lamp in the shape of
    // a clay one.
    c
      ..drawRect(
        Rect.fromLTRB(x - half - 1.5, floor - tall * .3 - 5, x + half + 1.5, floor - tall * .3 + 2),
        p..color = tone.on(const Color(0xFFF3D9B4)),
      )
      ..drawRRect(
        RRect.fromLTRBR(
          x - half - 5,
          body.top - 7,
          x + half + 5,
          body.top + 2,
          const Radius.circular(2),
        ),
        p..color = tone.on(const Color(0xFFF8E3C2)),
      )
      ..drawRect(
        Rect.fromLTRB(x - half - 2, body.top + 2, x + half + 2, body.top + 5),
        p..color = tone.on(const Color(0xFFDDB98C)),
      )
      ..drawRect(
        Rect.fromLTRB(x - half - 3.5, floor - 6, x + half + 3.5, floor + 6),
        p..color = tone.on(const Color(0xFFE3C3A0)),
      );
  }

  /// The name, in iron, from pillar to pillar.
  void _arch(Canvas c) {
    final half = gate.gap / 2, mid = (gate.left + gate.right) / 2;
    final top = gate.floor - gate.tall * .87;
    final rise = gate.tall * .17, band = gate.tall * .12;
    double at(double k) => top + rise * k * k;
    final iron = tone.on(const Color(0xFF3A3050));
    c.drawPath(
      Path()
        ..moveTo(mid - half, at(1))
        ..quadraticBezierTo(mid, 2 * at(0) - at(1), mid + half, at(1))
        ..lineTo(mid + half, at(1) + band)
        ..quadraticBezierTo(mid, 2 * at(0) - at(1) + band, mid - half, at(1) + band)
        ..close(),
      Paint()..color = iron,
    );
    final bar = Paint()
      ..color = iron
      ..strokeWidth = 1.8
      ..style = PaintingStyle.stroke;
    // Iron leaves in the corners hold the band.
    for (final s in const [-1.0, 1.0]) {
      final o = Offset(mid + s * half, at(1) + band);
      c
        ..drawPath(
          Path()
            ..moveTo(o.dx, o.dy + band * 1.5)
            ..quadraticBezierTo(o.dx - s * 4, o.dy + 4, o.dx - s * half * .32, at(.68) + band),
          bar,
        )
        ..drawCircle(Offset(o.dx - s * 9, o.dy + 3), 3.6, bar);
    }
    const name = 'BANYAN GATE';
    final gilt = Color.lerp(tone.on(const Color(0xFFFFE9C4)), const Color(0xFFFFE9C4), .8)!;
    for (var i = 0; i < name.length; i++) {
      if (name[i] == ' ') continue;
      final k = (i - (name.length - 1) / 2) / (name.length / 2) * .8;
      final p = TextPainter(
        text: TextSpan(
          text: name[i],
          style: T.label.weight(760).width(110).size(band * .8).copyWith(height: 1, color: gilt),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      c
        ..save()
        ..translate(mid + k * half, at(k) + band * .52)
        ..rotate(k * rise * 2 / half);
      p.paint(c, Offset(-p.width / 2, -p.height / 2));
      c.restore();
      p.dispose();
    }
  }

  void _booth(Canvas c) {
    final r = gate.booth, u = r.height;
    final p = Paint();
    final cream = tone.on(const Color(0xFFF9EACF)),
        violet = tone.on(const Color(0xFF7A62B8)),
        deep = tone.on(const Color(0xFF5E4999));
    c
      ..drawRect(r, p..color = cream)
      ..drawRect(Rect.fromLTRB(r.left, r.bottom - u * .2, r.right, r.bottom), p..color = violet)
      ..drawRect(
        Rect.fromLTRB(r.left, r.bottom - u * .2, r.right, r.bottom - u * .175),
        p..color = deep,
      )
      // The roof, with its shadow on the wall.
      ..drawRect(
        Rect.fromLTRB(r.left, r.top, r.right, r.top + 7),
        p..color = tone.on(const Color(0xFFE0CBA6)),
      )
      ..drawPath(
        Path()
          ..moveTo(r.left - 9, r.top + 2)
          ..lineTo(r.left + 5, r.top - 10)
          ..lineTo(r.right, r.top - 10)
          ..lineTo(r.right, r.top + 2)
          ..close(),
        p..color = violet,
      )
      ..drawRect(Rect.fromLTRB(r.left - 9, r.top + 1, r.right, r.top + 4), p..color = deep);

    final pane = Rect.fromLTRB(r.left + 13, r.top + u * .15, r.right - 8, r.top + u * .6);
    c
      ..drawRRect(
        RRect.fromRectAndRadius(pane.inflate(4), const Radius.circular(4)),
        p..color = deep,
      )
      ..drawRect(
        pane,
        p
          ..color = _lamp > 0
              ? Color.lerp(tone.on(const Color(0xFF9CC9D8)), const Color(0xFFFFD98A), _lamp)!
              : tone.on(const Color(0xFF9CC9D8)),
      );
    // Keys on their hooks at the back.
    for (var i = 0; i < 4; i++) {
      final o = Offset(pane.left + 9 + i * 11, pane.top + 8);
      c
        ..drawRect(
          Rect.fromCenter(center: o, width: 2, height: 4),
          p..color = tone.on(const Color(0xFF8A6A3C)),
        )
        ..drawCircle(
          o + Offset(0, 6 + (i % 2) * 2),
          2.4,
          p
            ..color = tone.on(
              const [Color(0xFFDB3515), Color(0xFFF2B21E), Color(0xFF1E9E86), Color(0xFFF2B21E)][i],
            ),
        );
    }
    // Whoever is on duty looks out over the sill.
    final s = pane.height * 1.12;
    c
      ..save()
      ..clipRect(pane)
      ..translate(pane.left + pane.width * .52 - s / 2, pane.bottom - s * .9)
      ..scale(s / 100);
    paintFace(c, guard);
    c
      ..restore()
      ..drawRRect(
        RRect.fromLTRBR(
          pane.left - 9,
          pane.bottom,
          pane.right + 9,
          pane.bottom + 6,
          const Radius.circular(2),
        ),
        p..color = tone.on(const Color(0xFFC08A52)),
      )
      ..drawRect(
        Rect.fromLTRB(pane.left - 5, pane.bottom + 6, pane.right + 5, pane.bottom + 9),
        p..color = tone.on(const Color(0xFF8F6136)),
      );

    // The lamp on its arm, over the bar.
    final head = Offset(r.left - 12, r.top + 8);
    c.drawPath(
      Path()
        ..moveTo(r.left + 2, r.top + 14)
        ..quadraticBezierTo(r.left - 4, r.top - 3, head.dx, head.dy - 3),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..color = tone.on(const Color(0xFF3A3050)),
    );
    if (_lamp > 0) {
      c
        ..drawCircle(
          head + const Offset(0, 3),
          26,
          Paint()
            ..shader = ui.Gradient.radial(head + const Offset(0, 3), 26, [
              const Color(0xFFFFE2A0).withValues(alpha: .7 * _lamp),
              const Color(0x00FFE2A0),
            ]),
        )
        ..drawCircle(head + const Offset(0, 3), 4, p..color = const Color(0xFFFFF6D6));
    }
    c.drawPath(
      Path()
        ..moveTo(head.dx - 8, head.dy + 2)
        ..quadraticBezierTo(head.dx, head.dy - 10, head.dx + 8, head.dy + 2)
        ..close(),
      p..color = tone.on(const Color(0xFF3A3050)),
    );
  }

  @override
  bool shouldRepaint(GateFront old) => old.gate != gate || old.tone != tone || old.guard != guard;
}
