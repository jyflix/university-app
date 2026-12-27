import 'dart:math' as math;

import '../../../../core/core.dart';
import '../money/gullak_art.dart';
import '../steam.dart';
import 'room_look.dart';
import 'room_tag.dart';

/// The movements in the room that something sets off, such as a touch or new
/// money. The `RoomScene` sets the values, and the [RoomLifePainter] draws them.
class RoomMotion {
  /// Which thing was touched last, and how far its wobble has run (0 to 1).
  RoomThing? poked;
  double poke = 1;

  /// A coin on its way into the gullak, 0 to 1. Null when there is none.
  double? coin;

  /// Whether the gullak is on the wallet page, or on its way there or back. The
  /// desk is then empty.
  bool potAway = false;

  /// How far the bead of the lamp cord is from its resting place, in pixels.
  Offset cord = Offset.zero;

  /// How far the lid of the lunch box is open. 0 is closed, 1 is open.
  double lid = 0;

  double wobble(RoomThing t) =>
      poked == t && poke < 1 ? math.sin(poke * 17) * math.pow(1 - poke, 2) : 0;
}

/// Draws the parts of the room that move, such as the fan, the steam, the
/// curtains, the paper tags and the roommate. It lies over the `RoomPainter`.
class RoomLifePainter extends CustomPainter {
  RoomLifePainter(
    this.look,
    this.light,
    this.plan,
    this.time,
    this.motion,
    this.tags, {
    required Listenable moved,
  }) : super(repaint: Listenable.merge([time, moved]));
  final RoomLook look;
  final RoomLight light;
  final RoomPlan plan;
  final ValueNotifier<double> time;
  final RoomMotion motion;
  final TagInk tags;

  static const _cream = Color(0xFFFFF4E2);

  @override
  void paint(Canvas canvas, Size size) {
    final p = plan;
    final t = time.value;
    _curtains(canvas, p, t);
    _fairyLights(canvas, p, t);
    _roommate(canvas, p, t);
    _papers(canvas, p, t);
    _tiffin(canvas, p, t);
    if (!motion.potAway) _gullak(canvas, p, t);
    _lamp(canvas, p);
    _fan(canvas, p, t);
    _tags(canvas, p, t);
  }

