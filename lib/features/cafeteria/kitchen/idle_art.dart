import 'dart:math' as math;

import '../../../core/core.dart';
import 'kitchen_light.dart';
import 'stove_art.dart';
import 'ticket_art.dart';

/// What stands around in a kitchen when the cooking is over.

const _drinks = {'chai', 'coffee', 'lassi', 'soda'};

/// Whether a dish is served in a glass or a cup, and not on a plate.
bool isDrink(String dishId) => _drinks.contains(dishId);

/// The cook's checked towel, which hangs over the rail while there is nothing to
/// cook. [down] is how far it is unrolled, 0 to 1.
void paintTowel(Canvas canvas, Offset at, double long, double down, double t, KitchenLight light) {
  if (down < .02) return;
  const w = 62.0;
  final h = long * down, sway = math.sin(t * 1.1) * 3 * down;
  Path cloth(double left, double right, double foot) => Path()
    ..moveTo(at.dx + left, at.dy - 5)
    ..lineTo(at.dx + right, at.dy - 5)
    ..cubicTo(
      at.dx + right + 2,
      at.dy + foot * .4,
      at.dx + right - 3 + sway,
      at.dy + foot * .7,
      at.dx + right + sway,
      at.dy + foot,
    )
    ..quadraticBezierTo(
      at.dx + (left + right) / 2 + sway,
      at.dy + foot + 5,
      at.dx + left + sway,
      at.dy + foot - 1,
    )
    ..cubicTo(
      at.dx + left - 3 + sway,
      at.dy + foot * .7,
      at.dx + left + 2,
      at.dy + foot * .4,
      at.dx + left,
      at.dy - 5,
    )
    ..close();
  final back = cloth(-w / 2 + 9, w / 2 + 9, h * .78), front = cloth(-w / 2, w / 2, h);
  final red = light.on(const Color(0xFFCE3B2B));
  canvas
    ..drawPath(front.shift(const Offset(3, 4)), Paint()..color = const Color(0x40120D24))
    ..drawPath(back, Paint()..color = light.on(const Color(0xFFD9A79B)))
    ..drawPath(front, Paint()..color = light.on(const Color(0xFFFFF3E6)))
    ..save()
    ..clipPath(front);
  final check = Paint()..color = red.withValues(alpha: .55);
  for (final (x, wide) in const [
    (-31.0, 5.0),
    (-19.0, 7.0),
    (-4.0, 8.0),
    (12.0, 7.0),
    (26.0, 5.0),
  ]) {
    canvas.drawPath(
      Path()
        ..moveTo(at.dx + x, at.dy - 6)
        ..lineTo(at.dx + x + wide, at.dy - 6)
        ..quadraticBezierTo(
          at.dx + x + wide,
          at.dy + h * .5,
          at.dx + x + wide + sway,
          at.dy + h + 6,
        )
        ..lineTo(at.dx + x + sway, at.dy + h + 6)
        ..quadraticBezierTo(at.dx + x, at.dy + h * .5, at.dx + x, at.dy - 6),
      check,
    );
  }
  for (var y = h - 8; y > -8; y -= 15) {
    canvas.drawRect(Rect.fromLTWH(at.dx - w, at.dy + y - 3, w * 2, 6.5), check);
  }
  canvas
    ..drawRect(
      Rect.fromLTWH(at.dx - w, at.dy - 6, w * 2, 7),
      Paint()..color = Colors.white.withValues(alpha: light.dark ? .12 : .4),
    )
    ..restore();
}

