import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../campus/store.dart' show Dice;
import 'sky.dart';

/// Things that stand on campus ground, as paint functions. Compose them in a
/// `CustomPainter`. Light comes from the left; [SkyTone.on] tints every colour
/// for the hour.

/// The top edge of a rolling hill, closed down to the bottom of the box.
Path hillPath(Size size, double y, {double rise = 26, int seed = 1}) {
  final d = Dice(seed * 41 + 3);
  final a = d.unit() * 6, b = d.unit() * 6;
  final k1 = 1.1 + d.unit() * .9, k2 = 2.3 + d.unit() * 1.4;
  double at(double x) =>
      y + math.sin(x * k1 * math.pi + a) * rise * .62 + math.sin(x * k2 * math.pi + b) * rise * .3;
  final p = Path()..moveTo(0, at(0));
  const steps = 26;
  for (var i = 1; i <= steps; i++) {
    p.lineTo(size.width * i / steps, at(i / steps));
  }
  return p
    ..lineTo(size.width, size.height)
    ..lineTo(0, size.height)
    ..close();
}

/// Far, middle and near hills behind the campus. [y] is where the nearest one
/// starts, in pixels from the top.
void paintHills(
  Canvas canvas,
  Size size,
  SkyTone tone, {
  required double y,
  int seed = 2,
  int layers = 3,
}) {
  const greens = [Color(0xFF6FA88C), Color(0xFF4F9271), Color(0xFF3B7D57)];
  for (var i = 0; i < layers; i++) {
    final back = layers - 1 - i;
    canvas.drawPath(
      hillPath(size, y - back * 24, rise: 22 + back * 8, seed: seed + back * 3),
      Paint()..color = tone.haze(greens[math.min(2, i + 3 - layers)], back * .27),
    );
  }
}

/// A gulmohar in flower: a wide umbrella on a leaning trunk. [base] is where
/// the trunk meets the ground, [h] the full height.
void paintGulmohar(
  Canvas canvas,
  Offset base,
  double h,
  SkyTone tone, {
  double time = 0,
  int seed = 1,
  double bloom = 1,
  Color flower = const Color(0xFFE5391C),
}) {
  final d = Dice(seed * 59 + 11);
  final sway = math.sin(time * .55 + seed) * h * .008;
  final bark = tone.on(const Color(0xFF6B4A3E));
  final barkShade = tone.on(const Color(0xFF4A3230));
  final lean = (d.unit() - .5) * h * .12;
  final fork = base + Offset(lean * .6, -h * .42);

  final trunk = Path()
    ..moveTo(base.dx - h * .045, base.dy)
    ..quadraticBezierTo(base.dx - h * .012, base.dy - h * .2, fork.dx - h * .022, fork.dy)
    ..lineTo(fork.dx + h * .022, fork.dy)
    ..quadraticBezierTo(base.dx + h * .03, base.dy - h * .18, base.dx + h * .06, base.dy)
    ..close();
  canvas.drawPath(trunk, Paint()..color = bark);
  canvas.drawPath(
    Path()
      ..moveTo(base.dx + h * .012, base.dy)
      ..quadraticBezierTo(base.dx + h * .012, base.dy - h * .2, fork.dx + h * .004, fork.dy)
      ..lineTo(fork.dx + h * .022, fork.dy)
      ..quadraticBezierTo(base.dx + h * .03, base.dy - h * .18, base.dx + h * .06, base.dy)
      ..close(),
    Paint()..color = barkShade,
  );

  final limb = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..color = bark;
  final crown = fork + Offset(lean * .5 + sway, -h * .3);
  for (final (x, y, w) in const [
    (-.36, .06, .024),
    (-.16, -.04, .028),
    (.12, -.05, .028),
    (.34, .05, .022),
  ]) {
    canvas.drawPath(
      Path()
        ..moveTo(fork.dx, fork.dy + h * .02)
        ..quadraticBezierTo(
          fork.dx + h * x * .35,
          fork.dy - h * .16,
          crown.dx + h * x,
          crown.dy + h * y,
        ),
      limb..strokeWidth = h * w,
    );
  }

  // Leaves below, flowers above, each layer catching more light.
  void puffs(Color color, double lift, double spread, int n, double size) {
    final p = Paint()..color = tone.on(color);
    for (var i = 0; i < n; i++) {
      final t = n == 1 ? .5 : i / (n - 1);
      final x = (t - .5) * 2;
      final arch = 1 - x * x;
      final r = h * size * (.72 + d.unit() * .5);
      canvas.drawOval(
        Rect.fromCenter(
          center:
              crown +
              Offset(
                x * h * spread + sway * lift,
                h * (.1 - arch * .13) - lift * h * .055 + (d.unit() - .5) * h * .035,
              ),
          width: r * 2.5,
          height: r * 1.32,
        ),
        p,
      );
    }
  }

  puffs(const Color(0xFF2C6B43), 0, .46, 9, .1);
  puffs(const Color(0xFF3F8A52), .8, .43, 9, .095);
  if (bloom > 0) {
    puffs(
      Color.lerp(const Color(0xFF3F8A52), Color.lerp(flower, const Color(0xFF8E1410), .32), bloom)!,
      1.4,
      .43,
      10,
      .082,
    );
    puffs(Color.lerp(const Color(0xFF4F9A5C), flower, bloom)!, 2.2, .37, 9, .078);
    // Loose blossoms on the sunny side.
    final dot = Paint()..color = tone.on(Color.lerp(flower, const Color(0xFFFFB35C), .55)!);
    for (var i = 0; i < (26 * bloom).round(); i++) {
      final x = (d.unit() - .5) * 2;
      final arch = 1 - x * x;
      canvas.drawCircle(
        crown + Offset(x * h * .43 + sway * 2, h * (.05 - arch * .2 * (.4 + d.unit() * .75))),
        h * (.008 + d.unit() * .009),
        dot,
      );
    }
  }
}

