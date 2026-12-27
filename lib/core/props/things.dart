import 'dart:math' as math;

import '../core.dart';
import 'outdoor_things.dart';
import 'thing_brush.dart';
import 'water_things.dart';

const _cream = Color(0xFFFFF4E2);
const _steel = Color(0xFFB9C3D0);
const _steelDark = Color(0xFF7F8CA0);
const _wood = Color(0xFFC07F4C);
const _woodDark = Color(0xFF8F5833);
const _iron = Color(0xFF3B3350);

/// Paints the thing that a repair job of this [kind] is about. It stands on the
/// bottom edge of a box 100 units tall and [JobKindThing.wide] units wide.
///
/// [fault] is the part that is broken, null once it is mended. [was] is the fault
/// it had: it still tells a water cooler from a tap when nothing is broken. [run]
/// goes from 0 to 1 while somebody tries the thing out: the water runs, the fan
/// speeds up, the door swings.
void paintThing(
  Canvas canvas,
  JobKind kind,
  IndoorLight light,
  double time, {
  Fault? fault,
  Fault? was,
  double run = 0,
}) {
  final brush = _Brush(canvas, light, time, fault, run);
  switch (kind) {
    case JobKind.water when (fault ?? was) == Fault.chill:
      WaterBrush(canvas, light, time, fault, run).cooler();
    case JobKind.water when (fault ?? was) == Fault.heat:
      WaterBrush(canvas, light, time, fault, run).geyser();
    case JobKind.water:
      brush.basin();
    case JobKind.power:
      brush.desk();
    case JobKind.furniture:
      brush.chair();
    case JobKind.network:
      brush.router();
    case JobKind.cleaning:
      brush.broom();
    case JobKind.other:
      brush.door();
    case JobKind.bus:
      OutdoorBrush(canvas, light, time, fault, run).bus();
    case JobKind.grounds:
      OutdoorBrush(canvas, light, time, fault, run).grounds();
  }
}

class _Brush extends ThingBrush {
  _Brush(super.c, super.light, super.t, super.fault, super.run);

  // Water ---------------------------------------------------------------

