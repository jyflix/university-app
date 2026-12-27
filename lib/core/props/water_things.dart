import 'dart:math' as math;

import '../core.dart';
import 'thing_brush.dart';

const _cream = Color(0xFFFFF4E2);
const _steel = Color(0xFFC3CCD8);
const _steelLight = Color(0xFFE2E8EE);
const _steelDark = Color(0xFF7F8CA0);
const _iron = Color(0xFF3B3350);
const _water = Color(0xFF7CC4EA);

/// Draws the water cooler and the geyser, in the same box as the tap and basin.
class WaterBrush extends ThingBrush {
  WaterBrush(super.c, super.light, super.t, super.fault, super.run);

  /// The steel cooler in the corridor: two taps over a tray, and a lamp that
  /// says whether it is cold.
  void cooler() {
    final warm = fault == Fault.chill;
    // Feet, body and the lid.
    box(11, 94, 17, 100, 1, _iron);
    box(45, 94, 51, 100, 1, _iron);
    box(7, 14, 55, 96, 4, _steel);
    box(43, 14, 55, 96, 4, const Color(0xFFA6B1C1));
    box(11, 18, 15, 92, 2, _steelLight);
    box(4, 8, 58, 18, 3.5, _steelDark);
    box(4, 8, 58, 12, 2.5, _steelLight);
    // The plate with the lamp and a snowflake, which is dim when the water is
    // warm.
    box(17, 23, 45, 37, 3, const Color(0xFF2B4C77));
    c.drawCircle(
      const Offset(23.5, 30),
      3.1,
      fill(warm ? const Color(0xFFE2503A) : const Color(0xFF59D3A2)),
    );
    final flake = line(warm ? const Color(0xFF5E7BA3) : _cream, 1.5);
    for (var i = 0; i < 3; i++) {
      final a = i * math.pi / 3 + math.pi / 2, arm = Offset(math.cos(a), math.sin(a)) * 5;
      c.drawLine(const Offset(36, 30) - arm, const Offset(36, 30) + arm, flake);
    }
    // Niche, tray and taps.
    box(14, 42, 48, 76, 2.5, const Color(0xFF8D99AB));
    box(14, 42, 48, 47, 2.5, const Color(0xFF6E7B90));
    box(12, 74, 50, 79, 1.6, _steelLight);
    for (final x in [23.0, 39.0]) {
      box(x - 2, 45, x + 2, 53, 1, _steelDark);
      c.drawPath(
        Path()
          ..moveTo(x, 51)
          ..lineTo(x, 54)
          ..quadraticBezierTo(x, 57, x + 3, 57)
          ..lineTo(x + 3, 59),
        line(_steelDark, 3),
      );
      c.drawLine(
        Offset(x - 4, 47.5),
        Offset(x + 4, 47.5),
        line(x < 30 ? const Color(0xFF3F8FD2) : const Color(0xFF3F8FD2), 2.6),
      );
    }
    // A glass under the left tap. It fills when somebody tries it.
    final full = warm ? .55 : .15 + .7 * run;
    c.drawPath(
      Path()
        ..moveTo(21, 63)
        ..lineTo(31.5, 63)
        ..lineTo(30.5, 74.4)
        ..lineTo(22, 74.4)
        ..close(),
      fill(const Color(0xFFDDEFF6)),
    );
    c.drawPath(
      Path()
        ..moveTo(22 - full, 74.4 - 11 * full)
        ..lineTo(30.5 + full, 74.4 - 11 * full)
        ..lineTo(30.4, 74.2)
        ..lineTo(22.1, 74.2)
        ..close(),
      fill(_water),
    );
    if (run > 0 && !warm) {
      c.drawLine(const Offset(26, 59), Offset(26, 74 - 9 * full), line(_water, 1.8 * run));
    }
    if (warm) {
      // Warm air over the glass.
      for (final (i, x) in [23.5, 29.5].indexed) {
        final up = beat(2.4, i * 1.1);
        final wave = Path()..moveTo(x, 61 - up * 7);
        for (var k = 1; k <= 6; k++) {
          wave.lineTo(x + math.sin(k * 1.1 + t * 3 + i) * 1.3, 61 - up * 7 - k * 1.3);
        }
        c.drawPath(
          wave,
          line(const Color(0xFFFFB38A), 1.3)
            ..color = light.on(const Color(0xFFFFB38A)).withValues(alpha: math.sin(up * math.pi)),
        );
      }
    } else {
      for (var i = 0; i < 3; i++) {
        final fall = beat(3, i.toDouble());
        c.drawCircle(
          Offset(18 + i * 13 + math.sin(t + i) * 2, 45 + fall * 27),
          1.1,
          fill(_cream)..color = light.on(_cream).withValues(alpha: .8 * math.sin(fall * math.pi)),
        );
      }
    }
  }

