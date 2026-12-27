import 'dart:math' as math;

import '../../../core/core.dart';
import 'plan_layout.dart';

/// The plan as somebody drew it for the wall of the booth: lawns, paths and a
/// small portrait of every building. The dark comes on top of it.
class PlanPainter extends CustomPainter {
  PlanPainter(this.plan, this.hour);
  final PlanLayout plan;
  final double hour;

  /// The buildings are drawn in daylight colours, whatever the hour. Only the
  /// hands of the clock tower follow [hour].
  static const _light = SkyTone(Color(0xFF8FC7E8), Color(0xFFBFE3F2), Color(0xFFF6E6C8), 0);

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint();
    canvas.drawRect(Offset.zero & size, p..color = const Color(0xFF6FAE5F));
    // Mown stripes and darker beds.
    p.color = const Color(0xFF65A358);
    for (var x = -size.height; x < size.width; x += 64) {
      canvas.drawPath(
        Path()..addPolygon([
          Offset(x, size.height),
          Offset(x + 32, size.height),
          Offset(x + 32 + size.height * .4, 0),
          Offset(x + size.height * .4, 0),
        ], true),
        p,
      );
    }
    _paths(canvas);
    _field(canvas);
    final d = Dice(23);
    final trees = <Offset>[];
    for (var i = 0; i < 170 && trees.length < 34; i++) {
      final o = Offset(
        d.unit() * size.width,
        plan.clear - 10 + d.unit() * (size.height - plan.clear + 10),
      );
      if (_free(o)) trees.add(o);
    }
    final things = <(double, void Function())>[
      for (final (i, o) in trees.indexed)
        (
          o.dy,
          () => i % 6 == 2
              ? paintGulmohar(canvas, o, plan.unit * .78, _light, seed: i)
              : paintTree(
                  canvas,
                  o,
                  plan.unit * (.5 + (i % 4) * .07),
                  _light,
                  seed: i,
                  leaf: i.isEven ? const Color(0xFF3F8A52) : const Color(0xFF52995A),
                ),
        ),
      for (final place in University.places)
        if (place.id != 'ground')
          (
            plan.at(place.id).dy - 5,
            () => _building(canvas, place.id, plan.at(place.id) - const Offset(0, 5)),
          ),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    for (final (_, draw) in things) {
      draw();
    }
  }

  bool _free(Offset o) {
    for (final p in University.places) {
      final far = plan.at(p.id) - o;
      if (far.dx.abs() < plan.unit * 1.0 && far.dy > -14 && far.dy < plan.unit * 1.5) return false;
      if (far.distance < plan.unit * .75) return false;
    }
    for (var s = 0.0; s < plan.length; s += 9) {
      if ((plan.along(s).position - o).distance < 14) return false;
    }
    return true;
  }

  void _paths(Canvas canvas) {
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 15
      ..color = const Color(0xFFC79F6B);
    final way = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 11.5
      ..color = const Color(0xFFF0DDB6);
    Path to(String a, String b) => Path()
      ..moveTo(plan.at(a).dx, plan.at(a).dy)
      ..lineTo(plan.at(b).dx, plan.at(b).dy);
    final spokes = [
      to('gate', 'admin'),
      to('admin', 'canteen'),
      to('canteen', 'narmada'),
      to('banyan', 'canteen'),
      to('canteen', 'library'),
      to('library', 'clinic'),
      to('kaveri', 'narmada'),
    ];
    for (final paint in [edge, way]) {
      for (final s in spokes) {
        canvas.drawPath(s, paint);
      }
      canvas.drawPath(plan.loop, paint);
    }
  }

  void _field(Canvas canvas) {
    final u = plan.unit, o = plan.at('ground') - Offset(0, u * .25);
    final p = Paint();
    canvas
      ..drawOval(
        Rect.fromCenter(center: o, width: u * 2.7, height: u * 1.1),
        p..color = const Color(0xFFD9764F),
      )
      ..drawOval(
        Rect.fromCenter(center: o, width: u * 2.3, height: u * .8),
        p..color = const Color(0xFF8CC56C),
      )
      ..drawRect(
        Rect.fromCenter(center: o, width: u * .16, height: u * .42),
        p..color = const Color(0xFFE9D2A4),
      );
  }