  void _fan(Canvas canvas, RoomPlan p, double t) {
    final c = p.fan, reach = p.fanReach;
    final ailing = look.fanAiling;
    // A fan that needs a repair turns unevenly: it slows down and catches up.
    final spin = !look.power
        ? .7
        : ailing
        ? t * 3.1 + .5 * math.sin(t * 2.1) + .27 * math.sin(t * 5.3)
        : t * 6.2;
    final tilt =
        (!look.power
            ? 0
            : ailing
            ? .05 * math.sin(t * 4.7) + .018 * math.sin(t * 11)
            : .004 * math.sin(t * 3)) +
        motion.wobble(RoomThing.fan) * .1;
    final rod = Paint()
      ..strokeWidth = 4
      ..color = light.on(const Color(0xFF8D5A43));
    canvas
      ..drawLine(Offset(c.dx, -40), Offset(c.dx, c.dy - 6), rod)
      ..save()
      ..translate(c.dx, c.dy)
      ..rotate(tilt);
    final blade = Paint()..color = light.on(const Color(0xFF9C5A3C));
    final under = Paint()..color = light.on(const Color(0xFF7B432C));
    final trim = Paint()..color = light.on(const Color(0xFFF2C14E));
    const squash = .17;
    Offset at(double a, double r, double off) =>
        Offset(math.cos(a) * r - math.sin(a) * off, (math.sin(a) * r + math.cos(a) * off) * squash);
    // The blades at the back are drawn first.
    final angles = [for (var i = 0; i < 3; i++) (spin + i * math.pi * 2 / 3) % (math.pi * 2)]
      ..sort((a, b) => math.sin(a).compareTo(math.sin(b)));
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: reach * 2, height: reach * 2 * squash),
      Paint()
        ..color = blade.color.withValues(
          alpha: !look.power
              ? 0
              : ailing
              ? .05
              : .1,
        ),
    );
    for (final a in angles) {
      Path piece(double from, double to, double wide) => Path()
        ..moveTo(at(a, from, -5).dx, at(a, from, -5).dy)
        ..lineTo(at(a, to, -wide).dx, at(a, to, -wide).dy)
        ..quadraticBezierTo(
          at(a, to + 7, 0).dx,
          at(a, to + 7, 0).dy,
          at(a, to, wide).dx,
          at(a, to, wide).dy,
        )
        ..lineTo(at(a, from, 6).dx, at(a, from, 6).dy)
        ..close();
      final body = piece(reach * .13, reach - 7, 13);
      canvas
        ..drawPath(body.shift(const Offset(0, 2.6)), under)
        ..drawPath(body, blade)
        ..drawPath(
          Path()
            ..moveTo(at(a, reach * .84, -12.4).dx, at(a, reach * .84, -12.4).dy)
            ..lineTo(at(a, reach * .89, -12.7).dx, at(a, reach * .89, -12.7).dy)
            ..lineTo(at(a, reach * .89, 12.7).dx, at(a, reach * .89, 12.7).dy)
            ..lineTo(at(a, reach * .84, 12.4).dx, at(a, reach * .84, 12.4).dy)
            ..close(),
          trim,
        );
    }
    canvas
      ..drawRRect(
        RRect.fromLTRBR(-13, -9, 13, 6, const Radius.circular(6)),
        Paint()..color = light.on(const Color(0xFFB36A45)),
      )
      ..drawRRect(RRect.fromLTRBR(-13, -2, 13, 1, const Radius.circular(1.5)), trim)
      ..drawOval(
        const Rect.fromLTRB(-8, 3, 8, 10),
        Paint()..color = light.on(const Color(0xFF7B432C)),
      )
      ..restore();
  }

  void _curtains(Canvas canvas, RoomPlan p, double t) {
    final r = p.window, u = p.u;
    final cloth = Paint()..color = light.on(const Color(0xFFE0452A), .25);
    final fold = Paint()..color = light.on(const Color(0xFFB02E1A), .25);
    final dot = Paint()..color = light.on(const Color(0xFFFFD9A0), .25);
    final breeze = look.fanAiling || !look.power ? 1.0 : 2.0;
    for (final s in const [-1.0, 1.0]) {
      final edge = s < 0 ? r.left - 9 * u : r.right + 9 * u;
      final sway = (math.sin(t * 1.1 + s) * 1.6 + math.sin(t * 2.3) * .7) * breeze * u;
      double x(double d) => edge - s * d * u;
      final body = Path()
        ..moveTo(x(-2), r.top - 7 * u)
        ..lineTo(x(27), r.top - 7 * u)
        ..cubicTo(
          x(26),
          r.top + 28 * u,
          x(12) + sway * .4,
          r.top + 38 * u,
          x(11) + sway,
          r.bottom + 14 * u,
        )
        ..lineTo(x(-6) + sway, r.bottom + 14 * u)
        ..quadraticBezierTo(x(-3) + sway * .5, r.center.dy, x(-2), r.top - 7 * u)
        ..close();
      canvas
        ..drawPath(body, cloth)
        ..save()
        ..clipPath(body)
        ..drawPath(
          Path()
            ..moveTo(x(11), r.top - 7 * u)
            ..quadraticBezierTo(x(6), r.center.dy, x(1) + sway, r.bottom + 20 * u)
            ..lineTo(x(4) + sway, r.bottom + 20 * u)
            ..quadraticBezierTo(x(12), r.center.dy, x(17), r.top - 7 * u)
            ..close(),
          fold,
        );
      for (var i = 0; i < 7; i++) {
        for (var j = 0; j < 3; j++) {
          final y = r.top + (3 + i * 15) * u;
          canvas.drawCircle(
            Offset(x(-1 + j * 10 + (i.isOdd ? 5 : 0)) + sway * i / 7, y),
            1.35 * u,
            dot,
          );
        }
      }
      canvas.restore();
    }
    canvas.drawRRect(
      RRect.fromLTRBR(
        r.left - 17 * u,
        r.top - 9 * u,
        r.right + 17 * u,
        r.top - 6 * u,
        Radius.circular(2 * u),
      ),
      Paint()..color = light.on(const Color(0xFF6B4A3E), .2),
    );
  }

  /// The string of lights along the wall, from the bunk to the curtain rail. It is
  /// only lit after dark.
  void _fairyLights(Canvas canvas, RoomPlan p, double t) {
    final u = p.u;
    final wire = Path()..moveTo(p.wire(0).dx, p.wire(0).dy);
    for (var i = 1; i <= 24; i++) {
      wire.lineTo(p.wire(i / 24).dx, p.wire(i / 24).dy);
    }
    canvas.drawPath(
      wire,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = light.on(const Color(0xFF6B4A3E)).withValues(alpha: .7),
    );
    const colors = [Color(0xFFFFC94D), Color(0xFFFF7A5C), Color(0xFF7FD6FF), Color(0xFFFFE9A8)];
    final glow = Paint();
    final on = look.power ? ((light.night - .2) / .5).clamp(0.0, 1.0) : 0.0;
    for (var i = 0; i < 11; i++) {
      final o = p.wire((i + .5) / 11) + Offset(0, 3 * u);
      final beat = .65 + .35 * math.sin(t * 1.7 + i * 2.1);
      if (on > 0) {
        canvas.drawCircle(
          o,
          6 * u + 1,
          glow..color = colors[i % 4].withValues(alpha: .28 * on * beat),
        );
      }
      canvas.drawCircle(
        o,
        1.9 * u + .3,
        glow..color = Color.lerp(light.on(colors[i % 4]), colors[i % 4], on)!,
      );
    }
  }

  void _roommate(Canvas canvas, RoomPlan p, double t) {
    final who = look.roommate;
    if (who == null || !look.roommateIn) return _guard(canvas, p);
    final u = p.u, x = p.post;
    final dim = Paint()
      ..colorFilter = ColorFilter.mode(light.on(const Color(0xFFFFFFFF), .12), BlendMode.modulate);
    final wobble = motion.wobble(RoomThing.roommate);
    canvas.saveLayer(Rect.fromLTRB(0, p.upperBed - 60 * u, x + 10, p.upperBed + 20 * u), dim);
    if (look.asleep) {
      // Asleep on their side, facing us. The quilt moves with the breath.
      final breath = math.sin(t * 1.25) * 1.3 * u;
      canvas
        ..save()
        ..translate(x - 27 * u, p.upperBed - 7 * u)
        ..rotate(1.32 + wobble * .1)
        ..scale(.42 * u)
        ..translate(-50, -50);
      paintFace(canvas, who.face, lids: 1, fine: u > .8);
      canvas
        ..restore()
        ..drawPath(
          Path()
            ..moveTo(-10, p.upperBed + 6 * u)
            ..lineTo(-10, p.upperBed - 9 * u - breath)
            ..cubicTo(
              x * .25,
              p.upperBed - 18 * u - breath,
              x * .45,
              p.upperBed - 19 * u - breath,
              x - 41 * u,
              p.upperBed - 16 * u - breath,
            )
            ..quadraticBezierTo(x - 34 * u, p.upperBed - 13 * u, x - 35 * u, p.upperBed + 6 * u)
            ..close(),
          Paint()..color = const Color(0xFF4F7FD0),
        );
    } else {
      // Sitting up with a book, the pillow behind the back.
      final nod = math.sin(t * .6) * .8 * u, seat = x - 45 * u;
      canvas
        ..save()
        ..translate(seat, p.upperBed - 47 * u + nod - wobble.abs() * 5)
        ..rotate(wobble * .08)
        ..scale(.54 * u);
      canvas.translate(-50, 0);
      paintFace(canvas, who.face, lids: .35, fine: u > .7);
      canvas.restore();
      final c = Offset(seat, p.upperBed + 1 * u + nod * .5);
      canvas
        ..drawPath(
          Path()
            ..moveTo(c.dx, c.dy - 9 * u)
            ..lineTo(c.dx - 15 * u, c.dy - 13 * u)
            ..lineTo(c.dx - 15 * u, c.dy + 4 * u)
            ..lineTo(c.dx, c.dy + 8 * u)
            ..close(),
          Paint()..color = const Color(0xFF1E9E86),
        )
        ..drawPath(
          Path()
            ..moveTo(c.dx, c.dy - 9 * u)
            ..lineTo(c.dx + 15 * u, c.dy - 13 * u)
            ..lineTo(c.dx + 15 * u, c.dy + 4 * u)
            ..lineTo(c.dx, c.dy + 8 * u)
            ..close(),
          Paint()..color = const Color(0xFF167C69),
        );
    }
    canvas.restore();
    _guard(canvas, p);
  }

  /// The rail that keeps people from rolling out of the upper bed.
  void _guard(Canvas canvas, RoomPlan p) {
    final u = p.u;
    final steel = Paint()..color = light.on(const Color(0xFF23857E), .25);
    canvas
      ..drawRRect(
        RRect.fromLTRBR(
          -10,
          p.upperBed - 5 * u,
          p.post * .62,
          p.upperBed - .8 * u,
          Radius.circular(2 * u),
        ),
        steel,
      )
      ..drawRRect(
        RRect.fromLTRBR(
          p.post * .62 - 4 * u,
          p.upperBed - 5 * u,
          p.post * .62,
          p.upperBed + 14 * u,
          Radius.circular(2 * u),
        ),
        steel,
      );
  }

  void _lamp(Canvas canvas, RoomPlan p) {
    final u = p.u, foot = p.lampFoot, head = p.lampHead;
    final metal = Paint()..color = light.on(const Color(0xFF3B3350), .4);
    final arm = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3 * u
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = metal.color;
    final shine = light.lamp * light.night;
    if (light.lamp > 0) {
      final k = light.lamp * (.35 + .65 * light.night);
      final beam = Path()
        ..moveTo(head.dx - 6 * u, head.dy + 8 * u)
        ..lineTo(head.dx + 13 * u, head.dy + 3 * u)
        ..lineTo(head.dx + 74 * u, p.deskTop)
        ..lineTo(head.dx - 8 * u, p.deskTop)
        ..close();
      canvas.drawPath(
        beam,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              const Color(0xFFFFE39A).withValues(alpha: .55 * k),
              const Color(0xFFFFD27E).withValues(alpha: .1 * k),
            ],
          ).createShader(beam.getBounds()),
      );
    }
    canvas
      ..drawRRect(
        RRect.fromLTRBAndCorners(
          foot.dx - 11 * u,
          foot.dy - 4 * u,
          foot.dx + 11 * u,
          foot.dy,
          topLeft: Radius.circular(4 * u),
          topRight: Radius.circular(4 * u),
        ),
        metal,
      )
      ..drawPath(
        Path()
          ..moveTo(foot.dx, foot.dy - 3 * u)
          ..lineTo(foot.dx - 8 * u, foot.dy - 28 * u)
          ..lineTo(head.dx - 2 * u, head.dy - 4 * u),
        arm,
      )
      ..drawCircle(
        Offset(foot.dx - 8 * u, foot.dy - 28 * u),
        3 * u,
        Paint()..color = light.on(const Color(0xFFF2B21E), .5),
      );

    // The cord hangs from the shade. Its bead follows the finger.
    final from = p.cord, bead = from + Offset(0, 23 * u) + motion.cord;
    canvas
      ..drawPath(
        Path()
          ..moveTo(from.dx, from.dy)
          ..quadraticBezierTo(from.dx, (from.dy + bead.dy) / 2, bead.dx, bead.dy),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.3
          ..color = light.on(_cream, .5),
      )
      ..drawCircle(bead, 3.4 * u + .6, Paint()..color = light.on(const Color(0xFFF2B21E), .7))
      ..drawCircle(bead - Offset(1 * u, 1.2 * u), 1.1 * u, Paint()..color = light.on(_cream, .8));

    canvas
      ..save()
      ..translate(head.dx, head.dy)
      ..rotate(-.28);
    if (light.lamp > .02) {
      canvas.drawOval(
        Rect.fromCenter(center: Offset(1 * u, 7 * u), width: 17 * u, height: 9 * u),
        Paint()
          ..color = Color.lerp(
            light.on(const Color(0xFFFFE9A8)),
            const Color(0xFFFFF6D6),
            light.lamp,
          )!,
      );
    }
    final shade = Path()
      ..moveTo(-6 * u, -7 * u)
      ..quadraticBezierTo(1 * u, -11 * u, 8 * u, -7 * u)
      ..lineTo(14 * u, 7 * u)
      ..lineTo(-12 * u, 7 * u)
      ..close();
    canvas
      ..drawPath(shade, Paint()..color = light.on(const Color(0xFFE0452A), .45 + shine * .3))
      ..drawPath(
        Path()
          ..moveTo(3 * u, -9 * u)
          ..lineTo(8 * u, -7 * u)
          ..lineTo(14 * u, 7 * u)
          ..lineTo(6 * u, 7 * u)
          ..close(),
        Paint()..color = light.on(const Color(0xFFB02E1A), .4),
      )
      ..restore();
  }

  void _gullak(Canvas canvas, RoomPlan p, double t) {
    final u = p.u, foot = p.gullak;
    final h = p.pot(look.fill);
    final coin = motion.coin;
    if (coin != null) {
      final fall = Curves.easeIn.transform((coin / .72).clamp(0.0, 1.0));
      final y = foot.dy - h * .8 - 66 * u * (1 - fall);
      if (coin < .72) {
        // The coin turns as it falls.
        canvas
          ..save()
          ..translate(foot.dx, y)
          ..scale((math.cos(coin * 13)).abs().clamp(.18, 1), 1);
        paintCoin(canvas, Offset.zero, 6.4 * u, (c) => light.on(c, .8));
        canvas.restore();
      }
    }
    final jolt = coin == null || coin < .72
        ? 0.0
        : math.sin((coin - .72) / .28 * math.pi * 2.4) * (1 - (coin - .72) / .28);
    canvas
      ..save()
      ..translate(foot.dx, foot.dy)
      ..rotate(motion.wobble(RoomThing.gullak) * .2 + jolt * .05)
      ..scale(1 + jolt * .05, 1 - jolt * .06);
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(0, 0), width: h * .9, height: 3.4 * u),
      Paint()..color = const Color(0xFF2A1A3E).withValues(alpha: .25),
    );
    paintGullak(canvas, Offset.zero, h, (c) => light.on(c, .8));
    canvas.restore();
  }

  void _tiffin(Canvas canvas, RoomPlan p, double t) {
    final u = p.u, foot = p.tiffin;
    final (mid, dark, deep, shine) = steelTones;
    Color on(Color c) => light.on(c, .6);
    final w = 25 * u, tier = 12.5 * u;
    final hot = look.order == OrderStatus.cooking || look.order == OrderStatus.ready;
    final rattle = look.order == OrderStatus.cooking
        ? math.sin(t * 21) * .35 * u * math.max(0, math.sin(t * 2.6))
        : 0.0;
    canvas
      ..save()
      ..translate(foot.dx, foot.dy)
      ..rotate(motion.wobble(RoomThing.tiffin) * .12)
      ..drawOval(
        Rect.fromCenter(center: Offset.zero, width: w * 1.25, height: 3.4 * u),
        Paint()..color = const Color(0xFF2A1A3E).withValues(alpha: .25),
      );
    if (hot) {
      paintSteam(
        canvas,
        Offset(0, -tier * 2 - 11 * u),
        t,
        1.1 * u,
        light.on(const Color(0xFFFFFFFF), .5),
      );
    }

    void box(double top, double height, {double grow = 0, double corner = 2.4}) {
      final r = Rect.fromLTWH(-w / 2 - grow, top, w + grow * 2, height);
      canvas
        ..drawRRect(
          RRect.fromRectAndRadius(r, Radius.circular(corner * u)),
          Paint()..color = on(mid),
        )
        ..drawRect(
          Rect.fromLTRB(
            r.right - r.width * .3,
            r.top + 1.2 * u,
            r.right - 1.2 * u,
            r.bottom - 1.2 * u,
          ),
          Paint()..color = on(dark),
        )
        ..drawRect(
          Rect.fromLTWH(r.left + 3.6 * u, r.top + 2 * u, 2.4 * u, height - 4 * u),
          Paint()..color = on(shine),
        );
    }

    // Handle frame behind, then two boxes and the lid.
    final frame = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2 * u
      ..color = on(deep);
    if (motion.lid < .5) {
      canvas.drawPath(
        Path()
          ..moveTo(-w / 2 - 2.4 * u, -8 * u)
          ..lineTo(-w / 2 - 2.4 * u, -tier * 2 - 8 * u)
          ..quadraticBezierTo(0, -tier * 2 - 19 * u, w / 2 + 2.4 * u, -tier * 2 - 8 * u)
          ..lineTo(w / 2 + 2.4 * u, -8 * u),
        frame,
      );
    }
    box(-tier, tier);
    box(-tier * 2 - .6 * u, tier);
    canvas.drawRect(
      Rect.fromLTWH(-w / 2 - 1.2 * u, -tier - 1.4 * u, w + 2.4 * u, 2 * u),
      Paint()..color = on(deep),
    );

    final open = motion.lid;
    canvas
      ..save()
      ..translate(w / 2, -tier * 2 - .6 * u - rattle.abs())
      ..rotate(open * .85)
      ..translate(-w / 2, 0);
    canvas.drawPath(
      Path()
        ..moveTo(-w / 2 - 1.4 * u, 0)
        ..lineTo(-w / 2 - 1.4 * u, -3 * u)
        ..quadraticBezierTo(-w / 2 + 2 * u, -7 * u, 0, -7.4 * u)
        ..quadraticBezierTo(w / 2 - 2 * u, -7 * u, w / 2 + 1.4 * u, -3 * u)
        ..lineTo(w / 2 + 1.4 * u, 0)
        ..close(),
      Paint()..color = on(mid),
    );
    canvas
      ..drawRect(
        Rect.fromLTRB(-w / 2 - 1.4 * u, -1.6 * u, w / 2 + 1.4 * u, 0),
        Paint()..color = on(dark),
      )
      ..drawCircle(Offset(0, -8 * u), 2.2 * u, Paint()..color = on(deep))
      ..restore()
      ..restore();
  }

  /// The colour of [p] in the light of the room. It gets only a little darker at
  /// night, so the words stay readable.
  Color _paper(Paper p) => Color.lerp(p.day, light.on(p.day, .5), .3)!;

  TextPainter? _words(RoomThing thing) =>
      look.tags[thing] == null ? null : tags.of(look.tags[thing]!, plan.u < .8 ? 12 : 12.5);

  /// The bills beside the bed and the parcels by the door. They carry their words
  /// themselves and need no tag.
  void _papers(Canvas canvas, RoomPlan p, double t) {
    final due = _words(RoomThing.bill), to = _words(RoomThing.parcel);
    if (look.bills > 0 && due != null) {
      canvas
        ..save()
        ..translate(p.pin.dx, p.pin.dy);
      paintBills(
        canvas,
        look.bills,
        due,
        p.u,
        paper: _paper(Paper.sky),
        tone: light.on,
        sway:
            math.sin(t * 1.3) * (look.fanAiling ? .012 : .026) + motion.wobble(RoomThing.bill) * .3,
      );
      canvas.restore();
    }
    if (look.parcels > 0 && to != null) {
      canvas
        ..save()
        ..translate(p.parcel.dx, p.parcel.dy)
        ..rotate(motion.wobble(RoomThing.parcel) * .14);
      paintParcels(canvas, look.parcels, to, p.u, label: _paper(Paper.lilac), tone: light.on);
      canvas.restore();
    }
  }

  void _tags(Canvas canvas, RoomPlan p, double t) {
    final u = p.u;
    void tag(
      RoomThing thing,
      Offset hook,
      Paper paper, {
      double string = 7,
      double side = .22,
      double phase = 0,
    }) {
      final words = _words(thing);
      if (words == null) return;
      paintTag(
        canvas,
        hook,
        words,
        _paper(paper),
        string: string,
        side: side,
        angle: math.sin(t * 1.6 + phase) * .05 + motion.wobble(thing) * .35,
        thread: light.on(_cream, .6),
      );
    }

    tag(RoomThing.fan, p.fan + const Offset(0, 9), Paper.buff, string: 11, side: .12);
    // The tags on the desk hang low, so that they cover the desk and not the
    // thing they belong to.
    if (!motion.potAway) {
      tag(
        RoomThing.gullak,
        p.gullak + Offset(0, -9 * u),
        Paper.white,
        string: 9 * u,
        side: .5,
        phase: 1,
      );
    }
    tag(
      RoomThing.tiffin,
      p.tiffin + Offset(2 * u, -8 * u),
      Paper.pink,
      string: 8 * u,
      side: .4,
      phase: 2,
    );
    tag(
      RoomThing.books,
      Offset(p.shelf.right - 37 * u - 4, p.shelf.bottom - 2),
      Paper.mint,
      string: 5,
      side: .4,
      phase: 3,
    );
    // The roommate's name hangs from the string of lights, over the bed.
    final name = _words(RoomThing.roommate);
    if (name != null) {
      tag(
        RoomThing.roommate,
        p.wire((name.width / 2 + 20) / (p.wire(1).dx + 8)),
        Paper.white,
        string: 4,
        side: .5,
        phase: 6,
      );
    }
  }

  @override
  bool shouldRepaint(RoomLifePainter old) =>
      old.look != look || old.light != light || old.plan != plan;
}
