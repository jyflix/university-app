import 'dart:math' as math;
import 'dart:ui' as ui;

import '../../../core/core.dart';
import '../plant/pot_brush.dart';
import 'bench_plan.dart';
import 'greenhouse_light.dart';

/// What you see through the glass: the hills and the Clock Tower, moving
/// slower than the bench as you walk.
class OutsidePainter extends CustomPainter {
  OutsidePainter(this.plan, this.light, this.walk) : super(repaint: walk);
  final BenchPlan plan;
  final GreenhouseLight light;
  final ScrollController walk;

  static const _slow = .22;

  @override
  void paint(Canvas canvas, Size size) {
    final tone = light.sky;
    final dx = walk.hasClients ? walk.offset : 0.0;
    final wide = Size(size.width + (plan.width - size.width) * _slow, size.height);
    final ground = plan.top - 2;
    final u = plan.unit;
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..translate(-dx.clamp(-40.0, plan.width) * _slow, 0);
    paintHills(canvas, wide, tone, y: ground - 40 * u, seed: 8);
    paintBlock(
      canvas,
      Rect.fromLTWH(wide.width * .1, ground - 60 * u, 150 * u, 90 * u),
      tone,
      const Block(wall: Color(0xFFF1B98C), floors: 2, bays: 6, arches: true, seed: 3),
      far: .3,
    );
    paintClockTower(
      canvas,
      Offset(wide.width * .66, ground + 6),
      128 * u,
      tone,
      hour: light.hour,
      far: .22,
    );
    paintBlock(
      canvas,
      Rect.fromLTWH(wide.width * .72, ground - 52 * u, 120 * u, 80 * u),
      tone,
      const Block(wall: Color(0xFFE79A86), floors: 2, bays: 5, arches: true, seed: 8),
      far: .3,
    );
    for (final (x, h, seed) in const [
      (.02, 88.0, 4),
      (.42, 72.0, 6),
      (.5, 96.0, 9),
      (.93, 84.0, 2),
    ]) {
      paintTree(canvas, Offset(wide.width * x, ground + 8), h * u, tone, far: .32, seed: seed);
    }
    canvas.restore();
    // Old glass: everything outside is a little paler than it really is.
    canvas.drawRect(
      Rect.fromLTRB(0, plan.clear, size.width, size.height),
      Paint()
        ..color = Color.lerp(
          const Color(0xFFEFFAF3),
          tone.low,
          .3,
        )!.withValues(alpha: ui.lerpDouble(.26, .05, tone.night)),
    );
  }

  @override
  bool shouldRepaint(OutsidePainter old) => old.plan != plan || old.light != light;
}

/// The iron and glass of the greenhouse, and the bench that runs through it.
class HousePainter extends CustomPainter {
  HousePainter(this.plan, this.light, this.walk, this.signs, {required this.blooms})
    : super(repaint: walk);
  final BenchPlan plan;
  final GreenhouseLight light;
  final ScrollController walk;

  /// What is painted on the plate of each bay.
  final Map<Stage, TextPainter> signs;

  /// How many have enrolled. The vine has a cluster of flowers for each of them,
  /// up to fourteen.
  final int blooms;

  static const _iron = Color(0xFFFFF8EA),
      _ironDeep = Color(0xFFD8D3C2),
      _wood = Color(0xFFC98A52),
      _woodLight = Color(0xFFE3AC72),
      _woodDeep = Color(0xFF9A6036);

  @override
  void paint(Canvas canvas, Size size) {
    final dx = walk.hasClients ? walk.offset : 0.0;
    final u = plan.unit;
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..translate(-dx, 0);
    _roof(canvas, size, dx);
    _frame(canvas, size, u);
    _lamps(canvas, u);
    _vine(canvas, u);
    _under(canvas, size, u);
    _bench(canvas, u);
    canvas.restore();
  }

