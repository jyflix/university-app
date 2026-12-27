import 'dart:math' as math;

import '../../../core/core.dart';

/// What the land beside the road looks like.
enum Land { campus, fields, lake, town, market }

/// The land around a stop, guessed from its name.
Land landAt(String stop) {
  final name = stop.toLowerCase();
  if (const ['bay', 'gate'].any(name.contains)) return Land.campus;
  if (const ['market'].any(name.contains)) return Land.market;
  if (const ['lake', 'boat'].any(name.contains)) return Land.lake;
  return Land.town;
}

/// The country around Vanagiri as it goes by: hills that hardly move, fields,
/// houses, telegraph poles, and the road under the wheels. What is in view
/// keeps its kind of land until it has gone by, even when the land changes.
class Country {
  final _middle = <int, Land>{};
  final _far = <int, Land>{};
  Size _hillsFor = Size.zero;
  final _hills = <Path>[];

  static const _pace = 82.0, _field = 128.0;

  /// The height of the horizon on the screen. [road] is the far edge of the road.
  static double horizonOf(Size size, double road) => road - size.height * .17;

  /// Paints everything behind the bus. [road] is the far edge of the road,
  /// [s] how far the bus has come in pixels, and [home] where the Bus Bay is
  /// on that way, if it is known. The clock tower stands there and nowhere
  /// else.
  void paintBehind(
    Canvas canvas,
    Size size,
    SkyTone tone, {
    required double road,
    required double clear,
    required double s,
    required double? home,
    required Land land,
    required double time,
    required double hour,
  }) {
    final horizon = horizonOf(size, road);
    _paintHills(canvas, size, tone, horizon, s);
    _paintFields(canvas, size, tone, horizon, road, s * .24, land);
    _paintMiddle(
      canvas,
      size,
      tone,
      road,
      clear,
      s * .5,
      home == null ? null : (home * .5 / _pace).round() + 1,
      land,
      time,
      hour,
    );
    _paintPoles(canvas, size, tone, road, math.min(size.height * .33, road - clear - 8), s * .8);
  }

  void _paintHills(Canvas canvas, Size size, SkyTone tone, double horizon, double s) {
    // Each ridge is two screens wide and repeats after one, so it is built once
    // and only shifted.
    if (_hillsFor != size) {
      _hillsFor = size;
      _hills.clear();
      for (final (seed, rise) in const [(1.0, 46.0), (4.0, 30.0)]) {
        final p = Path()..moveTo(0, 90);
        for (var x = 0.0; x <= size.width * 2 + 8; x += 8) {
          final a = x / size.width * 2 * math.pi;
          p.lineTo(
            x,
            -(math.sin(a + seed) * .5 +
                    math.sin(a * 2 + seed * 2.3) * .28 +
                    math.sin(a * 5 + seed) * .07 +
                    .42) *
                rise,
          );
        }
        _hills.add(
          p
            ..lineTo(size.width * 2 + 8, 90)
            ..close(),
        );
      }
    }
    for (final (i, pace, color, far) in const [
      (0, .03, Color(0xFF6C93B8), .42),
      (1, .07, Color(0xFF4F9271), .3),
    ]) {
      canvas
        ..save()
        ..translate(-((s * pace) % size.width), horizon + 6)
        ..drawPath(_hills[i], Paint()..color = tone.haze(color, far))
        ..restore();
    }
  }