/// A plain round tree for the middle distance.
void paintTree(
  Canvas canvas,
  Offset base,
  double h,
  SkyTone tone, {
  double far = 0,
  Color leaf = const Color(0xFF3F8A52),
  int seed = 1,
}) {
  final d = Dice(seed * 17);
  canvas.drawRect(
    Rect.fromLTWH(base.dx - h * .03, base.dy - h * .4, h * .06, h * .4),
    Paint()..color = tone.haze(const Color(0xFF5D4238), far),
  );
  final body = Paint()..color = tone.haze(leaf, far);
  final light = Paint()..color = tone.haze(Color.lerp(leaf, const Color(0xFFC7E08A), .32)!, far);
  for (final (x, y, r) in const [
    (-.18, -.5, .2),
    (.17, -.48, .21),
    (0.0, -.72, .24),
    (0.0, -.48, .22),
  ]) {
    canvas.drawCircle(base + Offset(x * h, y * h), r * h * (.92 + d.unit() * .16), body);
  }
  canvas.drawCircle(base + Offset(-.07 * h, -.78 * h), h * .14, light);
}

/// A campus building with rows of windows that light up in the evening.
class Block {
  const Block({
    required this.wall,
    this.trim = const Color(0xFFFFF4E2),
    this.floors = 3,
    this.bays = 5,
    this.arches = false,
    this.door = true,
    this.lit = .6,
    this.seed = 1,
  });
  final Color wall;
  final Color trim;
  final int floors;
  final int bays;

  /// Arched windows on the ground floor.
  final bool arches;
  final bool door;

  /// Share of windows with a light on after dark.
  final double lit;
  final int seed;
}

