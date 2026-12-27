import 'dart:math' as math;

import '../../../core/core.dart';
import 'kitchen_layout.dart';
import 'kitchen_light.dart';

/// The parts of the kitchen that stand still: the enamel hood with the rail
/// under it, tiles, a window, the stove and the steel counter in front.
class KitchenRoomPainter extends CustomPainter {
  KitchenRoomPainter(this.layout, this.light);
  final KitchenLayout layout;
  final KitchenLight light;

  @override
  void paint(Canvas canvas, Size size) {
    _wall(canvas, size);
    _window(canvas, size);
    _shelf(canvas, size);
    _lampLight(canvas, size);
    _hood(canvas, size);
    _stove(canvas, size);
    _counter(canvas, size);
  }

  void _wall(Canvas canvas, Size s) {
    final l = layout;
    final top = l.hood, foot = l.stove + 4;
    canvas.drawRect(
      Rect.fromLTRB(0, top, s.width, foot),
      Paint()..color = light.wall(KitchenLight.tile),
    );
    const t = 23.0;
    final across = s.width % t / 2;
    final line = Paint()
      ..strokeWidth = 1.4
      ..color = light.wall(KitchenLight.tileLine);
    // One row is painted, as in every canteen that is proud of its kitchen.
    final band = l.stove - l.panHeight - t * 1.55;
    canvas.drawRect(
      Rect.fromLTRB(0, band, s.width, band + t),
      Paint()..color = light.wall(const Color(0xFFF3E3C3)),
    );
    for (var x = across - t, i = 0; x < s.width; x += t, i++) {
      final c = Offset(x + t / 2, band + t / 2);
      if (i.isEven) {
        for (var k = 0; k < 4; k++) {
          final a = k * math.pi / 2;
          canvas.drawCircle(
            c + Offset(math.cos(a), math.sin(a)) * t * .2,
            t * .17,
            Paint()..color = light.wall(const Color(0xFFE07A2A)),
          );
        }
        canvas.drawCircle(c, t * .11, Paint()..color = light.wall(const Color(0xFF9E2F2A)));
      } else {
        canvas.drawPath(
          Path()
            ..moveTo(c.dx, c.dy - t * .3)
            ..lineTo(c.dx + t * .3, c.dy)
            ..lineTo(c.dx, c.dy + t * .3)
            ..lineTo(c.dx - t * .3, c.dy)
            ..close(),
          Paint()..color = light.wall(const Color(0xFF3B8F86)),
        );
      }
    }
    for (var y = band; y > top; y -= t) {
      canvas.drawLine(Offset(0, y), Offset(s.width, y), line);
    }
    for (var y = band + t; y < foot; y += t) {
      canvas.drawLine(Offset(0, y), Offset(s.width, y), line);
    }
    for (var x = across; x < s.width; x += t) {
      canvas.drawLine(Offset(x, top), Offset(x, foot), line);
    }
  }