  void _paintFields(
    Canvas canvas,
    Size size,
    SkyTone tone,
    double horizon,
    double road,
    double s,
    Land land,
  ) {
    final p = Paint();
    canvas.drawRect(
      Rect.fromLTRB(0, horizon, size.width, road),
      p..color = tone.haze(const Color(0xFF8CBF63), .1),
    );
    final first = (s / _field).floor() - 1, last = ((s + size.width) / _field).ceil() + 1;
    _far.removeWhere((i, _) => i < first - 1);
    final deep = road - horizon;
    const greens = [
      Color(0xFFA9CF6B),
      Color(0xFF6FAE5C),
      Color(0xFFD9CF74),
      Color(0xFF86BE66),
      Color(0xFF5F9F58),
    ];
    for (var i = first; i < last; i++) {
      final here = _far.putIfAbsent(i, () => land);
      final x = i * _field - s;
      final water = here == Land.lake;
      // Edges lean, as the rows of a field do from a moving window.
      Path patch(double from, double to) => Path()
        ..moveTo(x + 26 - from * 40, horizon + deep * from)
        ..lineTo(x + _field + 27 - from * 40, horizon + deep * from)
        ..lineTo(x + _field + 27 - to * 40, horizon + deep * to)
        ..lineTo(x + 26 - to * 40, horizon + deep * to)
        ..close();
      if (water) {
        canvas.drawPath(
          patch(0, 1),
          p..color = Color.lerp(tone.on(const Color(0xFF5FB4D9)), tone.low, .25)!,
        );
        final shine = Paint()
          ..strokeWidth = 1.6
          ..strokeCap = StrokeCap.round
          ..color = Color.lerp(tone.low, Colors.white, .4)!.withValues(alpha: .7);
        for (var k = 0; k < 4; k++) {
          final y = horizon + deep * (.12 + k * .16), sx = x + 14 + (i * 37 + k * 53) % 90;
          canvas.drawLine(Offset(sx, y), Offset(sx + 9 + k * 5, y), shine);
        }
        if (i.isEven) _boat(canvas, Offset(x + 60, horizon + deep * .3), deep * .5, tone, i);
        continue;
      }
      canvas
        ..drawPath(patch(0, .42), p..color = tone.haze(greens[(i * 3) % 5], .3))
        ..drawPath(patch(.42, 1), p..color = tone.haze(greens[(i * 2 + 1) % 5], .12));
      if (here == Land.fields) {
        final row = Paint()
          ..strokeWidth = 1.5
          ..color = tone.haze(const Color(0xFF3F7F45), .25).withValues(alpha: .55);
        for (var k = 1; k < 6; k++) {
          final dx = _field * k / 6;
          canvas.drawLine(
            Offset(x + 26 - 16.8 + dx, horizon + deep * .42),
            Offset(x + 26 - 40 + dx, road),
            row,
          );
        }
      }
    }
  }

  static void _boat(Canvas canvas, Offset at, double h, SkyTone tone, int seed) {
    final p = Paint();
    canvas
      ..drawPath(
        Path()
          ..moveTo(at.dx, at.dy - h)
          ..quadraticBezierTo(at.dx + h * .55, at.dy - h * .4, at.dx + h * .44, at.dy - 2)
          ..lineTo(at.dx, at.dy - 2)
          ..close(),
        p..color = tone.haze(seed % 4 == 0 ? const Color(0xFFE5391C) : const Color(0xFFFFF4E2), .1),
      )
      ..drawPath(
        Path()
          ..moveTo(at.dx - h * .42, at.dy)
          ..lineTo(at.dx + h * .52, at.dy)
          ..lineTo(at.dx + h * .34, at.dy + h * .2)
          ..lineTo(at.dx - h * .28, at.dy + h * .2)
          ..close(),
        p..color = tone.haze(const Color(0xFF8A5335), .1),
      );
  }