  Iterable<double> get _posts sync* {
    for (final b in plan.bays) {
      yield b.from;
    }
    yield plan.width;
  }

  double get _beam => plan.clear + 2;

  /// The sloping panes. They only tint the sky, so the headline stays clear.
  void _roof(Canvas canvas, Size size, double dx) {
    final pane = Paint()
      ..color = Colors.white.withValues(alpha: ui.lerpDouble(.1, .035, light.sky.night));
    // The panes lean towards a point far above whoever is looking.
    final eye = dx + size.width / 2;
    double up(double x) => eye + (x - eye) * .6;
    const wide = 92.0;
    for (var x = -wide * 2; x < plan.width + 200; x += wide * 2) {
      canvas.drawPath(
        Path()..addPolygon([
          Offset(x, _beam),
          Offset(x + wide, _beam),
          Offset(up(x + wide), 0),
          Offset(up(x), 0),
        ], true),
        pane,
      );
    }
  }

  void _frame(Canvas canvas, Size size, double u) {
    final iron = light.on(_iron), deep = light.on(_ironDeep);
    final fill = Paint();
    final bar = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..color = iron.withValues(alpha: .8);
    for (final b in plan.bays) {
      final panes = math.max(2, ((b.to - b.from) / 74).round());
      final pane = (b.to - b.from) / panes;
      final spring = _beam + 26 * u;
      for (var i = 0; i < panes; i++) {
        final x = b.from + i * pane;
        // A round arch in every pane, the way old glasshouses have them.
        canvas.drawPath(
          Path()
            ..moveTo(x, plan.top)
            ..lineTo(x, spring)
            ..cubicTo(x, _beam + 4, x + pane, _beam + 4, x + pane, spring),
          bar,
        );
      }
      final low = plan.top - 58 * u;
      canvas.drawLine(Offset(b.from, low), Offset(b.to, low), bar);
    }
    final shine = Paint()
      ..color = Colors.white.withValues(alpha: ui.lerpDouble(.2, .06, light.sky.night));
    for (var x = 34.0; x < plan.width; x += 212) {
      for (final (o, w) in const [(0.0, 15.0), (22.0, 5.0)]) {
        canvas.drawPath(
          Path()..addPolygon([
            Offset(x + o + 58, _beam + 9),
            Offset(x + o + 58 + w, _beam + 9),
            Offset(x + o + w, plan.top - 60 * u),
            Offset(x + o, plan.top - 60 * u),
          ], true),
          shine,
        );
      }
    }
    for (final x in _posts) {
      canvas
        ..drawRect(Rect.fromLTRB(x - 3.5, _beam, x + 3.5, plan.top), fill..color = iron)
        ..drawRect(Rect.fromLTRB(x + 1, _beam, x + 3.5, plan.top), fill..color = deep);
    }
    canvas
      ..drawRect(Rect.fromLTRB(-60, _beam, plan.width + 60, _beam + 7), fill..color = iron)
      ..drawRect(Rect.fromLTRB(-60, _beam + 5, plan.width + 60, _beam + 7.5), fill..color = deep);
  }