/// A steel plate that came back empty, seen a little from above. [w] is its
/// width.
void paintEmptyPlate(Canvas canvas, Offset c, double w, String dishId, KitchenLight light) {
  final h = w * .31;
  final (food, bits) = foodOf(dishId);
  Rect oval(double k, [double dy = 0]) =>
      Rect.fromCenter(center: c + Offset(0, dy), width: w * k, height: h * k);
  canvas
    ..drawOval(oval(1.02, 7), Paint()..color = const Color(0x38120D24))
    ..drawOval(oval(1, 3.5), Paint()..color = light.on(KitchenLight.steelDeep))
    ..drawOval(oval(1), Paint()..color = light.on(KitchenLight.steelShine))
    ..drawOval(oval(.88, .6), Paint()..color = light.on(KitchenLight.steelMid))
    ..drawOval(oval(.84, 2), Paint()..color = light.on(const Color(0xFFE9EEF3)));
  // Wiped clean with the last bite, more or less.
  final smear = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeWidth = h * .13
    ..color = light.on(food).withValues(alpha: .6);
  canvas
    ..drawArc(oval(.56, 1), .5, 1.7, false, smear)
    ..drawArc(oval(.34, 0), 2.6, 1.5, false, smear..strokeWidth = h * .08);
  final d = Dice(dishId.length * 7 + 3);
  for (var i = 0; i < 9; i++) {
    final a = d.unit() * 2 * math.pi, r = .1 + d.unit() * .28;
    canvas.drawOval(
      Rect.fromCenter(
        center: c + Offset(math.cos(a) * r * w, math.sin(a) * r * h + 2),
        width: 3 + d.unit() * 2.4,
        height: 2.4,
      ),
      Paint()..color = light.on(i.isEven ? bits : food),
    );
  }
  // The spoon lies across the rim.
  final from = c + Offset(-w * .13, h * .1), to = c + Offset(w * .53, -h * .42);
  canvas
    ..drawLine(
      from + const Offset(1, 3),
      to + const Offset(1, 3),
      Paint()
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round
        ..color = const Color(0x30120D24),
    )
    ..drawLine(
      from,
      to,
      Paint()
        ..strokeWidth = 3.6
        ..strokeCap = StrokeCap.round
        ..color = light.on(KitchenLight.steelDeep),
    )
    ..save()
    ..translate(from.dx, from.dy)
    ..rotate(-.2)
    ..drawOval(
      Rect.fromCenter(center: Offset.zero, width: w * .17, height: h * .27),
      Paint()..color = light.on(KitchenLight.steelDeep),
    )
    ..drawOval(
      Rect.fromCenter(center: const Offset(0, -.8), width: w * .13, height: h * .17),
      Paint()..color = light.on(KitchenLight.steelMid),
    )
    ..restore();
}

/// A tea glass with the last sip left in it. [foot] is where it stands.
void paintEmptyGlass(Canvas canvas, Offset foot, double h, String dishId, KitchenLight light) {
  final w = h * .62;
  final (drink, _) = foodOf(dishId);
  Path glass(double from, double to) {
    double half(double k) => w * (.36 + .14 * k);
    return Path()
      ..moveTo(foot.dx - half(to), foot.dy - h * to)
      ..lineTo(foot.dx + half(to), foot.dy - h * to)
      ..lineTo(foot.dx + half(from), foot.dy - h * from)
      ..lineTo(foot.dx - half(from), foot.dy - h * from)
      ..close();
  }

  canvas
    ..drawOval(
      Rect.fromCenter(center: foot + const Offset(2, 0), width: w * 1.1, height: h * .16),
      Paint()..color = const Color(0x33120D24),
    )
    ..drawPath(
      glass(0, 1),
      Paint()..color = light.on(const Color(0xFFE8F4F3)).withValues(alpha: .72),
    )
    ..drawPath(glass(.06, .22), Paint()..color = light.on(drink))
    ..drawPath(glass(.6, .64), Paint()..color = light.on(drink).withValues(alpha: .35))
    ..drawPath(glass(.95, 1), Paint()..color = light.on(Colors.white));
  final shine = Paint()
    ..strokeWidth = w * .1
    ..strokeCap = StrokeCap.round
    ..color = Colors.white.withValues(alpha: light.dark ? .4 : .85);
  canvas.drawLine(foot + Offset(-w * .27, -h * .8), foot + Offset(-w * .22, -h * .3), shine);
}

