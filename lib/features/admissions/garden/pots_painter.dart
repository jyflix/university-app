import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;

import '../../../core/core.dart';
import '../../shared/applicants/plant_brush.dart';
import '../plant/pot_brush.dart';
import '../plant/pot_motion.dart';
import 'bench_plan.dart';
import 'greenhouse_light.dart';

/// Everything in the greenhouse that is alive: rain on the glass, the gecko,
/// the plants in their pots, and a butterfly that sits down on whoever is
/// ready to move on.
class PotsPainter extends CustomPainter {
  PotsPainter(
    this.plan,
    this.light,
    this.motion,
    this.walk,
    this.time,
    this.names, {
    required this.picked,
    required this.ready,
    required this.hint,
  }) : super(repaint: Listenable.merge([motion, walk, time]));
  final BenchPlan plan;
  final GreenhouseLight light;
  final PotMotion motion;
  final ScrollController walk;
  final ValueNotifier<double> time;
  final Map<String, TextPainter> names;
  final String? picked;

  /// The ids of the files that could move on, without the enquiries and those in
  /// flower. The butterfly visits these.
  final List<String> ready;

  /// Shows that the picked plant can be pulled up.
  final bool hint;

  @override
  void paint(Canvas canvas, Size size) {
    final dx = walk.hasClients ? walk.offset : 0.0, t = time.value;
    final from = dx - 70, to = dx + size.width + 70;
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..translate(-dx, 0);
    _rain(canvas, dx, size, t);
    _gecko(canvas, t);
    final seen = [
      for (final e in motion.pots.entries)
        if (e.value.at.dx > from && e.value.at.dx < to) e,
    ];
    // The back row is painted first. Plants that move come last, so they pass in
    // front of the others, the one with the longest way at the very front.
    double order(MapEntry<String, MovingPot> e) =>
        e.value.held || !e.value.grown || e.value.lift > 1
        ? 9999 + (e.value.goal - e.value.at).distance
        : e.value.at.dy;
    seen.sort((a, b) => order(a).compareTo(order(b)));
    final brush = PotBrush(canvas, light.on, t);
    for (final MapEntry(key: id, value: pot) in seen) {
      brush.pot(pot, name: names[id], picked: id == picked);
      if (id == picked && hint) brush.nudge(pot);
    }
    _butterfly(canvas, t);
    canvas.restore();
  }

  void _rain(Canvas canvas, double dx, Size size, double t) {
    // A shower every few minutes, and never while the picture stands still.
    final wet = ((math.sin(t * .04 - 1.1) - .55) / .3).clamp(0.0, 1.0);
    if (wet <= 0) return;
    final line = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.5;
    final top = plan.clear + 12, tall = plan.top - top;
    for (var i = 0; i < 46; i++) {
      final s = Dice(i * 17 + 1);
      final x = dx + s.unit() * size.width, pace = .5 + s.unit() * .8;
      final f = (t * pace + s.unit()) % 1;
      final y = top + f * tall, l = 7 + s.unit() * 12;
      canvas.drawLine(
        Offset(x, y),
        Offset(x - 1.5, math.min(plan.top, y + l)),
        line..color = Colors.white.withValues(alpha: wet * .55 * math.sin(f * math.pi)),
      );
    }
  }