  void basin() {
    // Mirror.
    box(8, 0, 46, 34, 7, _woodDark);
    box(10.5, 2.5, 43.5, 31.5, 5, const Color(0xFFBFE3EA));
    c.drawPath(
      Path()
        ..moveTo(17, 31)
        ..lineTo(33, 3)
        ..lineTo(38, 3)
        ..lineTo(22, 31)
        ..close(),
      fill(const Color(0xFFDFF3F5)),
    );
    // Pedestal and bowl.
    c
      ..drawPath(
        Path()
          ..moveTo(20, 76)
          ..lineTo(36, 76)
          ..lineTo(39, 100)
          ..lineTo(17, 100)
          ..close(),
        fill(const Color(0xFFE3DAD3)),
      )
      ..drawPath(
        Path()
          ..moveTo(29, 76)
          ..lineTo(36, 76)
          ..lineTo(39, 100)
          ..lineTo(31, 100)
          ..close(),
        fill(const Color(0xFFCFC3BE)),
      )
      ..drawPath(
        Path()
          ..moveTo(2, 64)
          ..lineTo(56, 64)
          ..quadraticBezierTo(55, 80, 38, 81)
          ..lineTo(18, 81)
          ..quadraticBezierTo(3, 80, 2, 64)
          ..close(),
        fill(const Color(0xFFF7F0EA)),
      )
      ..drawPath(
        Path()
          ..moveTo(43, 64)
          ..lineTo(56, 64)
          ..quadraticBezierTo(55, 80, 38, 81)
          ..lineTo(33, 81)
          ..quadraticBezierTo(44, 78, 43, 64)
          ..close(),
        fill(const Color(0xFFDDD2CC)),
      );
    box(0, 61, 58, 66, 2.5, const Color(0xFFFFFAF3));

    // The waste pipe shows through the bowl when it is blocked.
    if (fault == Fault.drain) {
      final slosh = math.sin(t * 1.7) * .7;
      c
        ..drawPath(
          Path()
            ..moveTo(5, 63.6)
            ..quadraticBezierTo(17, 58.6 + slosh, 29, 60.4)
            ..quadraticBezierTo(42, 62 - slosh, 53, 63.6)
            ..close(),
          fill(const Color(0xFF6FB7DE)),
        )
        ..drawPath(
          Path()
            ..moveTo(10, 66)
            ..quadraticBezierTo(8.4, 76, 9.4, 83 + beat(2.6) * 12),
          line(const Color(0xFF6FB7DE), 2.4),
        )
        ..drawOval(const Rect.fromLTRB(-6, 97.5, 24, 102.5), fill(const Color(0xFF8CC8E6)));
    }

    // Tap: body, neck, spout.
    final neck = Path()
      ..moveTo(27, 61)
      ..lineTo(27, 50)
      ..quadraticBezierTo(27, 40.5, 35, 40.5)
      ..quadraticBezierTo(43, 40.5, 43, 49);
    c
      ..drawPath(neck, line(_steelDark, 6.4))
      ..drawPath(neck.shift(const Offset(-.7, -.7)), line(_steel, 4.2));
    box(23, 57.5, 31, 62, 1.6, _steelDark);
    box(40, 48.5, 46, 52, 1.2, _steelDark);
    // Handle. It turns when somebody tries it. In a dry tap it turns to and
    // fro, and no water comes.
    about(const Offset(26.5, 46), fault == Fault.dry ? math.sin(t * 2.2) * .5 : run * 1.2, () {
      c.drawLine(const Offset(18.5, 43), const Offset(27, 46), line(const Color(0xFFD9482B), 4.2));
      c.drawCircle(const Offset(18.5, 43), 2.7, fill(const Color(0xFFF07A55)));
    });

    final water = fill(const Color(0xFF7CC4EA));
    if (fault == Fault.drip) {
      final b = beat(1.25);
      if (b < .42) {
        final r = b / .42;
        c.drawOval(
          Rect.fromCenter(
            center: Offset(43, 52.6 + r * 1.6),
            width: 2.2 * r + 1,
            height: 3.6 * r + 1,
          ),
          water,
        );
      } else {
        final f = (b - .42) / .4;
        if (f < 1) {
          c.drawOval(
            Rect.fromCenter(center: Offset(43, 54.5 + f * f * 8), width: 2.8, height: 4.4),
            water,
          );
        }
      }
      final ring = beat(1.25, .28);
      if (ring < .5) {
        c.drawOval(
          Rect.fromCenter(
            center: const Offset(43, 61.4),
            width: 3 + ring * 18,
            height: 1.6 + ring * 3,
          ),
          line(const Color(0xFF7CC4EA), 1.1)
            ..color = light.on(const Color(0xFF7CC4EA)).withValues(alpha: 1 - ring * 2),
        );
      }
    } else if (run > 0 && fault == null) {
      final wide = 3.4 * run + math.sin(t * 20) * .25;
      c.drawPath(
        Path()
          ..moveTo(43 - wide / 2, 51.5)
          ..lineTo(43 + wide / 2, 51.5)
          ..lineTo(43 + wide * .62, 62)
          ..lineTo(43 - wide * .62, 62)
          ..close(),
        water,
      );
      for (var i = 0; i < 4; i++) {
        final b = beat(.5, i * .13);
        c.drawCircle(Offset(43 + (i - 1.5) * 4.4 * b, 60.5 - math.sin(b * math.pi) * 5), 1, water);
      }
    }
  }

  // Power ---------------------------------------------------------------

  void desk() {
    box(4, 66, 9, 100, 1, _woodDark);
    box(74, 66, 79, 100, 1, _woodDark);
    box(48, 66, 79, 82, 1.5, _wood);
    box(60, 72.6, 67, 74.8, 1.1, _cream);
    box(0, 62, 83, 67.5, 1.6, const Color(0xFFD6965E));

    // Socket on the wall, and the cables that end in it.
    c.drawPath(
      Path()
        ..moveTo(38, 61)
        ..cubicTo(50, 56, 78, 72, 85, 50),
      line(_iron, 1.5),
    );
    box(80, 38, 97, 54, 2.6, const Color(0xFFF6EEE4));
    box(83, 45, 90, 51.5, 1.4, const Color(0xFFE2D5CB));
    for (final o in const [Offset(85, 47.2), Offset(88, 47.2), Offset(86.5, 49.6)]) {
      c.drawCircle(o, .8, fill(_iron));
    }
    final live = fault != Fault.socket;
    box(92, 41, 95, 47, 1, live ? const Color(0xFFD9482B) : const Color(0xFFBDB2B4));
    c.drawCircle(
      const Offset(86.5, 41.8),
      1.1,
      live ? glow(const Color(0xFFFFB03A)) : fill(const Color(0xFF9A8F96)),
    );
    if (!live) _sparks(const Offset(86.5, 47), beat(2.1));

    _lamp(on: live && fault != Fault.light);
    _fan();
  }