/// The customer's rating as a flower in a soda bottle: it keeps one petal for
/// every point of [mark]. [open] unfolds it and [fallen] drops the other petals
/// onto the counter, both 0 to 1. Without a [mark] it stays a bud.
void paintThanks(
  Canvas canvas,
  Offset foot,
  double tall, {
  required int? mark,
  required double open,
  required double fallen,
  required double t,
  required Color petal,
  required KitchenLight light,
}) {
  final r = tall * .27, sway = math.sin(t * 1.3) * 2.4;
  final head = foot + Offset(sway + 5, -tall + r);
  final glass = Paint()..color = light.on(const Color(0xFF8FD0B4)).withValues(alpha: .82);
  final wide = tall * .19, high = tall * .3;
  final stem = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeWidth = 3.4
    ..color = light.on(const Color(0xFF3F8F4A));
  final leaf = foot + Offset(sway * .4 + 1, -tall * .47);
  canvas
    ..drawOval(
      Rect.fromCenter(center: foot + const Offset(2, 0), width: wide * 1.5, height: 7),
      Paint()..color = const Color(0x38120D24),
    )
    ..drawPath(
      Path()
        ..moveTo(foot.dx - 1, foot.dy - 5)
        ..quadraticBezierTo(foot.dx - 5 + sway * .3, foot.dy - tall * .5, head.dx, head.dy),
      stem,
    )
    ..drawPath(
      Path()
        ..moveTo(leaf.dx - 3, leaf.dy)
        ..quadraticBezierTo(leaf.dx + 6, leaf.dy - 15, leaf.dx + 22, leaf.dy - 13)
        ..quadraticBezierTo(leaf.dx + 15, leaf.dy + 2, leaf.dx - 3, leaf.dy)
        ..close(),
      Paint()..color = light.on(const Color(0xFF57A65B)),
    )
    ..drawPath(
      Path()
        ..moveTo(foot.dx - wide / 2, foot.dy - 2)
        ..lineTo(foot.dx - wide / 2, foot.dy - high * .62)
        ..quadraticBezierTo(
          foot.dx - wide / 2,
          foot.dy - high * .84,
          foot.dx - wide * .2,
          foot.dy - high,
        )
        ..lineTo(foot.dx - wide * .2, foot.dy - high * 1.26)
        ..lineTo(foot.dx + wide * .2, foot.dy - high * 1.26)
        ..lineTo(foot.dx + wide * .2, foot.dy - high)
        ..quadraticBezierTo(
          foot.dx + wide / 2,
          foot.dy - high * .84,
          foot.dx + wide / 2,
          foot.dy - high * .62,
        )
        ..lineTo(foot.dx + wide / 2, foot.dy - 2)
        ..quadraticBezierTo(foot.dx, foot.dy + 2, foot.dx - wide / 2, foot.dy - 2)
        ..close(),
      glass,
    )
    ..drawRRect(
      RRect.fromLTRBR(
        foot.dx - wide / 2,
        foot.dy - high * .56,
        foot.dx + wide / 2,
        foot.dy - high * .2,
        const Radius.circular(1.5),
      ),
      Paint()..color = light.on(KitchenLight.cream),
    )
    ..drawRect(
      Rect.fromLTRB(
        foot.dx - wide * .27,
        foot.dy - high * 1.32,
        foot.dx + wide * .27,
        foot.dy - high * 1.2,
      ),
      glass,
    )
    ..drawLine(
      foot + Offset(-wide * .28, -high * .72),
      foot + Offset(-wide * .28, -high * .66),
      Paint()
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: .8),
    );

  final ink = Paint()..color = light.on(petal),
      vein = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFFFFD65C).withValues(alpha: .85);
  if (mark == null) {
    canvas
      ..save()
      ..translate(head.dx, head.dy + r * .5)
      ..rotate(.12 + sway * .02)
      ..drawPath(_petal(r * 1.05), ink)
      ..drawPath(
        Path()
          ..moveTo(-r * .3, -r * .42)
          ..quadraticBezierTo(0, r * .34, r * .3, -r * .42)
          ..quadraticBezierTo(0, -r * .02, -r * .3, -r * .42)
          ..close(),
        Paint()..color = light.on(const Color(0xFF3F8F4A)),
      )
      ..restore();
    return;
  }
  void one(Offset at, double turn, double size, {double flat = 1}) {
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..scale(1, flat)
      ..rotate(turn)
      ..scale(size)
      ..drawPath(_petal(r), ink);
    for (final s in const [-.13, 0.0, .13]) {
      canvas.drawLine(
        Offset(s * r * .5, -r * .3),
        Offset(s * r * 1.3, -r * (s == 0 ? .66 : .58)),
        vein,
      );
    }
    canvas.restore();
  }

  const beside = [34.0, -30.0, 58.0, -50.0, 46.0];
  for (var i = 0; i < 5; i++) {
    final turn = i * 2 * math.pi / 5,
        there = Moves.spring.transform((open * 1.8 - i * .2).clamp(0, 1));
    if (there <= 0) continue;
    if (i < mark || fallen <= 0) {
      one(head, turn + sway * .015, there);
      continue;
    }
    final down = Curves.easeIn.transform((fallen * 1.5 - (4 - i) * .16).clamp(0, 1));
    final to = foot + Offset(beside[4 - i], 4 + (i % 2) * 5);
    one(
      Offset.lerp(head, to, down)! + Offset(math.sin(down * math.pi * 2) * 9, 0),
      turn + down * 2.1,
      1 - down * .22,
      flat: 1 - down * .5,
    );
  }
  final heart = r * .3 * Moves.bouncy.transform(open.clamp(0, 1));
  canvas
    ..drawCircle(head, heart, Paint()..color = light.on(KitchenLight.cream))
    ..drawCircle(head, heart * .72, Paint()..color = const Color(0xFFF2B93B));
}

Path _petal(double r) => Path()
  ..moveTo(0, -r * .06)
  ..cubicTo(-r * .56, -r * .34, -r * .5, -r * .98, -r * .08, -r * .93)
  ..quadraticBezierTo(0, -r * .86, r * .08, -r * .93)
  ..cubicTo(r * .5, -r * .98, r * .56, -r * .34, 0, -r * .06)
  ..close();