/// Paints the building [b] into [r]. [far] fades it into the horizon, from 0 to
/// 1.
void paintBlock(Canvas canvas, Rect r, SkyTone tone, Block b, {double far = 0, double time = 0}) {
  final wall = tone.haze(b.wall, far);
  final shade = tone.haze(Color.lerp(b.wall, const Color(0xFF2A1A3E), .22)!, far);
  final trim = tone.haze(b.trim, far);
  final glass = tone.haze(Color.lerp(const Color(0xFF9CC6D9), b.wall, .15)!, far);
  final p = Paint();
  canvas.drawRect(r, p..color = wall);
  // The side turned away from the light.
  canvas.drawRect(
    Rect.fromLTRB(r.right - r.width * .14, r.top, r.right, r.bottom),
    p..color = shade,
  );
  canvas
    ..drawRect(
      Rect.fromLTRB(r.left - 3, r.top - r.height * .035, r.right + 3, r.top + r.height * .02),
      p..color = trim,
    )
    ..drawRect(
      Rect.fromLTRB(r.left, r.top + r.height * .02, r.right, r.top + r.height * .04),
      p..color = shade.withValues(alpha: .5),
    );
  final d = Dice(b.seed * 23 + 1);
  final cw = r.width / (b.bays + .6), ch = r.height / (b.floors + .35);
  for (var f = 0; f < b.floors; f++) {
    for (var c = 0; c < b.bays; c++) {
      final ground = f == b.floors - 1;
      final lit = d.chance(b.lit);
      final warmth = d.unit();
      if (ground && b.door && c == b.bays ~/ 2) {
        final door = Rect.fromLTWH(
          r.left + cw * (c + .3) + cw * .16,
          r.bottom - ch * .78,
          cw * .68,
          ch * .78,
        );
        final shape = RRect.fromRectAndCorners(
          door,
          topLeft: Radius.circular(cw * .34),
          topRight: Radius.circular(cw * .34),
        );
        canvas
          ..drawRRect(shape.inflate(2), p..color = trim)
          ..drawRRect(shape, p..color = tone.haze(const Color(0xFF6B3F2E), far));
        if (tone.night > .3) {
          canvas.drawRRect(
            shape,
            p..color = const Color(0xFFFFCF7A).withValues(alpha: tone.night * .75),
          );
        }
        continue;
      }
      final w = Rect.fromLTWH(
        r.left + cw * (c + .3) + cw * .2,
        r.top + ch * (f + .32),
        cw * .6,
        ch * .52,
      );
      final top = Radius.circular(b.arches && ground ? cw * .3 : 1.5);
      final pane = RRect.fromRectAndCorners(w, topLeft: top, topRight: top);
      canvas
        ..drawRRect(pane.inflate(1.4), p..color = trim)
        ..drawRRect(pane, p..color = glass);
      if (lit && tone.night > .12) {
        final glow = Color.lerp(const Color(0xFFFFD27A), const Color(0xFFFFE9B8), warmth)!;
        canvas.drawRRect(
          pane,
          p..color = glow.withValues(alpha: ((tone.night - .12) / .5).clamp(0, 1) * (1 - far * .4)),
        );
      }
      canvas.drawRect(
        Rect.fromLTWH(w.center.dx - .5, w.top, 1, w.height),
        p..color = trim.withValues(alpha: .7),
      );
    }
  }
}