  void _sparks(Offset at, double b) {
    if (b > .34) return;
    final k = b / .34;
    final p = line(const Color(0xFFFFB72B), 1.5)
      ..color = const Color(0xFFFFB72B).withValues(alpha: 1 - k);
    for (var i = 0; i < 6; i++) {
      final a = i * math.pi / 3 + .4;
      final d = Offset(math.cos(a), math.sin(a));
      c.drawLine(at + d * (3 + k * 6), at + d * (5.5 + k * 9), p);
    }
  }

  void _lamp({required bool on}) {
    final flicker = fault == Fault.light && beat(3.7) < .05;
    if (on || flicker) {
      if (light.night) {
        c.drawCircle(
          const Offset(63, 50),
          46,
          Paint()
            ..shader = const RadialGradient(colors: [Color(0x66FFD27A), Color(0x00FFD27A)])
                .createShader(Rect.fromCircle(center: const Offset(63, 50), radius: 46)),
        );
      }
      c.drawPath(
        Path()
          ..moveTo(56, 39)
          ..lineTo(71, 39)
          ..lineTo(78, 62)
          ..lineTo(47, 62)
          ..close(),
        glow(const Color(0xFFFFE08A).withValues(alpha: light.night ? .42 : .38)),
      );
    }
    box(66, 59, 80, 62.4, 1.6, const Color(0xFF1E7F78));
    c.drawPath(
      Path()
        ..moveTo(73, 60)
        ..lineTo(76, 45)
        ..lineTo(66, 32),
      line(const Color(0xFF1E7F78), 2.2),
    );
    about(const Offset(66, 32), fault == Fault.light ? .5 : 0, () {
      c.drawPath(
        Path()
          ..moveTo(61.5, 27)
          ..lineTo(68.5, 27)
          ..lineTo(73, 39)
          ..lineTo(54, 39)
          ..close(),
        fill(const Color(0xFF2FA79B)),
      );
      c.drawPath(
        Path()
          ..moveTo(65.5, 27)
          ..lineTo(68.5, 27)
          ..lineTo(73, 39)
          ..lineTo(67, 39)
          ..close(),
        fill(const Color(0xFF1E7F78)),
      );
      box(
        58,
        38.4,
        69,
        40.6,
        1.1,
        on || flicker ? const Color(0xFFFFF2C2) : const Color(0xFF8E8794),
      );
    });
  }

  void _fan() {
    final sick = fault == Fault.fan;
    final jitter = sick ? math.sin(t * 34) * .7 : 0.0;
    const hub = Offset(28, 36);
    box(17, 58, 39, 62.4, 2.2, const Color(0xFF3F6FC4));
    c.drawLine(const Offset(28, 59), const Offset(28, 46), line(const Color(0xFF3F6FC4), 4));
    c
      ..save()
      ..translate(jitter, jitter * .6);
    c.drawCircle(hub, 18.5, fill(const Color(0xFFEAF0F8)));
    // A tired fan catches on every turn. A tested one goes to speed five.
    final turn = sick
        ? (t * .9).floor() * .7 + Curves.easeInOut.transform(beat(1 / .9)) * .7
        : t * (3.4 + run * 9);
    for (var i = 0; i < 3; i++) {
      about(hub, turn + i * 2 * math.pi / 3, () {
        c.drawPath(
          Path()
            ..moveTo(hub.dx - 1.5, hub.dy - 2)
            ..cubicTo(hub.dx - 11, hub.dy - 6, hub.dx - 8, hub.dy - 17, hub.dx + 1, hub.dy - 15.5)
            ..cubicTo(hub.dx + 6, hub.dy - 14, hub.dx + 3, hub.dy - 6, hub.dx + 2, hub.dy - 1)
            ..close(),
          fill(const Color(0xFF7FA6E6)),
        );
      });
    }
    final cage = line(const Color(0xFF3F6FC4), .8);
    for (final r in const [7.0, 13.0]) {
      c.drawCircle(hub, r, cage);
    }
    c
      ..drawCircle(hub, 18.5, line(const Color(0xFF3F6FC4), 2.2))
      ..drawCircle(hub, 3.6, fill(const Color(0xFFD9482B)));
    c.restore();
    if (sick) {
      final p = line(const Color(0xFFD9482B), 1.6);
      for (final s in const [-1.0, 1.0]) {
        final x = hub.dx + s * (24 + beat(.5) * 2);
        c.drawPath(
          Path()
            ..moveTo(x, 27)
            ..lineTo(x + s * 3, 30)
            ..lineTo(x, 33)
            ..lineTo(x + s * 3, 36),
          p,
        );
      }
    }
  }

