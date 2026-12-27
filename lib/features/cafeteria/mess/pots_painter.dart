import 'dart:math' as math;

import '../../../core/core.dart';
import '../kitchen/kitchen_light.dart';
import '../kitchen/stove_art.dart';
import 'needs.dart';

/// Where the pots stand in a scene of one size.
class PotsLayout {
  PotsLayout(this.size, this.clear, this.n);
  final Size size;

  /// Where the headline ends, in pixels from the top.
  final double clear;

  /// How many pots there are.
  final int n;

  double get range => size.height - 62;
  double get pitch => (size.width - 16) / n;
  double get wide => math.min(pitch - 15, 118);
  double get tall => math.min(range - clear - 74, wide * 1.18).clamp(56, 140);
  Rect pot(int i) => Rect.fromLTWH(8 + pitch * (i + .5) - wide / 2, range - 10 - tall, wide, tall);
}

/// The big pots of the hostel mess on one long fire. A strip of glass in every
/// pot shows how far it has to be filled.
class PotsPainter extends CustomPainter {
  PotsPainter({
    required this.layout,
    required this.light,
    required this.food,
    required this.plates,
    required this.fill,
    required this.slosh,
    required this.time,
    required Listenable moved,
  }) : super(repaint: Listenable.merge([time, moved]));
  final PotsLayout layout;
  final KitchenLight light;
  final List<String> food;

  /// How many plates to cook for. It has a fraction while it glides to a new
  /// number.
  final double plates;

  /// How far the pots have filled: 0 is empty, 1 as much as is needed.
  final Animation<double> fill;

  /// The height of the waves in the pots after a finger shook them, in pixels.
  final ValueNotifier<double> slosh;
  final ValueNotifier<double> time;

  Color _wall(Color c) => light.dark ? Color.lerp(c, const Color(0xFF10142B), .72)! : light.on(c);