  /// The geyser, a white water heater on the bathroom wall, over a bucket.
  void geyser() {
    final cold = fault == Fault.heat;
    // Pipes behind it: cold water in, hot water out.
    c
      ..drawPath(
        Path()
          ..moveTo(20, 46)
          ..lineTo(20, 60)
          ..lineTo(28, 60),
        line(const Color(0xFF4F93D6), 3),
      )
      ..drawPath(
        Path()
          ..moveTo(42, 46)
          ..lineTo(42, 60)
          ..lineTo(34, 60),
        line(cold ? const Color(0xFF9AA3B8) : const Color(0xFFE2603F), 3),
      );
    box(11, 1, 51, 50, 15, const Color(0xFFF7F1EA));
    c
      ..save()
      ..clipRRect(RRect.fromLTRBR(11, 1, 51, 50, const Radius.circular(15)));
    box(38, 0, 52, 51, 0, const Color(0xFFDDD3CE));
    box(16, 6, 19, 44, 1.5, const Color(0xFFFFFFFF));
    box(11, 38, 51, 41, 0, const Color(0xFFD9482B));
    c.restore();
    // Its dial: from blue to red, and a lamp.
    c
      ..drawCircle(const Offset(30, 23), 8, fill(_cream))
      ..drawArc(
        Rect.fromCircle(center: const Offset(30, 23), radius: 6.6),
        math.pi * .85,
        math.pi * .6,
        false,
        line(const Color(0xFF4F93D6), 1.8),
      )
      ..drawArc(
        Rect.fromCircle(center: const Offset(30, 23), radius: 6.6),
        math.pi * 1.55,
        math.pi * .6,
        false,
        line(const Color(0xFFE2603F), 1.8),
      );
    final heat = cold ? .06 + .02 * math.sin(t * 5) : .62 + .3 * run;
    final a = math.pi * (.85 + 1.3 * heat);
    c
      ..drawLine(
        const Offset(30, 23),
        Offset(30 + 5.4 * math.cos(a), 23 + 5.4 * math.sin(a)),
        line(_iron, 1.6),
      )
      ..drawCircle(const Offset(30, 23), 1.5, fill(_iron))
      ..drawCircle(
        const Offset(43.5, 33),
        1.9,
        fill(cold ? const Color(0xFF8D8798) : const Color(0xFFFF6B4A)),
      );
    // The mixer, its spout, and the water.
    box(25, 57, 37, 63, 2, _steelDark);
    c.drawPath(
      Path()
        ..moveTo(31, 62)
        ..lineTo(31, 67),
      line(_steelDark, 4),
    );
    final flow = cold ? 1.0 : run;
    if (flow > 0) {
      c.drawLine(
        const Offset(31, 69),
        const Offset(31, 86),
        line(cold ? const Color(0xFF9AD2EE) : _water, 2.8 * flow + math.sin(t * 20) * .2),
      );
    }
    // Bucket.
    c
      ..drawOval(const Rect.fromLTRB(14.5, 77.5, 47.5, 84.5), fill(const Color(0xFF1F7A5F)))
      ..drawOval(
        const Rect.fromLTRB(16.5, 79, 45.5, 84),
        fill(cold ? const Color(0xFF9AD2EE) : _water),
      )
      ..drawPath(
        Path()
          ..moveTo(14.5, 81)
          ..quadraticBezierTo(31, 88.5, 47.5, 81)
          ..lineTo(43.5, 98)
          ..quadraticBezierTo(31, 101.5, 18.5, 98)
          ..close(),
        fill(const Color(0xFF2B9A78)),
      )
      ..drawPath(
        Path()
          ..moveTo(38, 84.5)
          ..quadraticBezierTo(43, 83.4, 47.5, 81)
          ..lineTo(43.5, 98)
          ..quadraticBezierTo(39, 99.6, 35.5, 99.8)
          ..close(),
        fill(const Color(0xFF1F7A5F)),
      )
      ..drawPath(
        Path()
          ..moveTo(15.6, 86)
          ..quadraticBezierTo(31, 93, 46.4, 86),
        line(const Color(0xFF6FC9AB), 1.4),
      );
    if (cold) {
      // Ice blue, and a shiver.
      final shake = math.sin(t * 16) * (math.sin(t * 1.2) > .2 ? .7 : 0);
      for (final (i, x) in [7.0, 55.0].indexed) {
        final p = Offset(x + shake, 78 + i * 6.0), flake = line(const Color(0xFF6FB7DE), 1.4);
        for (var k = 0; k < 3; k++) {
          final b = k * math.pi / 3 + .3, arm = Offset(math.cos(b), math.sin(b)) * 3.8;
          c.drawLine(p - arm, p + arm, flake);
        }
      }
    } else if (run > 0) {
      for (var i = 0; i < 3; i++) {
        final up = beat(2, i * .66);
        final steam = Path()..moveTo(22.0 + i * 9, 77 - up * 13);
        for (var k = 1; k <= 7; k++) {
          steam.lineTo(22.0 + i * 9 + math.sin(k * .9 + t * 2 + i) * 1.8, 77 - up * 13 - k * 1.6);
        }
        c.drawPath(
          steam,
          line(_cream, 1.8)
            ..color = light.on(_cream).withValues(alpha: .85 * run * math.sin(up * math.pi)),
        );
      }
    }
  }
}