  /// Cut off by the left edge of the screen, with the sky of the hour in it.
  void _window(Canvas canvas, Size s) {
    final l = layout, tone = light.sky;
    final pane = Rect.fromLTRB(-10, l.rail + 16, s.width * .235, l.stove - l.panHeight * .75);
    canvas.drawRect(pane.inflate(7), Paint()..color = light.on(const Color(0xFFB5683C)));
    canvas
      ..save()
      ..clipRect(pane)
      ..drawRect(
        pane,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [tone.top, tone.middle, tone.low],
          ).createShader(pane),
      );
    if (tone.night > .5) {
      final star = Paint()..color = KitchenLight.cream.withValues(alpha: .85);
      final d = Dice(5);
      for (var i = 0; i < 9; i++) {
        canvas.drawCircle(
          Offset(pane.left + d.unit() * pane.width, pane.top + d.unit() * pane.height * .6),
          .8 + d.unit() * .7,
          star,
        );
      }
    } else {
      paintCloud(
        canvas,
        Offset(pane.left + pane.width * .55, pane.top + pane.height * .36),
        34,
        Colors.white.withValues(alpha: .85),
      );
    }
    canvas.drawPath(
      hillPath(
        Size(pane.width, 400),
        0,
        rise: 10,
        seed: 3,
      ).shift(Offset(pane.left, pane.bottom - 16)),
      Paint()..color = tone.on(const Color(0xFF5E9C57)),
    );
    paintGulmohar(
      canvas,
      Offset(pane.left + pane.width * .44, pane.bottom + 6),
      pane.height * .72,
      tone,
      seed: 4,
    );
    canvas.restore();
    final bar = Paint()
      ..strokeWidth = 4
      ..color = light.on(const Color(0xFFB5683C));
    canvas
      ..drawLine(Offset(pane.right * .5, pane.top), Offset(pane.right * .5, pane.bottom), bar)
      ..drawRect(
        Rect.fromLTRB(-10, pane.bottom + 5, pane.right + 13, pane.bottom + 11),
        Paint()..color = light.on(const Color(0xFFD08853)),
      );
  }

  /// Ladles on hooks and a board of spices, on the right.
  void _shelf(Canvas canvas, Size s) {
    final l = layout;
    final y = l.stove - l.panHeight - 14, left = s.width * .775;
    final top = l.rail + 16;
    final rod = Paint()
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..color = light.on(KitchenLight.steelMid);
    canvas.drawLine(Offset(left + 4, top), Offset(s.width, top), rod);
    final room = y - 26 - top;
    if (room > 34) {
      final handle = Paint()
        ..strokeWidth = 3.2
        ..strokeCap = StrokeCap.round
        ..color = light.on(KitchenLight.steel);
      final long = math.min(54.0, room - 14);
      final metal = Paint()..color = light.on(KitchenLight.steel),
          deep = Paint()..color = light.on(KitchenLight.steelMid);
      for (final (i, x) in [left + 18, left + 42, left + 66].indexed) {
        final foot = top + long - (i == 1 ? 8 : 0);
        canvas.drawLine(Offset(x, top + 3), Offset(x, foot), handle);
        switch (i) {
          case 0:
            canvas
              ..drawArc(
                Rect.fromCircle(center: Offset(x, foot), radius: 9.5),
                0,
                math.pi,
                true,
                metal,
              )
              ..drawOval(Rect.fromCenter(center: Offset(x, foot), width: 19, height: 5), deep);
          case 1:
            canvas.drawRRect(
              RRect.fromRectAndRadius(
                Rect.fromCenter(center: Offset(x, foot + 7), width: 14, height: 18),
                const Radius.circular(3),
              ),
              metal,
            );
            for (final dx in const [-3.4, 0.0, 3.4]) {
              canvas.drawLine(
                Offset(x + dx, foot + 2),
                Offset(x + dx, foot + 11),
                Paint()
                  ..strokeWidth = 1.5
                  ..strokeCap = StrokeCap.round
                  ..color = light.wall(KitchenLight.tileDeep),
              );
            }
          default:
            canvas
              ..drawCircle(Offset(x, foot + 4), 9.5, metal)
              ..drawCircle(Offset(x, foot + 4), 6.8, deep);
        }
      }
    }
    if (y - 24 < top + 4) return;
    canvas.drawRRect(
      RRect.fromLTRBR(left, y, s.width + 4, y + 5, const Radius.circular(2)),
      Paint()..color = light.on(const Color(0xFFBE7A4B)),
    );
    const fills = [Color(0xFFE8A51E), Color(0xFFD8301F), Color(0xFF8E5B2E), Color(0xFF7FA83A)];
    for (var i = 0; i < 4; i++) {
      final r = Rect.fromLTWH(left + 6 + i * 21.0, y - 21, 16, 21);
      canvas
        ..drawRRect(
          RRect.fromRectAndRadius(r, const Radius.circular(3)),
          Paint()..color = light.on(const Color(0xFFE6F1F0)),
        )
        ..drawRRect(
          RRect.fromLTRBR(
            r.left + 1.6,
            r.top + 7.0 + i % 3 * 2,
            r.right - 1.6,
            r.bottom - 1.6,
            const Radius.circular(2),
          ),
          Paint()..color = light.on(fills[i]),
        )
        ..drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(r.left - .6, r.top - 3, r.width + 1.2, 5),
            const Radius.circular(2),
          ),
          Paint()..color = light.on(const Color(0xFFE0452A)),
        );
    }
  }

  void _lampLight(Canvas canvas, Size s) {
    final r = s.width * .42;
    for (final x in [s.width * .26, s.width * .76]) {
      final c = Offset(x, layout.hood + 6);
      canvas.drawRect(
        Rect.fromLTRB(x - r, layout.hood, x + r, layout.counter),
        Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(0xFFFFD98A).withValues(alpha: .22 + .36 * light.lamps),
              const Color(0x00FFD98A),
            ],
          ).createShader(Rect.fromCircle(center: c, radius: r)),
      );
    }
  }

  void _hood(Canvas canvas, Size s) {
    final l = layout, w = s.width;
    final lip = l.hood - 13;
    canvas.drawRect(
      Rect.fromLTRB(0, l.hood, w, l.hood + 9),
      Paint()..color = const Color(0x33101028),
    );
    paintEnamel(canvas, w, lip, light);
    canvas
      ..drawRect(Rect.fromLTRB(0, lip, w, l.hood), Paint()..color = light.hoodDeep)
      ..drawRect(Rect.fromLTRB(0, lip, w, lip + 2.4), Paint()..color = light.hoodShine);
    final rivet = Paint()..color = light.hoodShine,
        hole = Paint()..color = light.hoodDeep.withValues(alpha: .8);
    for (var x = 16.0; x < w; x += (w - 32) / 8) {
      canvas
        ..drawCircle(Offset(x + .6, lip + 8), 2.4, hole)
        ..drawCircle(Offset(x, lip + 7.4), 2, rivet);
    }
    for (final x in [w * .26, w * .76]) {
      canvas
        ..drawRRect(
          RRect.fromRectAndCorners(
            Rect.fromCenter(center: Offset(x, l.hood + 3), width: 46, height: 7),
            bottomLeft: const Radius.circular(7),
            bottomRight: const Radius.circular(7),
          ),
          Paint()..color = light.on(KitchenLight.iron),
        )
        ..drawRRect(
          RRect.fromRectAndCorners(
            Rect.fromCenter(center: Offset(x, l.hood + 6.5), width: 36, height: 4),
            bottomLeft: const Radius.circular(4),
            bottomRight: const Radius.circular(4),
          ),
          Paint()..color = const Color(0xFFFFE9A8),
        );
    }
    // The rail and what it hangs from.
    for (final x in [10.0, w / 2, w - 10]) {
      canvas.drawRect(
        Rect.fromLTRB(x - 3, l.hood, x + 3, l.rail),
        Paint()..color = light.on(KitchenLight.steelDeep),
      );
    }
    canvas
      ..drawRect(
        Rect.fromLTRB(0, l.rail - 5, w, l.rail + 3.5),
        Paint()..color = light.on(KitchenLight.steelMid),
      )
      ..drawRect(
        Rect.fromLTRB(0, l.rail - 5, w, l.rail - 2),
        Paint()..color = light.on(KitchenLight.steelShine),
      )
      ..drawRect(
        Rect.fromLTRB(0, l.rail + 1.5, w, l.rail + 3.5),
        Paint()..color = light.on(KitchenLight.steelDeep),
      );
  }

  void _stove(Canvas canvas, Size s) {
    final l = layout;
    canvas
      ..drawRect(
        Rect.fromLTRB(0, l.stove, s.width, l.counter + 4),
        Paint()..color = light.on(KitchenLight.iron),
      )
      ..drawRect(
        Rect.fromLTRB(0, l.stove - 5, s.width, l.stove),
        Paint()..color = light.on(KitchenLight.steelMid),
      )
      ..drawRect(
        Rect.fromLTRB(0, l.stove - 5, s.width, l.stove - 3.4),
        Paint()..color = light.on(KitchenLight.steelShine),
      );
  }

  /// The steel counter the plates are put on, seen a little from above.
  void _counter(Canvas canvas, Size s) {
    final y = layout.counter;
    final front = s.height - math.min(13, (s.height - y) * .24);
    canvas
      ..drawRect(Rect.fromLTRB(0, y - 4, s.width, y), Paint()..color = const Color(0x3D0D0A1C))
      ..drawRect(Rect.fromLTRB(0, y, s.width, front), Paint()..color = light.on(KitchenLight.steel))
      ..drawRect(
        Rect.fromLTRB(0, y, s.width, y + 2.5),
        Paint()..color = light.on(KitchenLight.steelShine),
      );
    final sheen = Paint()..color = light.on(KitchenLight.steelShine).withValues(alpha: .6);
    for (final (x, w) in [(.05, .09), (.17, .03), (.52, .12), (.68, .025)]) {
      canvas.drawPath(
        Path()
          ..moveTo(s.width * x + 14, y + 2.5)
          ..lineTo(s.width * (x + w) + 14, y + 2.5)
          ..lineTo(s.width * (x + w) - 6, front)
          ..lineTo(s.width * x - 6, front)
          ..close(),
        sheen,
      );
    }
    canvas
      ..drawRect(
        Rect.fromLTRB(0, front, s.width, s.height),
        Paint()..color = light.on(KitchenLight.steelDeep),
      )
      ..drawRect(
        Rect.fromLTRB(0, front, s.width, front + 2.4),
        Paint()..color = light.on(KitchenLight.steelMid),
      );
  }

  @override
  bool shouldRepaint(KitchenRoomPainter old) => old.layout != layout || old.light != light;
}