  @override
  void paint(Canvas canvas, Size size) {
    final l = layout, t = time.value;
    canvas.drawRect(Offset.zero & size, Paint()..color = _wall(const Color(0xFFBFE5DA)));
    final line = Paint()
      ..strokeWidth = 1.3
      ..color = _wall(const Color(0xFFAAD8CB));
    for (var y = l.range % 30; y < l.range; y += 30) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), line);
    }
    for (var (y, odd) = (l.range % 30 - 30, false); y < l.range; y += 30, odd = !odd) {
      for (var x = odd ? 0.0 : 28.0; x < size.width; x += 56) {
        canvas.drawLine(Offset(x, y), Offset(x, y + 30), line);
      }
    }
    // Warm light from the fire on the wall behind the pots.
    canvas.drawRect(
      Rect.fromLTRB(0, l.range - 190, size.width, l.range),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [
            const Color(0xFFFFB04A).withValues(alpha: light.dark ? .34 : .4),
            const Color(0x00FFB04A),
          ],
        ).createShader(Rect.fromLTRB(0, l.range - 190, size.width, l.range)),
    );
    for (final (i, name) in food.indexed) {
      final r = l.pot(i);
      paintFlames(canvas, Offset(r.center.dx, l.range + 2), r.width * 1.15, 24, 1, t + i * 1.7);
      _pot(canvas, r, needOf(name), t + i * .8);
      paintCurls(
        canvas,
        Offset(r.center.dx, r.top - 6),
        t + i * 2.2,
        40,
        fill.value,
        alpha: light.dark ? .4 : .75,
      );
      _sign(
        canvas,
        name,
        Offset(r.center.dx, math.max(l.clear + 26, r.top - 38)),
        math.min(24, l.pitch * .27),
      );
    }
    _range(canvas, size, t);
  }

  void _pot(Canvas canvas, Rect r, Need need, double t) {
    final brass = Paint()..color = light.on(KitchenLight.brass),
        deep = Paint()..color = light.on(KitchenLight.brassDeep);
    final ear = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..color = deep.color;
    canvas
      ..drawArc(
        Rect.fromCircle(center: Offset(r.left + 4, r.top + r.height * .27), radius: 6.5),
        1.4,
        3.5,
        false,
        ear,
      )
      ..drawArc(
        Rect.fromCircle(center: Offset(r.right - 4, r.top + r.height * .27), radius: 6.5),
        -1.75,
        3.5,
        false,
        ear,
      );
    final body = Path()
      ..moveTo(r.left + r.width * .08, r.top + 6)
      ..cubicTo(
        r.left + r.width * .08,
        r.top + r.height * .2,
        r.left,
        r.top + r.height * .22,
        r.left,
        r.top + r.height * .5,
      )
      ..cubicTo(
        r.left,
        r.bottom - r.height * .06,
        r.left + r.width * .12,
        r.bottom,
        r.left + r.width * .3,
        r.bottom,
      )
      ..lineTo(r.right - r.width * .3, r.bottom)
      ..cubicTo(
        r.right - r.width * .12,
        r.bottom,
        r.right,
        r.bottom - r.height * .06,
        r.right,
        r.top + r.height * .5,
      )
      ..cubicTo(
        r.right,
        r.top + r.height * .22,
        r.right - r.width * .08,
        r.top + r.height * .2,
        r.right - r.width * .08,
        r.top + 6,
      )
      ..close();
    canvas
      ..drawPath(body, brass)
      ..save()
      ..clipPath(body)
      ..drawRect(
        Rect.fromLTRB(r.right - r.width * .2, r.top, r.right, r.bottom),
        deep..color = deep.color.withValues(alpha: .55),
      )
      ..drawRect(
        Rect.fromLTRB(r.left, r.bottom - 7, r.right, r.bottom),
        Paint()..color = const Color(0xFF4A2A22).withValues(alpha: .45),
      )
      ..restore();

    final glass = Rect.fromLTRB(
      r.left + r.width * .2,
      r.top + r.height * .2,
      r.right - r.width * .2,
      r.bottom - r.height * .1,
    );
    final pane = RRect.fromRectAndRadius(glass, Radius.circular(r.width * .12));
    canvas
      ..drawRRect(pane.inflate(3), Paint()..color = light.on(KitchenLight.brassDeep))
      ..drawRRect(pane, Paint()..color = light.on(const Color(0xFF3A2C3E)))
      ..save()
      ..clipRRect(pane);
    final level = (need.total(plates.round()) / need.pot).clamp(0.0, 1.0) * fill.value;
    final top = glass.bottom - glass.height * level;
    final ink = Paint()..color = light.on(need.color),
        shade = Paint()..color = light.on(Color.lerp(need.color, const Color(0xFF5B2A14), .22)!);
    switch (need.fills) {
      case Fills.liquid:
        Path wave(double lift, double phase) {
          final high = 1.6 + slosh.value.abs();
          final p = Path()..moveTo(glass.left, glass.bottom + 2);
          for (var x = 0.0; x <= glass.width; x += 5) {
            p.lineTo(
              glass.left + x,
              top -
                  lift +
                  math.sin(x / glass.width * 5 + t * 2.6 + phase) * high +
                  (x / glass.width - .5) * slosh.value,
            );
          }
          return p
            ..lineTo(glass.right + 1, glass.bottom + 2)
            ..close();
        }
        canvas
          ..drawPath(wave(3, 2), shade)
          ..drawPath(wave(0, 0), ink);
        for (var i = 0; i < 5; i++) {
          final life = (t * .5 + i * .23) % 1;
          canvas.drawCircle(
            Offset(
              glass.left + glass.width * (.15 + i * .18),
              glass.bottom - life * glass.height * level,
            ),
            1.8,
            shade,
          );
        }
      case Fills.grain:
        canvas.drawPath(
          Path()
            ..moveTo(glass.left, glass.bottom + 2)
            ..lineTo(glass.left, top + 4 + slosh.value * .5)
            ..quadraticBezierTo(glass.center.dx, top - 6, glass.right, top + 4 - slosh.value * .5)
            ..lineTo(glass.right, glass.bottom + 2)
            ..close(),
          ink,
        );
        final d = Dice(need.pot.round());
        for (var i = 0; i < 46; i++) {
          final o = Offset(
            glass.left + d.unit() * glass.width,
            glass.top + d.unit() * glass.height,
          );
          if (o.dy < top + 7) continue;
          canvas
            ..save()
            ..translate(o.dx, o.dy)
            ..rotate(d.unit() * 3)
            ..drawOval(const Rect.fromLTRB(-3, -1.1, 3, 1.1), shade)
            ..restore();
        }
      case Fills.pieces:
        const thick = 7.0;
        for (var y = glass.bottom - thick, i = 0; y > top - thick; y -= thick, i++) {
          final tilt = (i * 5 % 3 - 1) * .02 + slosh.value * .006;
          canvas
            ..save()
            ..translate(glass.center.dx + (i * 7 % 5 - 2) * 1.2, y + thick / 2)
            ..rotate(tilt)
            ..drawRRect(
              RRect.fromRectAndRadius(
                Rect.fromCenter(center: Offset.zero, width: glass.width * .86, height: thick - .8),
                const Radius.circular(3),
              ),
              i.isEven ? ink : shade,
            )
            ..restore();
        }
    }
    canvas
      ..drawPath(
        Path()
          ..moveTo(glass.left + glass.width * .12, glass.top)
          ..lineTo(glass.left + glass.width * .3, glass.top)
          ..lineTo(glass.left + glass.width * .14, glass.bottom)
          ..lineTo(glass.left - 2, glass.bottom)
          ..close(),
        Paint()..color = Colors.white.withValues(alpha: .16),
      )
      ..restore()
      ..drawRRect(
        RRect.fromLTRBR(
          r.left + r.width * .04,
          r.top,
          r.right - r.width * .04,
          r.top + 9,
          const Radius.circular(4),
        ),
        Paint()..color = light.on(const Color(0xFFFFD877)),
      )
      ..drawRRect(
        RRect.fromLTRBR(
          r.left + r.width * .04,
          r.top + 6,
          r.right - r.width * .04,
          r.top + 9,
          const Radius.circular(3),
        ),
        Paint()..color = light.on(KitchenLight.brassDeep),
      );
  }

  /// A round enamel sign above the pot, with a picture of what is in it.
  void _sign(Canvas canvas, String name, Offset c, double r) {
    canvas
      ..drawCircle(c + const Offset(1.5, 3), r + 5, Paint()..color = const Color(0x2E120D24))
      ..drawCircle(c, r + 5, Paint()..color = light.on(KitchenLight.cream))
      ..drawCircle(
        c,
        r + 2.6,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..color = light.on(const Color(0xFFE07A2A)),
      );
    paintMessFood(canvas, name, c, r * .88);
  }

  /// The brick range the fire burns in.
  void _range(Canvas canvas, Size s, double t) {
    final y = layout.range;
    canvas
      ..drawRect(
        Rect.fromLTRB(0, y, s.width, s.height),
        Paint()..color = light.on(const Color(0xFF9A4B32)),
      )
      ..drawRect(
        Rect.fromLTRB(0, y - 3, s.width, y + 5),
        Paint()..color = light.on(KitchenLight.iron),
      );
    final joint = Paint()
      ..strokeWidth = 1.6
      ..color = light.on(const Color(0xFF7E3A27));
    for (var (row, k) = (y + 5, 0); row < s.height; row += 14, k++) {
      canvas.drawLine(Offset(0, row + 14), Offset(s.width, row + 14), joint);
      for (var x = k.isEven ? 18.0 : 0.0; x < s.width; x += 36) {
        canvas.drawLine(Offset(x, row), Offset(x, row + 14), joint);
      }
    }
    for (var i = 0; i < food.length; i++) {
      final c = Offset(layout.pot(i).center.dx, y + 34);
      final glow = .8 + .2 * math.sin(t * 5 + i * 2);
      final mouth = RRect.fromRectAndCorners(
        Rect.fromCenter(center: c, width: layout.wide * .56, height: 26),
        topLeft: const Radius.circular(16),
        topRight: const Radius.circular(16),
      );
      canvas
        ..drawRRect(mouth, Paint()..color = const Color(0xFF2A1420))
        ..save()
        ..clipRRect(mouth)
        ..drawOval(
          Rect.fromCenter(
            center: c + const Offset(0, 14),
            width: layout.wide * .5,
            height: 24 * glow,
          ),
          Paint()..color = const Color(0xFFF27A1E),
        )
        ..drawOval(
          Rect.fromCenter(
            center: c + const Offset(0, 15),
            width: layout.wide * .32,
            height: 14 * glow,
          ),
          Paint()..color = const Color(0xFFFFD65C),
        )
        ..restore();
    }
  }

  @override
  bool shouldRepaint(PotsPainter old) =>
      old.plates != plates ||
      old.food != food ||
      old.light != light ||
      old.layout.size != layout.size ||
      old.layout.clear != layout.clear;
}