  /// A lamp on every post, with a pool of light around it after dark.
  void _lamps(Canvas canvas, double u) {
    final fill = Paint();
    for (final x in _posts.skip(1)) {
      final at = Offset(x, _beam + 30 * u);
      if (light.lamps > 0) {
        canvas.drawCircle(
          at,
          150 * u,
          Paint()
            ..shader = ui.Gradient.radial(at, 150 * u, [
              const Color(0xFFFFCB7A).withValues(alpha: .5 * light.lamps),
              const Color(0x00FFB45E),
            ]),
        );
      }
      canvas
        ..drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: at - Offset(0, 8 * u), width: 16 * u, height: 5 * u),
            const Radius.circular(2),
          ),
          fill..color = light.on(const Color(0xFF2F6B57)),
        )
        ..drawCircle(
          at,
          6.5 * u,
          fill
            ..color = Color.lerp(
              light.on(const Color(0xFFFFF4E2)),
              const Color(0xFFFFE9B0),
              light.lamps,
            )!,
        );
    }
  }

  /// The bougainvillea over the seeds and sprouts, where there is room above
  /// the plants. It has a cluster of flowers for everybody who enrolled.
  void _vine(Canvas canvas, double u) {
    final from = plan.bays.first.from - 20, to = plan.bays[1].to - 26;
    final d = Dice(41);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.6 * u
      ..color = light.on(const Color(0xFF6B4A33));
    double hang(double x) =>
        _beam + 11 + math.sin(x * .021) * 5 * u + math.sin(x * .05 + 1) * 3 * u;
    final path = Path()..moveTo(from, hang(from));
    for (var x = from; x <= to; x += 12) {
      path.lineTo(x, hang(x));
    }
    canvas.drawPath(path, line);
    final fill = Paint();
    const greens = [Color(0xFF3F8F55), Color(0xFF58A95F), Color(0xFF2F7A4C)];
    for (var x = from; x < to; x += 7.5 * u) {
      final at = Offset(x + d.unit() * 5, hang(x) + (d.unit() - .2) * 15 * u);
      canvas
        ..save()
        ..translate(at.dx, at.dy)
        ..rotate(d.unit() * 6.28)
        ..drawOval(
          Rect.fromCenter(center: Offset.zero, width: 13 * u, height: 7.5 * u),
          fill..color = light.on(greens[d.next(3)]),
        )
        ..restore();
    }
    for (var i = 0; i < math.min(blooms, 14); i++) {
      final x = to - 26 - (i * 97 % (to - from - 70)), y = hang(x) + 9 * u;
      for (var k = 0; k < 6; k++) {
        canvas
          ..save()
          ..translate(x + (d.unit() - .5) * 34 * u, y + (d.unit() - .4) * 24 * u);
        paintBlossom(canvas, (7 + d.unit() * 3) * u, _shaded, spin: d.unit(), shade: false);
        canvas.restore();
      }
    }
  }

  /// The bougainvillea, in the colours it has in the present light.
  late final _shaded = BlossomSpec(
    petals: 3,
    width: .62,
    belly: .5,
    tip: .55,
    core: .12,
    edge: light.on(Flowers.bougainvillea.edge),
    base: light.on(Flowers.bougainvillea.base),
    vein: const Color(0x00000000),
    coreColor: light.on(Flowers.bougainvillea.coreColor),
  );

  void _under(Canvas canvas, Size size, double u) {
    final fill = Paint();
    final floor = size.height - 44;
    canvas
      ..drawRect(
        Rect.fromLTRB(-60, plan.top + 6, plan.width + 60, size.height),
        fill..color = light.low(const Color(0xFF6E8F6A)),
      )
      ..drawRect(
        Rect.fromLTRB(-60, plan.top + 6, plan.width + 60, plan.top + 24),
        fill..color = light.low(const Color(0xFF4F7257)),
      )
      ..drawRect(
        Rect.fromLTRB(-60, floor, plan.width + 60, size.height),
        fill..color = light.low(const Color(0xFFD99A6C)),
      );
    final leg = Paint()..color = light.low(_woodDeep);
    for (final x in _posts) {
      canvas.drawRect(Rect.fromLTRB(x - 6, plan.top + 8, x + 6, floor + 5), leg);
    }
    for (final (i, b) in plan.bays.indexed) {
      final x = b.from + 30 + i * 17 % 40;
      switch (i % 3) {
        case 0:
          _spareNest(canvas, Offset(x, floor + 5), u);
        case 1:
          _sack(canvas, Offset(b.to - 44, floor + 6), u);
        default:
          canvas
            ..save()
            ..translate(b.to - 46, floor + 5)
            ..scale(u * .95);
          paintCan(canvas, light.low);
          canvas.restore();
      }
    }
  }

  /// Empty pots in a stack, waiting for the next enquiry.
  void _spareNest(Canvas canvas, Offset at, double u) {
    final fill = Paint();
    for (var i = 0; i < 3; i++) {
      final y = at.dy - i * 6 * u;
      canvas
        ..drawPath(
          Path()..addPolygon([
            Offset(at.dx - 12 * u, y - 18 * u),
            Offset(at.dx + 12 * u, y - 18 * u),
            Offset(at.dx + 9 * u, y),
            Offset(at.dx - 9 * u, y),
          ], true),
          fill..color = light.low(i.isEven ? const Color(0xFFC96F41) : const Color(0xFFD77B4B)),
        )
        ..drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTRB(at.dx - 14 * u, y - 21 * u, at.dx + 14 * u, y - 16 * u),
            const Radius.circular(2),
          ),
          fill..color = light.low(const Color(0xFFE29163)),
        );
    }
  }

  void _sack(Canvas canvas, Offset at, double u) {
    final fill = Paint();
    canvas
      ..drawPath(
        Path()
          ..moveTo(at.dx - 17 * u, at.dy)
          ..quadraticBezierTo(at.dx - 22 * u, at.dy - 20 * u, at.dx - 12 * u, at.dy - 32 * u)
          ..lineTo(at.dx + 12 * u, at.dy - 32 * u)
          ..quadraticBezierTo(at.dx + 22 * u, at.dy - 20 * u, at.dx + 17 * u, at.dy)
          ..close(),
        fill..color = light.low(const Color(0xFFE6D2A8)),
      )
      ..drawOval(
        Rect.fromCenter(center: Offset(at.dx, at.dy - 32 * u), width: 24 * u, height: 7 * u),
        fill..color = light.low(const Color(0xFF5B3A2B)),
      )
      ..drawOval(
        Rect.fromCenter(center: Offset(at.dx, at.dy - 15 * u), width: 13 * u, height: 13 * u),
        fill..color = light.low(const Color(0xFF6FA35A)),
      );
  }

  void _bench(Canvas canvas, double u) {
    final fill = Paint();
    final top = plan.top;
    for (final b in plan.bays.where(plan.hasRiser)) {
      final r = Rect.fromLTRB(b.from + 12, plan.riser, b.to - 12, top);
      canvas
        ..drawRect(r, fill..color = light.on(const Color(0xFFA9683B)))
        ..drawRect(
          Rect.fromLTWH(r.left - 4, r.top - 2, r.width + 8, 6),
          fill..color = light.on(_woodLight),
        );
    }
    canvas
      ..drawRect(
        Rect.fromLTRB(-60, top - 6, plan.width + 60, top + 3),
        fill..color = light.on(_woodLight),
      )
      ..drawRect(
        Rect.fromLTRB(-60, top + 3, plan.width + 60, top + 15),
        fill..color = light.on(_wood),
      )
      ..drawRect(
        Rect.fromLTRB(-60, top + 13, plan.width + 60, top + 15.5),
        fill..color = light.on(_woodDeep),
      );
    for (final b in plan.bays) {
      final sign = signs[b.stage]!;
      final plate = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset((b.from + b.to) / 2, top + 11),
          width: sign.width + 26,
          height: sign.height + 7,
        ),
        const Radius.circular(5),
      );
      canvas
        ..drawRRect(plate.shift(const Offset(0, 2)), fill..color = const Color(0x3A1C1030))
        ..drawRRect(plate, fill..color = light.on(const Color(0xFF2F6B57)))
        ..drawRRect(plate.deflate(1.8), fill..color = light.on(const Color(0xFFFFF8EA)));
      sign.paint(canvas, plate.center - Offset(sign.width / 2, sign.height / 2));
    }
  }

  @override
  bool shouldRepaint(HousePainter old) =>
      old.plan != plan || old.light != light || old.signs != signs || old.blooms != blooms;
}
