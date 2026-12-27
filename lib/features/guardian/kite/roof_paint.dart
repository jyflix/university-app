import 'dart:math' as math;
import 'dart:ui' as ui;

import '../../../core/core.dart';

/// Where things on the guardian's roof are, worked out from the size of the
/// scene.
@immutable
class RoofPlan {
  RoofPlan(this.size, {required this.night, required double sky})
    : wall = size.height - math.min(52, size.height * .125),
      man = math.min(math.min(172, size.height * .4), size.height - sky - 10),
      fit = (size.height / 455).clamp(.76, 1);
  final Size size;

  /// At night the kite is down, and the guardian holds a glass of tea.
  final bool night;

  /// Top of the parapet.
  final double wall;

  /// Height of the part of the guardian that can be seen.
  final double man;

  /// On a short scene the town is built smaller, so the kite keeps its sky.
  final double fit;

  /// Top of the highest roof in town. The kite and its tail stay above it.
  double get roofs => wall - 58 * fit;

  /// Middle of the guardian's head.
  Offset get head => Offset(math.max(man * .3, size.width * .13), size.height - man * .81);

  /// The hand that holds the string. At night it holds a glass of tea.
  Offset get hand =>
      night ? head + Offset(man * .42, man * .4) : head + Offset(man * .355, -man * .1);

  /// The wooden reel standing on the parapet.
  Offset get reel => Offset(head.dx + man * .56, wall - 11);

  /// The hostel on the far hill.
  Rect get hostel => Rect.fromLTWH(size.width * .85, size.height * .712, 42, 20);

  /// The student's window in the hostel.
  Offset get window => hostel.topLeft + const Offset(16.5, 7);

  @override
  bool operator ==(Object other) =>
      other is RoofPlan && other.size == size && other.man == man && other.night == night;

  @override
  int get hashCode => Object.hash(size, man, night);
}

/// The town beyond the guardian's roof, and the campus on the hill behind it.
class TownPainter extends CustomPainter {
  TownPainter({
    required this.plan,
    required this.hour,
    required this.dim,
    required this.home,
    required this.blink,
  }) : super(repaint: blink);
  final RoofPlan plan;
  final double hour;
  final double dim;

  /// Whether the student is in their room. Then the lamp in the window is on.
  final bool home;

  /// Runs from 0 to 1 while the lamp in the student's window blinks, in answer
  /// to a good night.
  final Animation<double> blink;

  @override
  void paint(Canvas canvas, Size size) {
    final tone = SkyTone.at(hour, dim: dim);
    final w = size.width, h = size.height;
    paintHills(canvas, size, tone, y: h * .83, seed: 11, layers: 3);
    _campus(canvas, tone);
    paintTree(canvas, Offset(w * .33, h * .87), 54, tone, far: .22, seed: 3);
    paintTree(canvas, Offset(w * .995, h * .87), 62, tone, far: .2, seed: 6);

    // Two rows of flat roofs, the nearer one larger and clearer.
    final back = <(double, double, double, int)>[
      (.0, .16, 44, 0xFFE9B9A0),
      (.15, .13, 58, 0xFFCFE0C8),
      (.27, .17, 40, 0xFFF0CF8B),
      (.43, .14, 52, 0xFFB9D6DA),
      (.56, .16, 38, 0xFFE8A78F),
      (.71, .15, 50, 0xFFF3DDB8),
      (.85, .16, 42, 0xFFC7B6DC),
    ];
    for (final (i, (x, width, tall, wall)) in back.indexed) {
      _house(
        canvas,
        Rect.fromLTRB(w * x, plan.wall - tall * plan.fit, w * (x + width), h),
        tone,
        Color(wall),
        far: .2,
        seed: i + 3,
        extra: i % 3,
        floor: 23 * plan.fit,
      );
    }
    final front = <(double, double, double, int)>[
      (.3, .2, 24, 0xFF7FB7A6),
      (.485, .25, 32, 0xFFE58B6B),
      (.72, .3, 23, 0xFFF2C063),
    ];
    for (final (i, (x, width, tall, wall)) in front.indexed) {
      _house(
        canvas,
        Rect.fromLTRB(w * x, plan.wall - tall * plan.fit, w * (x + width), h),
        tone,
        Color(wall),
        far: .04,
        seed: i + 17,
        extra: i == 1 ? 3 : 4,
        floor: 30 * plan.fit,
      );
    }
  }