/// Marigold enamel from the top of the screen down to [foot]. The headline is
/// written on it, so it stays plain.
void paintEnamel(Canvas canvas, double w, double foot, KitchenLight light) {
  canvas
    ..drawRect(Rect.fromLTRB(0, 0, w, foot), Paint()..color = light.hood)
    // Two folds in the sheet metal and the light that lies along them.
    ..drawPath(
      Path()
        ..moveTo(w * .8, 0)
        ..lineTo(w * .93, foot)
        ..lineTo(w, foot)
        ..lineTo(w, 0)
        ..close(),
      Paint()..color = light.hoodDeep.withValues(alpha: .42),
    )
    ..drawPath(
      Path()
        ..moveTo(w * .1, 0)
        ..lineTo(w * .3, 0)
        ..lineTo(w * .06, foot)
        ..lineTo(-w * .14, foot)
        ..close(),
      Paint()..color = light.hoodShine.withValues(alpha: .55),
    )
    // A marigold painted on it, tone on tone.
    ..save()
    ..clipRect(Rect.fromLTRB(0, 0, w, foot))
    ..translate(w * .97, foot - 34);
  final petal = Paint()..color = light.hoodShine.withValues(alpha: light.dark ? .6 : .7),
      heart = Paint()..color = light.hoodDeep.withValues(alpha: .5);
  final flower = RoleLook.of(Role.cafeteria).flower;
  canvas
    ..drawPath(blossomOutline(flower, 74), petal)
    ..drawPath(blossomOutline(flower, 46, spin: .03), heart)
    ..drawPath(blossomOutline(flower, 24), petal)
    ..restore();
}