/// The clock tower. Its hands show the hour of the scene.
void paintClockTower(
  Canvas canvas,
  Offset base,
  double h,
  SkyTone tone, {
  required double hour,
  double far = 0,
}) {
  final w = h * .2;
  const brick = Color(0xFFC96A4A);
  final wall = tone.haze(brick, far);
  final shade = tone.haze(Color.lerp(brick, const Color(0xFF2A1A3E), .28)!, far);
  final stone = tone.haze(const Color(0xFFFFF1DC), far);
  final stoneShade = tone.haze(const Color(0xFFD9C3AE), far);
  final p = Paint();
  Rect box(double x, double y, double bw, double bh) =>
      Rect.fromLTWH(base.dx - bw * w / 2 + x * w, base.dy - y * h, bw * w, bh * h);
  final shaft = box(0, .66, 1, .66);
  canvas
    ..drawRect(shaft, p..color = wall)
    ..drawRect(
      Rect.fromLTRB(shaft.right - w * .28, shaft.top, shaft.right, shaft.bottom),
      p..color = shade,
    )
    ..drawRect(box(0, .1, 1.2, .1), p..color = stone)
    ..drawRect(box(0, .68, 1.18, .03), p..color = stone);
  // Slit windows up the shaft.
  for (var i = 0; i < 3; i++) {
    final s = RRect.fromRectAndCorners(
      box(0, .56 - i * .14, .2, .075),
      topLeft: Radius.circular(w * .1),
      topRight: Radius.circular(w * .1),
    );
    canvas.drawRRect(
      s,
      p..color = tone.night > .4 ? const Color(0xFFFFD78A).withValues(alpha: .9) : shade,
    );
  }
  final head = box(0, .88, 1.08, .2);
  canvas
    ..drawRect(head, p..color = wall)
    ..drawRect(
      Rect.fromLTRB(head.right - w * .3, head.top, head.right, head.bottom),
      p..color = shade,
    )
    ..drawRect(box(0, .9, 1.3, .028), p..color = stone)
    ..drawRect(
      Rect.fromLTRB(base.dx + w * .35, base.dy - .9 * h, base.dx + w * .65, base.dy - .872 * h),
      p..color = stoneShade,
    );
  // A small dome and a flag.
  final dome = Path()
    ..moveTo(base.dx - w * .46, base.dy - h * .9)
    ..cubicTo(
      base.dx - w * .56,
      base.dy - h * .97,
      base.dx - w * .16,
      base.dy - h * .985,
      base.dx,
      base.dy - h * 1.03,
    )
    ..cubicTo(
      base.dx + w * .16,
      base.dy - h * .985,
      base.dx + w * .56,
      base.dy - h * .97,
      base.dx + w * .46,
      base.dy - h * .9,
    )
    ..close();
  canvas
    ..drawPath(dome, p..color = tone.haze(const Color(0xFF3F9C8F), far))
    ..drawLine(
      Offset(base.dx, base.dy - h * 1.03),
      Offset(base.dx, base.dy - h * 1.1),
      Paint()
        ..color = stoneShade
        ..strokeWidth = math.max(1, w * .04),
    );

  final c = head.center;
  final r = w * .36;
  canvas
    ..drawCircle(c, r * 1.14, p..color = stone)
    ..drawCircle(
      c,
      r,
      p
        ..color = tone.night > .3
            ? Color.lerp(stone, const Color(0xFFFFE7A6), .8)!
            : const Color(0xFFFFFBF2),
    );
  if (tone.night > .3) {
    canvas.drawCircle(
      c,
      r * 3,
      Paint()
        ..shader = ui.Gradient.radial(c, r * 3, [
          const Color(0xFFFFE7A6).withValues(alpha: .35 * tone.night),
          const Color(0x00FFE7A6),
        ]),
    );
  }
  final hand = Paint()
    ..color = const Color(0xFF2A2030)
    ..strokeCap = StrokeCap.round;
  void draw(double turn, double len, double thick) {
    final a = turn * 2 * math.pi - math.pi / 2;
    canvas.drawLine(
      c,
      c + Offset(math.cos(a), math.sin(a)) * r * len,
      hand..strokeWidth = math.max(.8, r * thick),
    );
  }

  for (var i = 0; i < 12; i += 3) {
    final a = i / 12 * 2 * math.pi;
    canvas.drawCircle(c + Offset(math.cos(a), math.sin(a)) * r * .8, math.max(.5, r * .06), hand);
  }
  draw((hour % 12) / 12, .5, .15);
  draw(hour % 1, .76, .1);
}

/// A street lamp that comes on at dusk.
void paintLamp(Canvas canvas, Offset base, double h, SkyTone tone) {
  final post = Paint()
    ..color = tone.on(const Color(0xFF3A3448))
    ..strokeWidth = math.max(1.4, h * .035)
    ..strokeCap = StrokeCap.round
    ..style = PaintingStyle.stroke;
  final top = base + Offset(0, -h);
  canvas
    ..drawLine(base, top + Offset(0, h * .06), post)
    ..drawPath(
      Path()
        ..moveTo(top.dx, top.dy + h * .1)
        ..quadraticBezierTo(top.dx, top.dy - h * .03, top.dx + h * .17, top.dy),
      post,
    );
  final head = top + Offset(h * .19, h * .03);
  if (tone.night > .2) {
    final k = ((tone.night - .2) / .4).clamp(0.0, 1.0);
    canvas
      ..drawCircle(
        head,
        h * .52,
        Paint()
          ..shader = ui.Gradient.radial(head, h * .52, [
            const Color(0xFFFFE2A0).withValues(alpha: .5 * k),
            const Color(0x00FFE2A0),
          ]),
      )
      ..drawCircle(head, h * .045, Paint()..color = const Color(0xFFFFF2CC));
  }
  canvas.drawPath(
    Path()
      ..moveTo(head.dx - h * .08, head.dy)
      ..quadraticBezierTo(head.dx, head.dy - h * .1, head.dx + h * .08, head.dy)
      ..close(),
    Paint()..color = post.color,
  );
}