  void _campus(Canvas canvas, SkyTone tone) {
    final r = plan.hostel;
    paintTree(
      canvas,
      r.bottomLeft + const Offset(-22, 5),
      22,
      tone,
      far: .4,
      seed: 2,
      leaf: const Color(0xFFD0442A),
    );
    paintClockTower(canvas, r.bottomLeft + const Offset(-9, 5), 46, tone, hour: hour, far: .3);
    paintBlock(
      canvas,
      r,
      tone,
      const Block(wall: Color(0xFFF1B98C), floors: 3, bays: 6, door: false, lit: .3, seed: 6),
      far: .24,
    );
    paintTree(canvas, r.bottomRight + const Offset(4, 6), 24, tone, far: .35, seed: 5);
    if (!home || tone.night < .3) return;
    final wave = blink.value <= 0 || blink.value >= 1
        ? 0.0
        : (math.sin(blink.value * math.pi * 6 - math.pi / 2) + 1) / 2;
    final on = 1 - wave * .92;
    final c = plan.window;
    canvas
      ..drawCircle(
        c,
        30,
        Paint()
          ..shader = ui.Gradient.radial(c, 30, [
            const Color(0xFFFFD27A).withValues(alpha: .85 * tone.night * on),
            const Color(0x00FFD27A),
          ]),
      )
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: c, width: 6.4, height: 7.4),
          const Radius.circular(1.4),
        ),
        Paint()..color = Color.lerp(const Color(0xFF6B5A66), const Color(0xFFFFF2CC), on)!,
      );
  }

  /// A flat roof with a low wall round it and whatever people keep up there.
  void _house(
    Canvas canvas,
    Rect r,
    SkyTone tone,
    Color wall, {
    required double far,
    required int seed,
    required int extra,
    required double floor,
  }) {
    final p = Paint();
    final face = tone.haze(wall, far);
    final shade = tone.haze(Color.lerp(wall, const Color(0xFF2A1A3E), .2)!, far);
    final lip = tone.haze(const Color(0xFFFFF4E2), far + .04);
    Color far_(int c) => tone.haze(Color(c), far);
    final s = floor / 23;
    // Things on the roof first, so they stand behind its wall.
    if (extra == 0 || extra == 3) {
      final x = r.left + r.width * .62;
      final legs = Paint()
        ..color = far_(0xFF6C6172)
        ..strokeWidth = 1.6 * s;
      final tank = Rect.fromLTWH(x, r.top - 21 * s, 20 * s, 15 * s);
      canvas
        ..drawLine(tank.bottomLeft + Offset(3 * s, 0), Offset(tank.left + 3 * s, r.top), legs)
        ..drawLine(tank.bottomRight - Offset(3 * s, 0), Offset(tank.right - 3 * s, r.top), legs)
        ..drawRRect(
          RRect.fromRectAndRadius(tank, Radius.circular(3 * s)),
          p..color = far_(0xFF2F2B3A),
        )
        ..drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(tank.center.dx - 4 * s, tank.top - 3 * s, 8 * s, 4 * s),
            Radius.circular(1.5 * s),
          ),
          p..color = far_(0xFF2F2B3A),
        )
        ..drawRect(
          Rect.fromLTWH(tank.left + 2 * s, tank.top + 4.5 * s, tank.width - 4 * s, 1.4 * s),
          p..color = far_(0xFF585267),
        )
        ..drawRect(
          Rect.fromLTWH(tank.left + 2 * s, tank.top + 9 * s, tank.width - 4 * s, 1.4 * s),
          p..color = far_(0xFF585267),
        );
    }
    if (extra == 1 || extra == 4) {
      final hut = Rect.fromLTWH(r.left + r.width * .1, r.top - 17 * s, 22 * s, 18 * s);
      canvas
        ..drawRect(hut, p..color = face)
        ..drawRect(
          Rect.fromLTRB(hut.right - 5 * s, hut.top, hut.right, hut.bottom),
          p..color = shade,
        )
        ..drawRect(
          Rect.fromLTRB(hut.left - 2, hut.top - 2, hut.right + 2, hut.top + 1),
          p..color = lip,
        )
        ..drawRect(
          Rect.fromLTWH(hut.left + 5 * s, hut.top + 6 * s, 7 * s, 12 * s),
          p..color = far_(0xFF3F7F86),
        );
    }
    if (extra == 2) {
      final x = r.left + r.width * .3;
      final rod = Paint()
        ..color = far_(0xFF6C6172)
        ..strokeWidth = 1.4
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(Offset(x, r.top), Offset(x, r.top - 24 * s), rod);
      for (var i = 0; i < 3; i++) {
        final y = r.top - (23 - i * 4) * s, half = (8 - i * 1.5) * s;
        canvas.drawLine(Offset(x - half, y), Offset(x + half, y), rod);
      }
    }
    canvas
      ..drawRect(r, p..color = face)
      ..drawRect(Rect.fromLTRB(r.right - r.width * .13, r.top, r.right, r.bottom), p..color = shade)
      ..drawRect(
        Rect.fromLTRB(r.left - 1.5, r.top - 1.5, r.right + 1.5, r.top + 2 * s),
        p..color = lip,
      );
    final d = Dice(seed * 31);
    final n = math.max(2, (r.width / (18 * s)).floor());
    for (var i = 0; i < n; i++) {
      final lit = d.chance(.5) && tone.night > .2;
      final pane = Rect.fromLTWH(r.left + r.width * (i + .28) / n, r.top + 8 * s, 7 * s, 10 * s);
      canvas
        ..drawRect(pane.inflate(1.2), p..color = lip)
        ..drawRect(
          pane,
          p
            ..color = lit
                ? Color.lerp(far_(0xFF7FA9B8), const Color(0xFFFFD78A), tone.night)!
                : far_(0xFF6E9FB0),
        );
    }
  }

  @override
  bool shouldRepaint(TownPainter old) =>
      old.hour != hour || old.dim != dim || old.home != home || old.plan != plan;
}