  void _building(Canvas c, String id, Offset o) {
    final u = plan.unit;
    void block(double w, double h, Block b) =>
        paintBlock(c, Rect.fromLTWH(o.dx - u * w / 2, o.dy - u * h, u * w, u * h), _light, b);
    switch (id) {
      case 'gate':
        final p = Paint();
        for (final s in const [-1.0, 1.0]) {
          c
            ..drawRect(
              Rect.fromLTWH(o.dx + s * u * .52 - u * .1, o.dy - u * .86, u * .2, u * .9),
              p..color = const Color(0xFFC9714C),
            )
            ..drawRect(
              Rect.fromLTWH(o.dx + s * u * .52 - u * .15, o.dy - u * .92, u * .3, u * .1),
              p..color = const Color(0xFFF8E3C2),
            );
        }
        c.drawPath(
          Path()
            ..moveTo(o.dx - u * .46, o.dy - u * .62)
            ..quadraticBezierTo(o.dx, o.dy - u * 1.16, o.dx + u * .46, o.dy - u * .62),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = u * .17
            ..color = const Color(0xFF3A3050),
        );
        for (var i = 0; i < 6; i++) {
          c.drawRect(
            Rect.fromLTWH(o.dx - u * .42 + i * u * .14, o.dy - u * .3, u * .14, u * .1),
            p..color = i.isEven ? const Color(0xFFDB3515) : const Color(0xFFFFF9EF),
          );
        }
      case 'admin':
        paintClockTower(c, o, u * 1.75, _light, hour: hour);
      case 'banyan':
        block(
          1.7,
          1.05,
          const Block(wall: Color(0xFFF1A97C), floors: 3, bays: 5, arches: true, seed: 2),
        );
      case 'library':
        block(
          1.6,
          .82,
          const Block(wall: Color(0xFF7FB8A4), floors: 2, bays: 5, arches: true, seed: 5),
        );
        c.drawPath(
          Path()
            ..moveTo(o.dx - u * .42, o.dy - u * .82)
            ..arcToPoint(Offset(o.dx + u * .42, o.dy - u * .82), radius: Radius.circular(u * .42))
            ..close(),
          Paint()..color = const Color(0xFF3B7F74),
        );
      case 'canteen':
        block(1.35, .62, const Block(wall: Color(0xFFF7E3B8), floors: 1, bays: 4, seed: 4));
        _awning(c, o - Offset(0, u * .62), u * 1.5, u * .2);
      case 'kaveri':
        block(1.35, 1.2, const Block(wall: Color(0xFFE88A78), floors: 4, bays: 4, seed: 8));
      case 'narmada':
        block(1.35, 1.0, const Block(wall: Color(0xFFB79BD6), floors: 3, bays: 4, seed: 6));
      case 'clinic':
        block(
          1.15,
          .72,
          const Block(
            wall: Color(0xFFF4F1EA),
            trim: Color(0xFF69B59A),
            floors: 2,
            bays: 3,
            seed: 7,
          ),
        );
        final p = Paint()..color = const Color(0xFFDB3515);
        c
          ..drawRect(
            Rect.fromCenter(center: o - Offset(0, u * .86), width: u * .3, height: u * .1),
            p,
          )
          ..drawRect(
            Rect.fromCenter(center: o - Offset(0, u * .86), width: u * .1, height: u * .3),
            p,
          );
      case 'bus':
        c.drawRect(
          Rect.fromLTWH(o.dx - u * .72, o.dy - u * .98, u * 1.44, u * .12),
          Paint()..color = const Color(0xFF3B6FB5),
        );
        for (final s in const [-1.0, 1.0]) {
          c.drawRect(
            Rect.fromLTWH(o.dx + s * u * .64 - 1.5, o.dy - u * .9, 3, u * .9),
            Paint()..color = const Color(0xFF4A5B7A),
          );
        }
        paintBus(
          c,
          Rect.fromLTWH(o.dx - u * .56, o.dy - u * .62, u * 1.12, u * .6),
          _light,
          color: const Color(0xFFF2B21E),
        );
      case 'hall':
        block(
          1.5,
          .74,
          const Block(wall: Color(0xFFF2C46C), floors: 1, bays: 5, arches: true, seed: 3),
        );
        c.drawPath(
          Path()..addPolygon([
            Offset(o.dx - u * .8, o.dy - u * .74),
            Offset(o.dx, o.dy - u * 1.14),
            Offset(o.dx + u * .8, o.dy - u * .74),
          ], true),
          Paint()..color = const Color(0xFF9C4A3A),
        );
    }
  }

  void _awning(Canvas c, Offset top, double w, double h) {
    const n = 6;
    for (var i = 0; i < n; i++) {
      final r = Rect.fromLTWH(top.dx - w / 2 + i * w / n, top.dy, w / n, h);
      c.drawRRect(
        RRect.fromRectAndCorners(
          r,
          bottomLeft: Radius.circular(math.min(4, w / n / 2)),
          bottomRight: Radius.circular(math.min(4, w / n / 2)),
        ),
        Paint()..color = i.isEven ? const Color(0xFFDB3515) : const Color(0xFFFFF4E2),
      );
    }
  }

  @override
  bool shouldRepaint(PlanPainter old) =>
      old.plan != plan || (old.hour * 12).floor() != (hour * 12).floor();
}