  void _paintMiddle(
    Canvas canvas,
    Size size,
    SkyTone tone,
    double road,
    double clear,
    double s,
    int? tower,
    Land land,
    double time,
    double hour,
  ) {
    final first = (s / _pace).floor() - 2, last = ((s + size.width) / _pace).ceil() + 1;
    _middle.removeWhere((i, _) => i < first - 1);
    // Trees and houses stay below the headline.
    final h = math.min(size.height * .27, (road - clear - 4) / 1.12);
    for (var i = first; i < last; i++) {
      final here = i == tower ? Land.campus : _middle.putIfAbsent(i, () => land);
      final d = Dice(i * 31 + 7);
      final kind = d.next(4);
      final base = Offset(i * _pace - s + _pace / 2, road + 1);
      switch (here) {
        case Land.campus when i == tower:
          paintClockTower(
            canvas,
            base,
            math.min(h * 1.34, (road - clear - 4) / 1.1),
            tone,
            hour: hour,
            far: .06,
          );
        case Land.campus when i.isOdd:
          paintGulmohar(canvas, base, h * (.8 + d.unit() * .2), tone, time: time, seed: i);
        case Land.campus:
          _block(
            canvas,
            base,
            _pace * 1.5,
            h * .62,
            tone,
            Block(
              wall: const [Color(0xFFF1B98C), Color(0xFFE79A86)][kind % 2],
              floors: 2,
              bays: 4,
              arches: true,
              seed: i,
            ),
          );
        case Land.fields:
          switch (kind) {
            case 0 || 1:
              _palm(
                canvas,
                base + Offset(d.unit() * 20, 0),
                h * (.75 + d.unit() * .3),
                tone,
                time,
                i,
              );
            case 2:
              _hut(canvas, base, h * .34, tone);
            default:
              _ox(canvas, base, h * .2, tone, time + i);
          }
        case Land.lake:
          kind < 2
              ? _palm(canvas, base, h * (.7 + d.unit() * .35), tone, time, i)
              : (kind == 2 ? paintTree(canvas, base, h * .5, tone, far: .08, seed: i) : null);
        case Land.town:
          _house(canvas, base, _pace * (.86 + d.unit() * .3), h * (.44 + d.unit() * .34), tone, i);
          if (kind == 0) {
            paintTree(canvas, base + const Offset(38, 0), h * .5, tone, far: .05, seed: i);
          }
        case Land.market:
          i % 3 == 0
              ? _house(canvas, base, _pace, h * .66, tone, i)
              : _stall(canvas, base, _pace * .84, h * .42, tone, i);
      }
    }
  }

  static void _block(Canvas canvas, Offset base, double w, double h, SkyTone tone, Block b) =>
      paintBlock(canvas, Rect.fromLTWH(base.dx - w / 2, base.dy - h, w, h), tone, b, far: .06);

  static const _walls = [
    Color(0xFFF2C27B),
    Color(0xFF8CC5BC),
    Color(0xFFE79A86),
    Color(0xFFC9B6E4),
    Color(0xFFF1DDB5),
    Color(0xFF9DBFE0),
  ];

  /// A narrow town house with a water tank on the roof and washing outside.
  static void _house(Canvas canvas, Offset base, double w, double h, SkyTone tone, int i) {
    final p = Paint();
    final r = Rect.fromLTWH(base.dx - w / 2, base.dy - h, w, h);
    _block(
      canvas,
      base,
      w,
      h,
      tone,
      Block(wall: _walls[i % 6], floors: h > 66 ? 3 : 2, bays: 3, seed: i, lit: .7),
    );
    if (i.isEven) {
      canvas
        ..drawRRect(
          RRect.fromLTRBR(
            r.left + w * .16,
            r.top - 17,
            r.left + w * .42,
            r.top - 3,
            const Radius.circular(3),
          ),
          p..color = tone.haze(const Color(0xFF2B2A3E), .1),
        )
        ..drawRect(
          Rect.fromLTRB(r.left + w * .19, r.top - 4, r.left + w * .39, r.top),
          p..color = tone.haze(const Color(0xFF9A6A4A), .1),
        );
    } else {
      final line = Paint()
        ..strokeWidth = 1.2
        ..color = tone.on(const Color(0xFF3A3448));
      canvas.drawLine(Offset(r.left + 8, r.top - 13), Offset(r.right - 8, r.top - 11), line);
      for (final (k, c) in const [
        (.24, Color(0xFFDB3515)),
        (.42, Color(0xFFFFF4E2)),
        (.62, Color(0xFF2F6FE0)),
      ]) {
        canvas.drawRect(
          Rect.fromLTWH(r.left + w * k, r.top - 12, w * .13, 9),
          p..color = tone.on(c),
        );
      }
    }
  }