/// The guardian's own roof: washing on a line, the parapet, a cat, and the
/// guardian from behind, holding the string.
class RoofPainter extends CustomPainter {
  RoofPainter({required this.plan, required this.hour, required this.dim, required this.time})
    : super(repaint: time);
  final RoofPlan plan;
  final double hour;
  final double dim;
  final ValueNotifier<double> time;

  @override
  void paint(Canvas canvas, Size size) {
    final tone = SkyTone.at(hour, dim: dim);
    _washing(canvas, tone);
    _parapet(canvas, tone);
    _cat(canvas, Offset(size.width * .905, plan.wall), tone);
    _reel(canvas, plan.reel, tone);
    _man(canvas, tone);
  }

  /// Washing on a line, one roof further on. At night it is gone.
  void _washing(Canvas canvas, SkyTone tone) {
    if (plan.night) return;
    final w = plan.size.width;
    final t = time.value;
    final u = plan.fit;
    final a = Offset(w * .36, plan.wall - 42 * u), b = Offset(w * .66, plan.wall - 45 * u);
    final pole = Paint()
      ..color = tone.on(const Color(0xFF7A5A3E))
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(a, Offset(a.dx, plan.wall), pole);
    canvas.drawLine(b, Offset(b.dx, plan.wall), pole);
    Offset line(double k) => Offset.lerp(a, b, k)! + Offset(0, math.sin(k * math.pi) * 5);
    final rope = Path()..moveTo(a.dx, a.dy);
    for (var i = 1; i <= 12; i++) {
      final o = line(i / 12);
      rope.lineTo(o.dx, o.dy);
    }
    canvas.drawPath(
      rope,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = tone.on(const Color(0xFF4A3A52)),
    );
    const cloths = [
      (.07, .19, 21.0, 0xFF2F8F86, 0xFFFFF4E2),
      (.3, .14, 16.0, 0xFFFFF4E2, 0xFFD65A9E),
      (.48, .22, 23.0, 0xFFD8472F, 0xFFF9C74A),
      (.75, .15, 15.0, 0xFF6C8FD6, 0xFFFFF4E2),
    ];
    for (final (i, (x, width, drop, color, band)) in cloths.indexed) {
      final p = line(x), q = line(x + width);
      double blow(double depth, double phase) =>
          (4 + 4 * math.sin(t * 2.2 + i * 1.3 - phase)) * depth;
      final foot = Offset(blow(1, .8), drop * u - 1.5 + 1.6 * math.sin(t * 2.6 + i));
      Path cloth(double top, double bottom) {
        Offset at(Offset o, double k) => o + Offset(blow(k * k, .8 * k), foot.dy * k);
        final l = at(p, top), r = at(q, top), rb = at(q, bottom), lb = at(p, bottom);
        final sag = math.sin(t * 2.4 + i * 2) * 2.4;
        return Path()
          ..moveTo(l.dx, l.dy)
          ..lineTo(r.dx, r.dy)
          ..quadraticBezierTo((r.dx + rb.dx) / 2 - 2, (r.dy + rb.dy) / 2, rb.dx, rb.dy)
          ..quadraticBezierTo((rb.dx + lb.dx) / 2, rb.dy + 2.5 + sag, lb.dx, lb.dy)
          ..quadraticBezierTo((l.dx + lb.dx) / 2 - 2, (l.dy + lb.dy) / 2, l.dx, l.dy)
          ..close();
      }

      canvas
        ..drawPath(cloth(0, 1), Paint()..color = tone.on(Color(color)))
        ..drawPath(cloth(.68, .84), Paint()..color = tone.on(Color(band)));
    }
  }