  // Furniture -----------------------------------------------------------

  void chair() {
    final loose = fault == Fault.leg;
    // Sitting down presses it a little. With a loose leg it rocks.
    final rock = loose ? -.075 + math.sin(t * 3.1) * .035 : 0.0;
    about(const Offset(9, 100), rock, () {
      final sink = run * 1.6;
      for (final x in const [7.0, 37.0]) {
        box(x, 14, x + 4.4, 100, 2, _woodDark);
      }
      // Slats of the back.
      about(
        const Offset(11, 23),
        fault == Fault.back ? .34 + math.sin(t * 2.3) * .05 : 0,
        () => box(9, 19, 39, 28, 3, const Color(0xFFE2A46B)),
      );
      box(9, 34, 39, 43, 3, const Color(0xFFD6965E));
      c.save();
      c.translate(0, sink);
      c.drawPath(
        Path()
          ..moveTo(6, 56)
          ..lineTo(42, 56)
          ..lineTo(46, 65)
          ..lineTo(2, 65)
          ..close(),
        fill(const Color(0xFFE2A46B)),
      );
      box(2, 64, 46, 69, 1.8, _wood);
      c.restore();
      if (fault == Fault.seat) {
        c.drawPath(
          Path()
            ..moveTo(17, 56)
            ..lineTo(21, 60)
            ..lineTo(19, 63)
            ..lineTo(25, 66)
            ..lineTo(23.4, 69),
          line(_iron, 1.6),
        );
      }
      box(3, 68, 8, 100, 2, _wood);
      about(
        const Offset(42, 69),
        loose ? -.3 : 0,
        () => box(40, 68, 45, loose ? 93 : 100, 2, _wood),
      );
      box(8, 82, 40, 85, 1.4, _woodDark);
      if (loose) {
        box(40.6, 66.4, 44.4, 69.4, 1, _steelDark);
        c.drawCircle(const Offset(49, 98), 1.5, fill(_steelDark));
      }
    });
  }

  // Wi-Fi ---------------------------------------------------------------