/// Somebody walking, small and without a face. [phase] counts steps; keep it at
/// a whole number for a standing person.
void paintWalker(
  Canvas canvas,
  Offset feet,
  double h,
  SkyTone tone, {
  required Color wear,
  Color skin = const Color(0xFFCB9163),
  Color hair = const Color(0xFF241A20),
  Color? bag,
  double phase = 0,
  bool right = true,
}) {
  canvas.save();
  canvas.translate(feet.dx, feet.dy);
  if (!right) canvas.scale(-1, 1);
  final swing = math.sin(phase * math.pi);
  final bob = (math.cos(phase * 2 * math.pi) * .5 + .5) * h * .018;
  canvas.translate(0, -bob);
  final leg = Paint()
    ..color = tone.on(const Color(0xFF332C48))
    ..strokeWidth = h * .1
    ..strokeCap = StrokeCap.round;
  final hip = Offset(0, -h * .42);
  canvas
    ..drawLine(hip, Offset(swing * h * .15, -h * .03 + math.max(0, -swing) * -h * .04), leg)
    ..drawLine(
      hip,
      Offset(-swing * h * .15, -h * .03 + math.max(0, swing) * -h * .04),
      leg..color = tone.on(const Color(0xFF433B5C)),
    );
  if (bag != null) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(-h * .2, -h * .76, h * .16, h * .28),
        Radius.circular(h * .06),
      ),
      Paint()..color = tone.on(bag),
    );
  }
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromLTWH(-h * .11, -h * .8, h * .22, h * .43),
      Radius.circular(h * .09),
    ),
    Paint()..color = tone.on(wear),
  );
  final arm = Paint()
    ..color = tone.on(Color.lerp(wear, const Color(0xFF16143A), .18)!)
    ..strokeWidth = h * .075
    ..strokeCap = StrokeCap.round;
  canvas
    ..drawLine(Offset(0, -h * .71), Offset(-swing * h * .13, -h * .45), arm)
    ..drawCircle(Offset(h * .015, -h * .9), h * .098, Paint()..color = tone.on(skin))
    ..drawArc(
      Rect.fromCircle(center: Offset(h * .002, -h * .915), radius: h * .108),
      math.pi * .82,
      math.pi * 1.0,
      true,
      Paint()..color = tone.on(hair),
    )
    ..restore();
}

/// A few birds crossing the sky.
void paintBirds(
  Canvas canvas,
  Size size,
  SkyTone tone,
  double time, {
  double y = .22,
  int seed = 1,
}) {
  if (tone.night > .6) return;
  final span = size.width + 160;
  final x = (time * 21 + seed * 97) % (span * 2.2) - 80;
  if (x > size.width + 80) return;
  final p = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.6
    ..strokeCap = StrokeCap.round
    ..color = tone.on(const Color(0xFF3A3448)).withValues(alpha: .7);
  for (final (dx, dy, s) in const [
    (0.0, 0.0, 1.0),
    (-19.0, 9.0, .8),
    (-25.0, -9.0, .75),
    (-42.0, 3.0, .65),
  ]) {
    final o = Offset(x + dx, size.height * y + dy + math.sin(time * .9 + dx) * 3);
    final flap = math.sin(time * 9 + dx) * 3.4 * s;
    canvas.drawPath(
      Path()
        ..moveTo(o.dx - 7 * s, o.dy - flap)
        ..quadraticBezierTo(o.dx - 3 * s, o.dy - 2 * s - flap * .4, o.dx, o.dy)
        ..quadraticBezierTo(o.dx + 3 * s, o.dy - 2 * s - flap * .4, o.dx + 7 * s, o.dy - flap),
      p,
    );
  }
}