  /// Lives on the glass above the sprouts. It stays put for a while, then it is
  /// somewhere else.
  void _gecko(Canvas canvas, double t) {
    final home = plan.bay(Stage.applied);
    const places = [
      Offset(.2, .34),
      Offset(.44, .26),
      Offset(.7, .36),
      Offset(.9, .24),
      Offset(.55, .3),
    ];
    final turn = t / 11, i = turn.floor();
    final run = Curves.easeInOut.transform(((turn % 1) * 11 / .9).clamp(0, 1));
    Offset place(int k) {
      final o = places[k % places.length];
      return Offset(
        home.from + (home.to - home.from) * o.dx,
        plan.clear + (plan.top - plan.clear) * o.dy,
      );
    }

    final a = place(i), b = place(i + 1);
    final at = Offset.lerp(a, b, run)!;
    final moving = run < 1;
    final heading = (b - a).direction + math.pi / 2;
    final wave = moving ? math.sin(t * 34) * .3 : 0.0;
    final skin = Paint()..color = light.on(const Color(0xFFA9C46C));
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.4
      ..color = skin.color;
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..rotate(heading)
      ..scale(plan.unit * .95);
    for (final (y, s) in const [(-6.0, 1.0), (6.0, -1.0)]) {
      for (final side in const [-1.0, 1.0]) {
        final reach = 9 + wave * side * s * 9;
        canvas
          ..drawLine(Offset(0, y), Offset(side * 9, y - reach * s * .5), line)
          ..drawCircle(Offset(side * 9.6, y - reach * s * .5), 2, skin);
      }
    }
    canvas
      ..drawPath(
        Path()
          ..moveTo(-3, 9)
          ..quadraticBezierTo(6 + wave * 14, 20, 1 + math.sin(t * .8) * 4, 29)
          ..quadraticBezierTo(4 + wave * 10, 18, 3, 9)
          ..close(),
        skin,
      )
      ..drawOval(const Rect.fromLTRB(-4.6, -11, 4.6, 12), skin)
      ..drawOval(const Rect.fromLTRB(-4.4, -20, 4.4, -8), skin);
    final spot = Paint()..color = light.on(const Color(0xFF7E9A48));
    for (var k = 0; k < 4; k++) {
      canvas.drawCircle(Offset(k.isEven ? -1.4 : 1.6, -7 + k * 5), 1.2, spot);
    }
    final eye = Paint()..color = const Color(0xFF241C30);
    canvas
      ..drawCircle(const Offset(-3.2, -15.5), 1.2, eye)
      ..drawCircle(const Offset(3.2, -15.5), 1.2, eye)
      ..restore();
  }

  void _butterfly(Canvas canvas, double t) {
    final perches = [
      for (final id in ready)
        if (motion.pots[id] case final p? when p.grown && p.lift < 1 && p.growth > 1.5) p,
    ];
    if (perches.isEmpty) return;
    Offset perch(int i) {
      final p = perches[i % perches.length];
      final up = stemAt(p.growth) * p.look.tall + (p.growth > 2.4 ? 20 : 8);
      return p.at + Offset(math.sin(breeze(p, t)) * up * .6 * p.unit, -up * p.unit);
    }

    final turn = t / 8, i = turn.floor();
    final f = perches.length == 1 ? 1.0 : ((turn % 1) * 8 / 2.6).clamp(0.0, 1.0);
    final e = Curves.easeInOut.transform(f);
    final air = math.sin(f * math.pi);
    final at =
        Offset.lerp(perch(i), perch(i + 1), e)! +
        Offset(math.sin(t * 5) * 7 * air, -26 * air + math.sin(t * 7) * 5 * air);
    final flap = f < 1 ? .25 + .75 * math.sin(t * 22).abs() : .62 + .38 * math.sin(t * 1.6);
    final wing = Paint()..color = light.on(const Color(0xFFFF9D2E));
    final edge = Paint()..color = light.on(const Color(0xFF5B2A1A));
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..rotate(.25 + air * .3)
      ..scale(plan.unit * 1.05);
    for (final side in const [-1.0, 1.0]) {
      canvas
        ..save()
        ..scale(side * flap, 1)
        ..drawPath(_wing, edge)
        ..translate(1.4, -.2)
        ..scale(.76)
        ..drawPath(_wing, wing)
        ..restore();
    }
    canvas
      ..drawRRect(RRect.fromLTRBR(-1.1, -6, 1.1, 5, const Radius.circular(1.2)), edge)
      ..restore();
  }

  static final _wing = Path()
    ..moveTo(0, -1)
    ..cubicTo(3, -10, 13, -12, 13, -5)
    ..cubicTo(13, -1, 8, 0, 6, 0)
    ..cubicTo(10, 1, 10, 8, 5, 7.6)
    ..cubicTo(2, 7, .6, 3, 0, 2)
    ..close();

  @override
  bool shouldRepaint(PotsPainter old) =>
      old.plan != plan ||
      old.light != light ||
      old.picked != picked ||
      old.names != names ||
      old.hint != hint ||
      !listEquals(old.ready, ready);
}