  void _parapet(Canvas canvas, SkyTone tone) {
    final w = plan.size.width, h = plan.size.height, y = plan.wall;
    final p = Paint();
    const plaster = Color(0xFFDC8A5C);
    canvas
      ..drawRect(Rect.fromLTRB(0, y, w, h), p..color = tone.on(plaster))
      ..drawRect(
        Rect.fromLTRB(0, y + 6, w, y + 10),
        p..color = tone.on(Color.lerp(plaster, const Color(0xFF2A1A3E), .26)!),
      )
      ..drawRect(Rect.fromLTRB(0, y - 3, w, y + 6), p..color = tone.on(const Color(0xFFFFF1DC)));
    // Openings in the shape of petals, as on every roof in town.
    final hole = p..color = tone.on(Color.lerp(plaster, const Color(0xFF2A1A3E), .4)!);
    final cy = (y + 10 + h) / 2 + 1;
    final r = math.min(11.0, (h - y - 20) / 2);
    final step = r * 3.3;
    for (var x = w - r * 2; x > plan.head.dx; x -= step) {
      for (var k = 0; k < 4; k++) {
        final a = k * math.pi / 2;
        final c = Offset(x + math.cos(a) * r * .55, cy + math.sin(a) * r * .55);
        canvas.drawCircle(c, r * .4, hole);
      }
    }
  }

  void _cat(Canvas canvas, Offset at, SkyTone tone) {
    final t = time.value;
    final coat = Paint()..color = tone.on(const Color(0xFF3B3246));
    final breath = math.sin(t * 1.4) * .5;
    canvas
      ..save()
      ..translate(at.dx, at.dy - 2)
      ..drawOval(Rect.fromLTRB(-15, -12 - breath, 13, 2), coat)
      ..drawCircle(const Offset(-14, -9), 6.4, coat)
      ..drawPath(
        Path()
          ..addPolygon(const [Offset(-20, -11), Offset(-19.4, -18.4), Offset(-14.6, -14.6)], true)
          ..addPolygon(const [Offset(-13.4, -14.8), Offset(-9, -18.6), Offset(-8, -11)], true),
        coat,
      );
    final flick = math.sin(t * 1.1) * 5 * (math.sin(t * .4) > 0 ? 1 : .3);
    canvas
      ..drawPath(
        Path()
          ..moveTo(10, -2)
          ..cubicTo(20, 0, 17 + flick * .4, 12, 13 + flick, 19),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round
          ..color = coat.color,
      )
      ..restore();
  }