/// A campus bus seen from the side, facing right. [r] is its body box, wheels
/// included. [turn] rolls the wheels, in turns.
void paintBus(
  Canvas canvas,
  Rect r,
  SkyTone tone, {
  required Color color,
  double turn = 0,
  bool lights = false,
  List<Color?> riders = const [],
  double bounce = 0,
}) {
  final u = r.height;
  final p = Paint();
  final floor = r.bottom - u * .14;
  canvas.drawOval(
    Rect.fromLTRB(r.left + u * .1, r.bottom - u * .05, r.right - u * .05, r.bottom + u * .05),
    p..color = const Color(0xFF120C20).withValues(alpha: .25),
  );
  canvas
    ..save()
    ..translate(0, bounce * u * .02);
  final body = Path()
    ..moveTo(r.left, floor)
    ..lineTo(r.left, r.top + u * .16)
    ..quadraticBezierTo(r.left, r.top, r.left + u * .17, r.top)
    ..lineTo(r.right - u * .3, r.top)
    ..quadraticBezierTo(r.right - u * .06, r.top, r.right - u * .03, r.top + u * .3)
    ..lineTo(r.right, r.top + u * .56)
    ..lineTo(r.right, floor)
    ..close();
  final paintwork = tone.on(color, .7);
  canvas
    ..drawPath(body, p..color = paintwork)
    ..save()
    ..clipPath(body)
    ..drawRect(
      Rect.fromLTRB(r.left, r.top + u * .6, r.right, r.top + u * .69),
      p..color = tone.on(const Color(0xFFFFFFFF), .7),
    )
    ..drawRect(
      Rect.fromLTRB(r.left, r.top + u * .74, r.right, r.bottom),
      p..color = Color.lerp(paintwork, const Color(0xFF16143A), .24)!,
    )
    ..drawRect(
      Rect.fromLTRB(r.left, r.top, r.right, r.top + u * .06),
      p..color = Color.lerp(paintwork, const Color(0xFFFFFFFF), .35)!,
    )
    ..restore();

  // Windows, with whoever is on board.
  final glass = tone.night > .3 || lights
      ? const Color(0xFFFFE4A3)
      : tone.on(const Color(0xFFBFE3F2));
  final left = r.left + u * .13, right = r.right - u * .46;
  final n = math.max(2, ((right - left) / (u * .42)).floor());
  final w = (right - left) / n;
  for (var i = 0; i < n; i++) {
    final pane = RRect.fromRectAndRadius(
      Rect.fromLTWH(left + w * i + u * .02, r.top + u * .15, w - u * .05, u * .34),
      Radius.circular(u * .05),
    );
    canvas.drawRRect(pane, p..color = glass);
    if (i < riders.length && riders[i] != null) {
      canvas
        ..save()
        ..clipRRect(pane)
        ..drawCircle(
          Offset(pane.center.dx, pane.top + u * .16),
          u * .075,
          p..color = const Color(0xFF6E4630),
        )
        ..drawArc(
          Rect.fromCircle(center: Offset(pane.center.dx, pane.top + u * .145), radius: u * .085),
          math.pi,
          math.pi,
          true,
          p..color = const Color(0xFF241A20),
        )
        ..drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(pane.center.dx - u * .11, pane.top + u * .24, u * .22, u * .2),
            Radius.circular(u * .08),
          ),
          p..color = riders[i]!,
        )
        ..restore();
    }
  }
  // Windscreen.
  canvas.drawPath(
    Path()
      ..moveTo(r.right - u * .38, r.top + u * .15)
      ..lineTo(r.right - u * .17, r.top + u * .15)
      ..quadraticBezierTo(r.right - u * .1, r.top + u * .2, r.right - u * .06, r.top + u * .5)
      ..lineTo(r.right - u * .38, r.top + u * .5)
      ..close(),
    p..color = glass,
  );
  if (lights || tone.night > .3) {
    final lamp = Offset(r.right - u * .03, r.top + u * .74);
    canvas
      ..drawPath(
        Path()
          ..moveTo(lamp.dx, lamp.dy - u * .05)
          ..lineTo(lamp.dx + u * 1.3, lamp.dy - u * .1)
          ..lineTo(lamp.dx + u * 1.3, lamp.dy + u * .32)
          ..lineTo(lamp.dx, lamp.dy + u * .05)
          ..close(),
        Paint()
          ..shader = ui.Gradient.linear(lamp, lamp + Offset(u * 1.3, 0), [
            const Color(0x80FFF0B8),
            const Color(0x00FFF0B8),
          ]),
      )
      ..drawCircle(lamp, u * .05, p..color = const Color(0xFFFFF6D6));
  }
  canvas.restore();
  for (final x in [r.left + u * .42, r.right - u * .5]) {
    final c = Offset(x, r.bottom - u * .13);
    canvas
      ..drawCircle(c, u * .15, p..color = const Color(0xFF241C30))
      ..drawCircle(c, u * .075, p..color = const Color(0xFFD9D3E2));
    for (var i = 0; i < 4; i++) {
      final a = turn * 2 * math.pi + i * math.pi / 2;
      canvas.drawCircle(
        c + Offset(math.cos(a), math.sin(a)) * u * .05,
        u * .012,
        p..color = const Color(0xFF241C30),
      );
    }
  }
}