const _crumpled = [
  Offset(-.95, -.2),
  Offset(-.72, -.62),
  Offset(-.4, -.76),
  Offset(-.1, -1),
  Offset(.32, -.86),
  Offset(.7, -.74),
  Offset(.84, -.3),
  Offset(1, .08),
  Offset(.8, .5),
  Offset(.58, .86),
  Offset(.12, .9),
  Offset(-.3, 1),
  Offset(-.64, .74),
  Offset(-.98, .32),
];

/// The shaded folds of the paper ball: how dark each one is, and its corners
/// for a ball with the radius 1.
const _folds = [
  (.3, [Offset(.32, -.86), Offset(.7, -.74), Offset(.84, -.3), Offset(.44, -.34)]),
  (.55, [Offset(.84, -.3), Offset(1, .08), Offset(.8, .5), Offset(.56, .1)]),
  (.75, [Offset(.8, .5), Offset(.58, .86), Offset(.12, .9), Offset(.4, .5)]),
  (.45, [Offset(.12, .9), Offset(-.3, 1), Offset(-.2, .62), Offset(.4, .5)]),
  (.6, [Offset(-.3, 1), Offset(-.64, .74), Offset(-.48, .52), Offset(-.2, .62)]),
  (.25, [Offset(-.64, .74), Offset(-.98, .32), Offset(-.66, .18), Offset(-.48, .52)]),
  (
    .38,
    [
      Offset(-.95, -.2),
      Offset(-.72, -.62),
      Offset(-.6, -.22),
      Offset(-.66, .18),
      Offset(-.98, .32),
    ],
  ),
  (.2, [Offset(-.1, -1), Offset(.32, -.86), Offset(.44, -.34), Offset(.06, -.6)]),
];

/// A cancelled ticket, crumpled up. Its number can still be read.
void paintPaperBall(
  Canvas canvas,
  Offset c,
  double r,
  double turn,
  String number,
  TicketInk ink,
  KitchenLight light,
) {
  Path shape(List<Offset> points) => Path()..addPolygon([for (final p in points) p * r], true);
  final outline = shape(_crumpled);
  canvas
    ..drawOval(
      Rect.fromCenter(center: c + Offset(3, r * .92), width: r * 2, height: r * .36),
      Paint()..color = const Color(0x40120D24),
    )
    ..save()
    ..translate(c.dx, c.dy)
    ..rotate(turn)
    ..drawPath(outline, Paint()..color = light.paper(const Color(0xFFFFD3DC)))
    ..save()
    ..clipPath(outline)
    ..rotate(-.3);
  final word = ink.of(number, T.figureLarge.size(r * .95).tint(Hues.slipInk));
  word.paint(canvas, Offset(-word.width / 2 - r * .06, -word.height / 2));
  canvas.restore();
  final crease = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.2
    ..strokeJoin = StrokeJoin.round
    ..color = const Color(0xFFA85C76).withValues(alpha: .55);
  // One fold runs right through the number.
  canvas
    ..drawPath(
      shape(const [
        Offset(-.48, .52),
        Offset(-.08, -.02),
        Offset(.56, .1),
        Offset(.4, .5),
        Offset(-.2, .62),
      ]),
      Paint()..color = const Color(0xFFA85C76).withValues(alpha: .22),
    )
    ..drawPath(
      shape(const [Offset(-.3, -.44), Offset(.06, -.6), Offset(.44, -.34), Offset(-.08, -.02)]),
      Paint()..color = Colors.white.withValues(alpha: .3),
    )
    ..drawLine(const Offset(-.48, .52) * r, const Offset(-.08, -.02) * r, crease)
    ..drawLine(const Offset(-.08, -.02) * r, const Offset(.56, .1) * r, crease);
  for (final (dark, points) in _folds) {
    canvas
      ..drawPath(
        shape(points),
        Paint()
          ..color = light
              .paper(Color.lerp(Paper.pink.day, const Color(0xFFC07A92), dark)!)
              .withValues(alpha: .93),
      )
      ..drawPath(shape(points), crease);
  }
  canvas
    ..drawPath(
      Path()
        ..moveTo(-.4 * r, -.76 * r)
        ..lineTo(-.3 * r, -.44 * r)
        ..lineTo(.06 * r, -.6 * r),
      crease,
    )
    ..drawPath(
      Path()
        ..moveTo(-.3 * r, -.44 * r)
        ..lineTo(-.6 * r, -.22 * r),
      crease,
    )
    ..restore();
}