  void _reel(Canvas canvas, Offset at, SkyTone tone) {
    final p = Paint();
    final wood = tone.on(const Color(0xFF9A6235)), dark = tone.on(const Color(0xFF6E4322));
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: at, width: 5, height: 26),
          const Radius.circular(2.5),
        ),
        p..color = dark,
      )
      ..drawRect(
        Rect.fromCenter(center: at + const Offset(0, 1), width: 17, height: 12),
        p..color = tone.on(const Color(0xFFE0482E)),
      )
      ..drawRect(
        Rect.fromCenter(center: at + const Offset(5.5, 1), width: 6, height: 12),
        p..color = tone.on(const Color(0xFFB3260C)),
      )
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: at + const Offset(0, -6), width: 22, height: 4),
          const Radius.circular(2),
        ),
        p..color = wood,
      )
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: at + const Offset(0, 8), width: 22, height: 4),
          const Radius.circular(2),
        ),
        p..color = wood,
      );
  }

  void _man(Canvas canvas, SkyTone tone) {
    final u = plan.man / 100;
    final t = time.value;
    final c = plan.head;
    final p = Paint();
    const skin = Color(0xFFCB9163), knit = Color(0xFF7B8A3A), hair = Color(0xFF938D99);
    Color on(Color x) => tone.on(x);
    final knitShade = Color.lerp(knit, const Color(0xFF1C1726), .24)!;
    final nod = math.sin(t * .7) * .35 * u;
    final shoulder = c + Offset(22 * u, 27 * u);
    final hand = plan.hand;

    // Right arm: up to the string, or resting with a glass of tea.
    final night = plan.night;
    final elbow = night ? shoulder + Offset(8 * u, 22 * u) : shoulder + Offset(17 * u, -8 * u);
    final sleeve = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 13.5 * u
      ..color = on(knitShade);
    final wrist = Offset.lerp(elbow, hand, .74)!;
    canvas
      ..drawLine(
        Offset.lerp(elbow, hand, .6)!,
        hand,
        Paint()
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 7.4 * u
          ..color = on(const Color(0xFFB87E54)),
      )
      ..drawPath(
        Path()
          ..moveTo(shoulder.dx - 4 * u, shoulder.dy + 3 * u)
          ..lineTo(elbow.dx, elbow.dy)
          ..lineTo(wrist.dx, wrist.dy),
        sleeve,
      )
      ..drawCircle(hand, 5.2 * u, p..color = on(skin));
    if (night) _tea(canvas, hand, u, tone, t);

    // Back and shoulders.
    final body = Path()
      ..moveTo(c.dx - 34 * u, plan.size.height + 4)
      ..cubicTo(
        c.dx - 35 * u,
        c.dy + 40 * u,
        c.dx - 29 * u,
        c.dy + 24 * u,
        c.dx - 9 * u,
        c.dy + 18 * u,
      )
      ..lineTo(c.dx + 9 * u, c.dy + 18 * u)
      ..cubicTo(
        c.dx + 29 * u,
        c.dy + 23 * u,
        c.dx + 33 * u,
        c.dy + 36 * u,
        c.dx + 33 * u,
        plan.size.height + 4,
      )
      ..close();
    canvas
      ..drawPath(body, p..color = on(knit))
      ..save()
      ..clipPath(body)
      ..drawRect(
        Rect.fromLTRB(c.dx + 12 * u, c.dy, c.dx + 60 * u, plan.size.height + 4),
        p..color = on(knitShade),
      );
    // Two cream stripes across the back of the vest.
    for (final y in const [47.0, 53.5]) {
      canvas.drawPath(
        Path()
          ..moveTo(c.dx - 40 * u, c.dy + y * u)
          ..quadraticBezierTo(c.dx, c.dy + (y + 5) * u, c.dx + 40 * u, c.dy + (y - 1) * u),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6 * u
          ..color = on(const Color(0xFFFFF4E2)).withValues(alpha: .85),
      );
    }
    canvas.restore();

    // Collar, neck, ears, and the back of the head tipped towards the kite.
    canvas
      ..drawPath(
        Path()
          ..moveTo(c.dx - 11 * u, c.dy + 20 * u)
          ..quadraticBezierTo(c.dx, c.dy + 13.5 * u, c.dx + 11 * u, c.dy + 20 * u)
          ..quadraticBezierTo(c.dx, c.dy + 24.5 * u, c.dx - 11 * u, c.dy + 20 * u)
          ..close(),
        p..color = on(const Color(0xFFFFF4E2)),
      )
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(c.dx - 6.6 * u, c.dy + 5 * u, c.dx + 6.6 * u, c.dy + 19.5 * u),
          Radius.circular(4 * u),
        ),
        p..color = on(Color.lerp(skin, const Color(0xFF5B1F1F), .2)!),
      )
      ..save()
      ..translate(c.dx, c.dy + nod)
      ..rotate(night ? .03 : .13)
      ..scale(.92)
      ..drawCircle(Offset(-14.4 * u, 2.4 * u), 3.3 * u, p..color = on(skin))
      ..drawCircle(
        Offset(14.4 * u, 2.4 * u),
        3.3 * u,
        p..color = on(Color.lerp(skin, const Color(0xFF5B1F1F), .2)!),
      )
      ..drawPath(
        Path()
          ..moveTo(-13.6 * u, -2 * u)
          ..cubicTo(-14 * u, 8 * u, -9 * u, 14.6 * u, 0, 14.8 * u)
          ..cubicTo(9 * u, 14.6 * u, 14 * u, 8 * u, 13.6 * u, -2 * u)
          ..close(),
        p..color = on(skin),
      )
      ..drawPath(
        Path()
          ..moveTo(-14.4 * u, 0)
          ..cubicTo(-17 * u, -14 * u, -8 * u, -19.6 * u, 1 * u, -19 * u)
          ..cubicTo(12 * u, -19.4 * u, 16.8 * u, -12 * u, 14.4 * u, 0)
          ..cubicTo(13.4 * u, 3 * u, 12.2 * u, 5 * u, 10.4 * u, 5 * u)
          ..quadraticBezierTo(8.6 * u, 10.4 * u, 4.4 * u, 9 * u)
          ..quadraticBezierTo(0, 11.6 * u, -4.4 * u, 9 * u)
          ..quadraticBezierTo(-8.6 * u, 10.4 * u, -10.4 * u, 5 * u)
          ..cubicTo(-12.2 * u, 5 * u, -13.4 * u, 3 * u, -14.4 * u, 0)
          ..close(),
        p..color = on(hair),
      )
      ..drawPath(
        Path()
          ..moveTo(4 * u, -18.6 * u)
          ..cubicTo(13 * u, -18 * u, 16.6 * u, -11 * u, 14.4 * u, 0)
          ..cubicTo(13.4 * u, 3 * u, 12.2 * u, 5 * u, 10.4 * u, 5 * u)
          ..quadraticBezierTo(9.4 * u, 9.6 * u, 6 * u, 9.4 * u)
          ..cubicTo(9.4 * u, 0, 9 * u, -11 * u, 4 * u, -18.6 * u)
          ..close(),
        p..color = on(const Color(0xFF7A7484)),
      )
      // A thin patch in the hair.
      ..drawOval(
        Rect.fromCenter(center: Offset(-2.5 * u, -9.5 * u), width: 8.4 * u, height: 6 * u),
        p..color = on(Color.lerp(skin, hair, .35)!),
      )
      ..restore();
  }

  void _tea(Canvas canvas, Offset hand, double u, SkyTone tone, double t) {
    final glass = Rect.fromCenter(
      center: hand + Offset(3.5 * u, -5 * u),
      width: 8.5 * u,
      height: 12 * u,
    );
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(glass, Radius.circular(1.6 * u)),
        Paint()..color = const Color(0xFFB9773F),
      )
      ..drawRect(
        Rect.fromLTRB(glass.left, glass.top, glass.right, glass.top + 2.6 * u),
        Paint()..color = const Color(0xFFF3D9B1),
      );
    final steam = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.4 * u;
    for (final (x, off) in const [(-1.6, 0.0), (1.8, 1.7)]) {
      final path = Path()..moveTo(glass.center.dx + x * u, glass.top - 2 * u);
      for (var i = 1; i <= 8; i++) {
        path.lineTo(
          glass.center.dx + (x + math.sin(t * 1.8 + off - i * .8) * i * .22) * u,
          glass.top - (2 + i * 1.7) * u,
        );
      }
      canvas.drawPath(path, steam..color = const Color(0xFFFFFFFF).withValues(alpha: .28));
    }
    canvas.drawCircle(
      hand + Offset(0, 1.5 * u),
      4 * u,
      Paint()..color = tone.on(const Color(0xFFCB9163)),
    );
  }

  @override
  bool shouldRepaint(RoofPainter old) => old.hour != hour || old.dim != dim || old.plan != plan;
}