  void router() {
    final down = fault == Fault.offline || fault == Fault.cable;
    box(0, 38, 44, 42, 1.4, const Color(0xFFD6965E));
    c
      ..drawPath(
        Path()
          ..moveTo(6, 42)
          ..lineTo(10, 42)
          ..lineTo(6, 49)
          ..close(),
        fill(_woodDark),
      )
      ..drawPath(
        Path()
          ..moveTo(38, 42)
          ..lineTo(34, 42)
          ..lineTo(38, 49)
          ..close(),
        fill(_woodDark),
      );
    // Cable down to the wall socket.
    if (fault == Fault.cable) {
      final sway = math.sin(t * 1.8) * .16;
      about(const Offset(24, 38), sway, () {
        c.drawPath(
          Path()
            ..moveTo(24, 37)
            ..quadraticBezierTo(29, 48, 24, 58),
          line(_iron, 1.7),
        );
        box(21.4, 57, 26.6, 63.5, 1, const Color(0xFFF2B21E));
      });
    } else {
      c.drawPath(
        Path()
          ..moveTo(32, 37)
          ..cubicTo(40, 46, 26, 54, 31, 66),
        line(_iron, 1.7),
      );
    }
    box(26, 65, 36, 74, 1.8, const Color(0xFFF6EEE4));
    box(29, 68, 33, 71.4, .8, _iron);

    // Antennas.
    final droop = fault == Fault.signal ? -.85 + math.sin(t * 1.4) * .04 : -.16;
    about(
      const Offset(11, 26),
      droop,
      () => c.drawLine(const Offset(11, 27), const Offset(11, 8), line(_iron, 2.8)),
    );
    about(
      const Offset(33, 26),
      .16,
      () => c.drawLine(const Offset(33, 27), const Offset(33, 8), line(_iron, 2.8)),
    );
    box(5, 25, 39, 38, 3.4, const Color(0xFF4A3F63));
    box(5, 34, 39, 38, 2.4, _iron);
    for (var i = 0; i < 4; i++) {
      final on = switch (fault) {
        Fault.offline => i == 0 && beat(1) < .5,
        Fault.cable => i == 0,
        Fault.signal => i < 2,
        _ => beat(1.6 - run, i * .37) > .22,
      };
      c.drawCircle(
        Offset(12 + i * 5.2, 30),
        1.35,
        on
            ? glow(down ? const Color(0xFFFF6A4D) : const Color(0xFF8BE07A))
            : fill(const Color(0xFF2A2340)),
      );
    }
    if (!down) {
      for (var i = 0; i < (fault == Fault.signal ? 1 : 3); i++) {
        final k = math.sin((t * (2.2 + run * 5)) - i * .9) * .5 + .5;
        c.drawArc(
          Rect.fromCircle(center: const Offset(22, 20), radius: 5.0 + i * 5),
          -math.pi * .78,
          math.pi * .56,
          false,
          line(const Color(0xFF2F8FD0), 2)
            ..color = light.on(const Color(0xFF2F8FD0)).withValues(alpha: .35 + .65 * k),
        );
      }
    }
  }

  // Cleaning ------------------------------------------------------------

  void broom() {
    if (fault == Fault.web) {
      final thread = line(const Color(0xFF8D83A0), .8);
      const o = Offset.zero;
      for (final a in const [.04, .42, .82, 1.2, 1.53]) {
        c.drawLine(o, Offset(math.cos(a), math.sin(a)) * 25, thread);
      }
      for (final r in const [8.0, 14.5, 21.0]) {
        final p = Path()..moveTo(r, 0);
        for (final a in const [.42, .82, 1.2, 1.53]) {
          p.quadraticBezierTo(
            math.cos(a - .2) * r * .86,
            math.sin(a - .2) * r * .86,
            math.cos(a) * r,
            math.sin(a) * r,
          );
        }
        c.drawPath(p, thread);
      }
      final y = 31 + math.sin(t * .9) * 7;
      c
        ..drawLine(const Offset(17, 14), Offset(17, y), thread)
        ..drawCircle(Offset(17, y + 2), 2.5, fill(_iron));
      for (final s in const [-1.0, 1.0]) {
        for (final d in const [-1.2, .6, 2.4]) {
          c.drawPath(
            Path()
              ..moveTo(17, y + 2)
              ..quadraticBezierTo(17 + s * 4, y + d, 17 + s * 5.4, y + d + 2.6),
            line(_iron, .8),
          );
        }
      }
    }
    if (fault == Fault.floor) {
      c
        ..drawOval(const Rect.fromLTRB(-10, 95, 34, 103), fill(const Color(0xFF9B7A5C)))
        ..drawOval(const Rect.fromLTRB(-4, 96.4, 12, 99.6), fill(const Color(0xFFB59475)));
      for (final o in const [Offset(39, 99), Offset(45, 97), Offset(-14, 98)]) {
        c.drawOval(Rect.fromCenter(center: o, width: 4, height: 2), fill(const Color(0xFF9B7A5C)));
      }
    }
    // The broom sweeps a little when somebody looks.
    about(const Offset(28, 14), .2 + math.sin(t * 7) * .09 * run, () {
      c.drawLine(const Offset(24, 12), const Offset(24, 76), line(_wood, 3.2));
      box(20.4, 72, 27.6, 79, 1.6, const Color(0xFFD9482B));
      c.drawPath(
        Path()
          ..moveTo(20, 78)
          ..lineTo(28, 78)
          ..lineTo(33, 97)
          ..lineTo(15, 97)
          ..close(),
        fill(const Color(0xFFE8BE5B)),
      );
      for (final x in const [19.0, 24.0, 29.0]) {
        c.drawLine(
          Offset(24 + (x - 24) * .55, 81),
          Offset(x, 95),
          line(const Color(0xFFC1943A), 1),
        );
      }
    });
    // Bin.
    if (fault == Fault.bin) {
      for (final (x, y, r, tone) in const [
        (38.0, 70.0, 5.0, Color(0xFFFFFAF3)),
        (47.0, 68.5, 5.6, Color(0xFFF1C6D2)),
        (43.0, 63.0, 4.8, Color(0xFFFFFAF3)),
        (31.0, 97.6, 3.4, Color(0xFFFFFAF3)),
      ]) {
        c.drawCircle(Offset(x, y), r, fill(tone));
        c.drawPath(
          Path()
            ..moveTo(x - r * .5, y)
            ..lineTo(x, y - r * .3)
            ..lineTo(x + r * .4, y + r * .2),
          line(const Color(0xFFCDBFC4), .8),
        );
      }
    }
    c
      ..drawPath(
        Path()
          ..moveTo(32, 73)
          ..lineTo(54, 73)
          ..lineTo(51, 100)
          ..lineTo(35, 100)
          ..close(),
        fill(const Color(0xFF3E9C74)),
      )
      ..drawPath(
        Path()
          ..moveTo(47, 73)
          ..lineTo(54, 73)
          ..lineTo(51, 100)
          ..lineTo(46, 100)
          ..close(),
        fill(const Color(0xFF2C7A59)),
      );
    box(30.5, 70.5, 55.5, 75, 2, const Color(0xFF57B88D));
  }