  static void _stall(Canvas canvas, Offset base, double w, double h, SkyTone tone, int i) {
    final p = Paint();
    final l = base.dx - w / 2;
    const cloth = [Color(0xFFDB3515), Color(0xFF1E9E86), Color(0xFF2F6FE0), Color(0xFFD65A9E)];
    const heaps = [Color(0xFFF27A1A), Color(0xFF3F9A4B), Color(0xFFD8301F), Color(0xFFFFC52B)];
    canvas
      ..drawRect(
        Rect.fromLTRB(l + 4, base.dy - h * .84, l + w - 4, base.dy),
        p
          ..color = tone.night > .3
              ? Color.lerp(const Color(0xFFFFCF7A), const Color(0xFF6B3F2E), .35)!
              : tone.on(const Color(0xFF7A5344)),
      )
      ..drawRect(
        Rect.fromLTRB(l, base.dy - h * .3, l + w, base.dy),
        p..color = tone.on(const Color(0xFFB9763A)),
      );
    for (var k = 0; k < 4; k++) {
      final c = Offset(l + w * (.14 + k * .24), base.dy - h * .3);
      canvas.drawArc(
        Rect.fromCenter(center: c, width: w * .22, height: h * .3),
        math.pi,
        math.pi,
        true,
        p..color = tone.on(heaps[(k + i) % 4]),
      );
    }
    const n = 6;
    final sw = (w + 10) / n;
    for (var k = 0; k < n; k++) {
      final x = l - 5 + sw * k;
      canvas.drawPath(
        Path()
          ..moveTo(x + (k < n / 2 ? 3 : 0), base.dy - h)
          ..lineTo(x + sw, base.dy - h)
          ..lineTo(x + sw, base.dy - h * .72)
          ..arcToPoint(Offset(x, base.dy - h * .72), radius: Radius.circular(sw / 2))
          ..close(),
        p..color = tone.on(k.isEven ? cloth[i % 4] : const Color(0xFFFFF4E2)),
      );
    }
  }

  static void _hut(Canvas canvas, Offset base, double h, SkyTone tone) {
    final p = Paint();
    canvas
      ..drawRect(
        Rect.fromLTWH(base.dx - h * .7, base.dy - h * .56, h * 1.4, h * .56),
        p..color = tone.haze(const Color(0xFFE0A27A), .08),
      )
      ..drawRect(
        Rect.fromLTWH(base.dx - h * .16, base.dy - h * .44, h * .32, h * .44),
        p
          ..color = tone.night > .3
              ? const Color(0xFFFFCF7A)
              : tone.haze(const Color(0xFF6B3F2E), .08),
      )
      ..drawPath(
        Path()
          ..moveTo(base.dx - h * .95, base.dy - h * .48)
          ..lineTo(base.dx - h * .4, base.dy - h)
          ..lineTo(base.dx + h * .4, base.dy - h)
          ..lineTo(base.dx + h * .95, base.dy - h * .48)
          ..close(),
        p..color = tone.haze(const Color(0xFFC08A48), .08),
      );
  }

  static void _palm(Canvas canvas, Offset base, double h, SkyTone tone, double time, int seed) {
    final lean = (seed % 5 - 2) * h * .045;
    final top = base + Offset(lean + math.sin(time * .7 + seed) * h * .012, -h * .8);
    canvas.drawPath(
      Path()
        ..moveTo(base.dx - h * .03, base.dy)
        ..quadraticBezierTo(base.dx - h * .01, base.dy - h * .4, top.dx - h * .013, top.dy)
        ..lineTo(top.dx + h * .013, top.dy)
        ..quadraticBezierTo(base.dx + h * .025, base.dy - h * .4, base.dx + h * .03, base.dy)
        ..close(),
      Paint()..color = tone.haze(const Color(0xFF8A6248), .1),
    );
    final leaf = Paint();
    for (final (i, a) in const [
      (0, -2.95),
      (1, -2.4),
      (2, -1.85),
      (3, -1.3),
      (4, -.75),
      (5, -.2),
    ]) {
      final sway = a + math.sin(time * .9 + seed + i) * .04;
      final tip = top + Offset(math.cos(sway), math.sin(sway)) * h * .34 + Offset(0, h * .11);
      final mid = top + Offset(math.cos(sway), math.sin(sway)) * h * .2;
      canvas.drawPath(
        Path()
          ..moveTo(top.dx, top.dy)
          ..quadraticBezierTo(mid.dx, mid.dy - h * .06, tip.dx, tip.dy)
          ..quadraticBezierTo(mid.dx, mid.dy + h * .035, top.dx, top.dy)
          ..close(),
        leaf..color = tone.haze(i.isEven ? const Color(0xFF3F8A52) : const Color(0xFF2C6B43), .08),
      );
    }
    canvas
      ..drawCircle(
        top + Offset(-h * .025, h * .025),
        h * .028,
        leaf..color = tone.haze(const Color(0xFFB9763A), .08),
      )
      ..drawCircle(top + Offset(h * .025, h * .03), h * .028, leaf);
  }