  // Everything else -----------------------------------------------------

  void door() {
    final hinge = fault == Fault.hinge;
    // The corridor behind it.
    box(0, 0, 60, 100, 1.5, _woodDark);
    box(4, 4, 56, 100, 1, const Color(0xFF55374A));
    final swing = hinge ? .12 + math.sin(t * 1.1) * .03 : run * .55;
    c
      ..save()
      ..translate(4, hinge ? 3.4 : 0)
      ..scale(1 - swing * .8, 1)
      ..skew(0, hinge ? .035 : swing * .06)
      ..translate(-4, 0);
    box(4, 4, 56, 100, 1, const Color(0xFF2F8C86));
    box(48, 4, 56, 100, 1, const Color(0xFF24716C));
    box(12, 48, 44, 92, 2, const Color(0xFF24716C));
    box(14, 50, 44, 92, 2, const Color(0xFF3BA39B));
    // The little window.
    box(12, 9, 44, 40, 2, const Color(0xFF24716C));
    box(15, 12, 41, 37, 1, const Color(0xFFF6D9A4));
    about(const Offset(16, 12), fault == Fault.pane ? .17 : 0, () {
      box(15, 12, 41, 37, 1, const Color(0xFFBFE3EA));
      c.drawPath(
        Path()
          ..moveTo(20, 37)
          ..lineTo(32, 12)
          ..lineTo(36, 12)
          ..lineTo(24, 37)
          ..close(),
        fill(const Color(0xFFDFF3F5)),
      );
      c.drawLine(const Offset(28, 12), const Offset(28, 37), line(const Color(0xFF24716C), 1.6));
    });
    for (final y in const [14.0, 82.0]) {
      box(3, y, 7, y + 8, 1, const Color(0xFFE0A93E));
    }
    // Lock plate and handle.
    box(45, 50, 52, 68, 2, const Color(0xFFE0A93E));
    c.drawCircle(const Offset(48.5, 63.5), 1.3, fill(_iron));
    about(
      const Offset(48.5, 55.5),
      fault == Fault.lock ? -.75 + math.sin(t * 9) * (beat(2.4) < .4 ? .12 : 0) : -.3 * run,
      () => c.drawLine(
        const Offset(48.5, 55.5),
        const Offset(39, 55.5),
        line(const Color(0xFFF5CE74), 3),
      ),
    );
    c.restore();
  }
}