  static void _ox(Canvas canvas, Offset base, double h, SkyTone tone, double t) {
    final p = Paint()..color = tone.on(const Color(0xFFF3E7D6));
    final leg = Paint()
      ..strokeWidth = h * .13
      ..strokeCap = StrokeCap.round
      ..color = tone.on(const Color(0xFFD9C7B2));
    for (final x in const [-.52, -.34, .3, .46]) {
      canvas.drawLine(base + Offset(h * x, -h * .4), base + Offset(h * x, -h * .06), leg);
    }
    // The head is down to graze, and comes up now and then.
    final nod = math.sin(t * .5) > .3 ? .34 : -.06;
    final head = base + Offset(h * .86, -h * (.62 - nod));
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(base.dx - h * .66, base.dy - h * .84, h * 1.3, h * .5),
          Radius.circular(h * .22),
        ),
        p,
      )
      ..drawOval(
        Rect.fromCenter(center: base + Offset(h * .32, -h * .86), width: h * .4, height: h * .26),
        p,
      )
      ..drawLine(
        base + Offset(h * .52, -h * .66),
        head,
        leg
          ..strokeWidth = h * .26
          ..color = p.color,
      )
      ..drawOval(Rect.fromCenter(center: head, width: h * .42, height: h * .26), p)
      ..drawPath(
        Path()
          ..moveTo(head.dx - h * .1, head.dy - h * .1)
          ..quadraticBezierTo(
            head.dx - h * .2,
            head.dy - h * .34,
            head.dx + h * .02,
            head.dy - h * .4,
          ),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = h * .06
          ..strokeCap = StrokeCap.round
          ..color = tone.on(const Color(0xFFDB3515)),
      );
  }

  static void _paintPoles(Canvas canvas, Size size, SkyTone tone, double road, double h, double s) {
    const apart = 236.0;
    final wood = Paint()
      ..strokeWidth = 3.4
      ..strokeCap = StrokeCap.round
      ..color = tone.haze(const Color(0xFF5D4238), .12);
    final wire = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = tone.on(const Color(0xFF3A3448)).withValues(alpha: .6);
    final first = (s / apart).floor() - 1, last = ((s + size.width) / apart).ceil();
    for (var i = first; i <= last; i++) {
      final x = i * apart - s + 40;
      canvas
        ..drawLine(Offset(x, road), Offset(x, road - h), wood)
        ..drawLine(Offset(x - 11, road - h + 7), Offset(x + 11, road - h + 7), wood);
      for (final dx in const [-9.0, 9.0]) {
        canvas.drawPath(
          Path()
            ..moveTo(x + dx, road - h + 5)
            ..quadraticBezierTo(x + dx + apart / 2, road - h + 27, x + dx + apart, road - h + 5),
          wire,
        );
      }
      if (i % 3 == 0 && tone.night < .6) {
        // Three birds on the wire.
        for (final k in const [.34, .4, .52]) {
          canvas.drawOval(
            Rect.fromCenter(
              center: Offset(x + 9 + apart * k, road - h + 5 + 44 * k * (1 - k) - 3),
              width: 7,
              height: 5,
            ),
            Paint()..color = wire.color.withValues(alpha: .9),
          );
        }
      }
    }
  }

  /// Paints the road, and the ground on this side of it from [near] down: grass,
  /// with [paved] stretches, each from its left to its right edge, where people
  /// wait. [v] is the speed of the bus.
  void paintRoad(
    Canvas canvas,
    Size size,
    SkyTone tone, {
    required double road,
    required double near,
    required double s,
    required double v,
    required List<(double, double)> paved,
  }) {
    final p = Paint();
    canvas
      ..drawRect(
        Rect.fromLTRB(0, road - 1, size.width, road + 5),
        p..color = tone.on(const Color(0xFFD9C3A0)),
      )
      ..drawRect(
        Rect.fromLTRB(0, road + 5, size.width, near),
        p..color = tone.on(const Color(0xFF58546A)),
      )
      ..drawRect(
        Rect.fromLTRB(0, road + 5, size.width, road + 8),
        p..color = tone.on(const Color(0xFF454257)),
      );
    const apart = 74.0;
    final y = road + 8 + (near - road - 8) * .36;
    for (var x = -(s % apart) - apart; x < size.width + apart; x += apart) {
      canvas.drawPath(
        Path()
          ..moveTo(x + 2, y)
          ..lineTo(x + 34, y)
          ..lineTo(x + 32, y + 3.4)
          ..lineTo(x, y + 3.4)
          ..close(),
        p..color = tone.on(const Color(0xFFFFF4E2)),
      );
    }
    canvas.drawRect(
      Rect.fromLTRB(0, near, size.width, size.height),
      p..color = tone.on(const Color(0xFF6FA85C)),
    );
    for (final (from, to) in paved) {
      if (to < -20 || from > size.width) continue;
      final left = math.max(-20.0, from), right = math.min(size.width + 40, to);
      canvas.drawPath(
        Path()
          ..moveTo(left, near)
          ..lineTo(right, near)
          ..lineTo(right + 16, size.height)
          ..lineTo(left - 16, size.height)
          ..close(),
        p..color = tone.on(const Color(0xFFDCC7A6)),
      );
    }
    canvas.drawRect(
      Rect.fromLTRB(0, near, size.width, near + 3.5),
      p..color = tone.on(const Color(0xFFFFF4E2)),
    );
    _paintGrass(canvas, size, tone, near, s, v, paved);
  }

  /// Tufts of grass and stones that rush past in front.
  void _paintGrass(
    Canvas canvas,
    Size size,
    SkyTone tone,
    double near,
    double s,
    double v,
    List<(double, double)> paved,
  ) {
    const apart = 41.0;
    final first = (s / apart).floor() - 1, last = ((s + size.width) / apart).ceil() + 1;
    final blade = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.6;
    for (var i = first; i < last; i++) {
      final d = Dice(i * 13 + 5);
      final x = i * apart - s + d.unit() * 30, y = near + 10 + d.unit() * 20;
      final long = v * .055;
      if (paved.any((stretch) => x > stretch.$1 - 24 && x < stretch.$2 + 24)) continue;
      if (d.chance(.24)) {
        canvas.drawOval(
          Rect.fromLTWH(x, y - 4, 11 + long, 6),
          Paint()..color = tone.on(const Color(0xFFB9AC97)),
        );
        continue;
      }
      blade.color = tone.on(d.chance(.5) ? const Color(0xFF3F8A52) : const Color(0xFF2C6B43));
      for (final (dx, tall) in const [(-5.0, 8.0), (0.0, 12.0), (5.0, 9.0)]) {
        canvas.drawLine(Offset(x + dx * .5, y), Offset(x + dx - long * .5, y - tall), blade);
      }
      if (d.chance(.3)) {
        canvas.drawCircle(
          Offset(x - long * .5, y - 13),
          2.6,
          Paint()..color = tone.on(const Color(0xFFFFD23F)),
        );
      }
    }
  }
}
