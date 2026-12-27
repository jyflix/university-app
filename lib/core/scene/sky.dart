import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../campus/store.dart' show Dice;
import '../motion/ambient.dart';

/// The colours of the sky over Vanagiri at one hour of the day, and how that
/// light falls on everything under it.
@immutable
class SkyTone {
  const SkyTone(this.top, this.middle, this.low, this.night, {this.glow = 0});

  /// Colours at [hour] (0 to 24). [dim] deepens them for the night theme.
  factory SkyTone.at(double hour, {double dim = 0}) {
    final h = hour % 24;
    var i = 0;
    while (i < _marks.length - 2 && _marks[i + 1].$1 <= h) {
      i++;
    }
    final (from, a) = _marks[i];
    final (to, b) = _marks[i + 1];
    final sky = SkyTone.lerp(a, b, ((h - from) / (to - from)).clamp(0, 1));
    if (dim == 0) return sky;
    const deep = Color(0xFF120F26);
    return SkyTone(
      Color.lerp(sky.top, deep, dim)!,
      Color.lerp(sky.middle, deep, dim * .85)!,
      Color.lerp(sky.low, deep, dim * .7)!,
      sky.night,
      glow: sky.glow,
    );
  }

  static SkyTone lerp(SkyTone a, SkyTone b, double t) => SkyTone(
    Color.lerp(a.top, b.top, t)!,
    Color.lerp(a.middle, b.middle, t)!,
    Color.lerp(a.low, b.low, t)!,
    a.night + (b.night - a.night) * t,
    glow: a.glow + (b.glow - a.glow) * t,
  );

  final Color top;
  final Color middle;
  final Color low;

  /// 0 in full daylight, 1 in the dark.
  final double night;

  /// How golden the light is, strongest at sunrise and sunset.
  final double glow;

  static const _night = Color(0xFF17131F), _day = Color(0xFFFFFFFF);

  /// Text colour for words between two heights, counted from the top of the sky
  /// (0) to its middle (1). In the evening it is far brighter down there than
  /// at the top, so the one wins that reads better at its worse end.
  Color inkOver(double from, double to) {
    final a = Color.lerp(top, middle, from)!.computeLuminance(),
        b = Color.lerp(top, middle, to)!.computeLuminance();
    final dark = (math.min(a, b) + .05) / (_night.computeLuminance() + .05),
        light = 1.05 / (math.max(a, b) + .05);
    return dark > light ? _night : _day;
  }

  /// The text colour for a headline.
  Color get ink => inkOver(.5, .8);

  /// The colour for buttons and text at the upper edge.
  Color get barInk => inkOver(.15, .4);
  bool get darkSky => top.computeLuminance() <= .19;

  /// How something of this [color] looks in the present light. At sunrise and
  /// sunset walls turn rosy and shadows violet: a plain wash of orange would
  /// turn the lawns to mud.
  Color on(Color color, [double strength = 1]) {
    final g = glow * strength;
    final lit = Color.from(
      alpha: color.a,
      red: math.min(1, color.r * (1 + .05 * g)),
      green: color.g * (1 - .16 * g),
      blue: color.b * (1 - .13 * g),
    );
    final dark = shade(strength);
    return Color.lerp(lit, dark.withValues(alpha: color.a), dark.a)!;
  }

  /// The dark that lies over everything now, as a wash for pictures that have
  /// colours of their own.
  Color shade([double strength = 1]) {
    final g = glow * strength;
    return Color.lerp(
      const Color(0xFF16143A),
      const Color(0xFF43246E),
      g,
    )!.withValues(alpha: night * (.66 - .1 * g) * strength);
  }

  /// Something far away: it fades into the horizon. [far] runs from 0 to 1.
  Color haze(Color color, double far) => Color.lerp(on(color), low, far)!;

  /// The sky at certain hours; the colours in between are mixed. Words lie on the
  /// upper half. Around sunrise and sunset that half changes between bright and
  /// dark within minutes, because neither text colour reads well on the way.
  static const _marks = [
    (0.0, SkyTone(Color(0xFF0C0F2C), Color(0xFF181C49), Color(0xFF2D2C61), 1)),
    (4.3, SkyTone(Color(0xFF11163A), Color(0xFF2B2A60), Color(0xFF5A4580), 1)),
    (5.35, SkyTone(Color(0xFF4C4C8C), Color(0xFF8F5E8E), Color(0xFFE0907E), .62, glow: .6)),
    (5.7, SkyTone(Color(0xFF7C82BE), Color(0xFFE09C98), Color(0xFFFFBE8A), .48, glow: .75)),
    (6.8, SkyTone(Color(0xFF74AEE4), Color(0xFFF6C9AE), Color(0xFFFFE2A8), .08, glow: .7)),
    (9.0, SkyTone(Color(0xFF63B3EC), Color(0xFFA9DAF3), Color(0xFFE6F4EF), 0, glow: .08)),
    (12.5, SkyTone(Color(0xFF52A9EC), Color(0xFF97D3F5), Color(0xFFDFF3F5), 0)),
    (15.8, SkyTone(Color(0xFF63AFE6), Color(0xFFB2DAEB), Color(0xFFFBEBC6), 0, glow: .16)),
    (17.6, SkyTone(Color(0xFF6E93D4), Color(0xFFF7B788), Color(0xFFFFD58E), .1, glow: .85)),
    (18.15, SkyTone(Color(0xFF8084C6), Color(0xFFF0987F), Color(0xFFFFC07C), .24, glow: .95)),
    (18.45, SkyTone(Color(0xFF6A5C9E), Color(0xFFC4627C), Color(0xFFFFA56C), .34, glow: 1)),
    (18.8, SkyTone(Color(0xFF403F88), Color(0xFFA84D7C), Color(0xFFF98F6A), .46, glow: 1)),
    (19.7, SkyTone(Color(0xFF1A1D4E), Color(0xFF4A3879), Color(0xFF9A5487), .8, glow: .25)),
    (21.0, SkyTone(Color(0xFF0D1030), Color(0xFF1C1F4F), Color(0xFF38326B), 1)),
    (24.0, SkyTone(Color(0xFF0C0F2C), Color(0xFF181C49), Color(0xFF2D2C61), 1)),
  ];

  @override
  bool operator ==(Object other) =>
      other is SkyTone &&
      other.top == top &&
      other.middle == middle &&
      other.low == low &&
      other.night == night &&
      other.glow == glow;

  @override
  int get hashCode => Object.hash(top, middle, low, night, glow);
}

/// Sunrise at Vanagiri in hours, near enough for the whole year.
const sunrise = 6.0;

/// Sunset at Vanagiri in hours, near enough for the whole year.
const sunset = 18.6;

/// Where the sun stands on its arc at [hour]. Below the horizon before
/// sunrise and after sunset.
Offset sunAt(Size size, double hour, {double horizon = .78, double peak = .2}) {
  final t = (hour - sunrise) / (sunset - sunrise);
  final a = math.pi * (1 - t);
  final rx = size.width * .43, ry = size.height * (horizon - peak);
  return Offset(size.width / 2 + math.cos(a) * rx, size.height * horizon - math.sin(a) * ry);
}

/// Where the moon stands on its arc at [hour]. It rises just after sunset and is
/// below the horizon by day.
Offset moonAt(Size size, double hour, {double horizon = .78, double peak = .16}) {
  final since = (hour - 18.8 + 24) % 24;
  final t = since / 11;
  final a = math.pi * (1 - t);
  return Offset(
    size.width / 2 + math.cos(a) * size.width * .42,
    size.height * horizon - math.sin(a) * size.height * (horizon - peak),
  );
}

/// The seed of a sky whose clouds all pass above a headline and never behind it.
const clearSky = 4002;

/// The sky at [hour] (0 to 24): gradient, stars, sun, moon and clouds. It fills
/// its box.
class Sky extends StatelessWidget {
  const Sky({
    super.key,
    required this.hour,
    this.dim = 0,
    this.sun = true,
    this.clouds = 5,
    this.horizon = .78,
    this.peak = .2,
    this.seed = clearSky,
  });
  final double hour;
  final double dim;
  final bool sun;
  final int clouds;
  final double horizon;
  final double peak;
  final int seed;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      size: Size.infinite,
      painter: SkyPainter(
        hour: hour,
        time: Ambient.of(context),
        dim: dim,
        sun: sun,
        clouds: clouds,
        horizon: horizon,
        peak: peak,
        seed: seed,
        lift: SkyPainter.bar - MediaQuery.paddingOf(context).top,
      ),
    ),
  );
}

/// Paints a [Sky]. The clouds drift with [time], in seconds.
class SkyPainter extends CustomPainter {
  SkyPainter({
    required this.hour,
    required this.time,
    this.dim = 0,
    this.sun = true,
    this.clouds = 5,
    this.horizon = .78,
    this.peak = .2,
    this.seed = clearSky,
    this.lift = 0,
  }) : super(repaint: time);
  final double hour;
  final ValueNotifier<double> time;
  final double dim;
  final bool sun;
  final int clouds;
  final double horizon;
  final double peak;
  final int seed;

  /// How much higher than usual the clouds are, in pixels. On a phone whose status
  /// bar is less tall than [bar] the headline stands higher, and so must they.
  final double lift;

  /// The height of the status bar for which the clouds were arranged.
  static const bar = 47.0;

  @override
  void paint(Canvas canvas, Size size) {
    final tone = SkyTone.at(hour, dim: dim);
    final frame = Offset.zero & size;
    canvas.drawRect(
      frame,
      Paint()
        ..shader = ui.Gradient.linear(
          frame.topCenter,
          Offset(size.width / 2, size.height * math.min(1, horizon + .08)),
          [tone.top, tone.middle, tone.low],
          const [0, .56, 1],
        ),
    );
    if (tone.night > .15) _stars(canvas, size, tone.night);
    if (sun) {
      _sun(canvas, size, tone);
      _moon(canvas, size, tone);
    }
    _clouds(canvas, size, tone);
  }

  void _stars(Canvas canvas, Size size, double night) {
    final d = Dice(seed * 13 + 5);
    final p = Paint();
    for (var i = 0; i < 64; i++) {
      final o = Offset(d.unit() * size.width, d.unit() * d.unit() * size.height * horizon);
      final r = .5 + d.unit() * 1.1;
      final beat = .55 + .45 * math.sin(time.value * (.7 + d.unit() * 1.6) + i * 1.9);
      p.color = const Color(0xFFFFFFFF)
          .withValues(alpha: ((night - .15) / .85).clamp(0, 1) * (.35 + .65 * beat));
      canvas.drawCircle(o, r, p);
    }
  }

  void _sun(Canvas canvas, Size size, SkyTone tone) {
    if (hour < sunrise - .7 || hour > sunset + .7) return;
    final c = sunAt(size, hour, horizon: horizon, peak: peak);
    final low = tone.glow;
    final core = Color.lerp(const Color(0xFFFFF3C4), const Color(0xFFFFB05C), low)!;
    canvas
      ..drawCircle(
        c,
        88,
        Paint()
          ..shader = ui.Gradient.radial(c, 88, [
            core.withValues(alpha: .55),
            core.withValues(alpha: 0),
          ]),
      )
      ..drawCircle(c, 25, Paint()..color = core)
      ..drawCircle(
        c,
        20.5,
        Paint()
          ..color = Color.lerp(
            const Color(0xFFFFFFFF),
            const Color(0xFFFFD27E),
            low,
          )!.withValues(alpha: .85),
      );
  }

  void _moon(Canvas canvas, Size size, SkyTone tone) {
    if (tone.night < .5) return;
    final c = moonAt(size, hour, horizon: horizon, peak: peak);
    final fade = ((tone.night - .5) * 2).clamp(0.0, 1.0);
    const pale = Color(0xFFF6EFD9);
    final body = Path.combine(
      PathOperation.difference,
      Path()..addOval(Rect.fromCircle(center: c, radius: 20)),
      Path()..addOval(Rect.fromCircle(center: c + const Offset(10, -6), radius: 17)),
    );
    canvas
      ..drawCircle(
        c,
        62,
        Paint()
          ..shader = ui.Gradient.radial(c, 62, [
            pale.withValues(alpha: .3 * fade),
            pale.withValues(alpha: 0),
          ]),
      )
      ..drawPath(body, Paint()..color = pale.withValues(alpha: fade));
  }

  void _clouds(Canvas canvas, Size size, SkyTone tone) {
    final d = Dice(seed * 7 + 2);
    for (var i = 0; i < clouds; i++) {
      final depth = d.unit();
      final w = 70 + depth * 90;
      final speed = 2.4 + depth * 4;
      final span = size.width + w * 2;
      final x = (d.unit() * span + time.value * speed) % span - w;
      // A low strip of sky has no headline, so its clouds need no lift.
      final y = size.height * (.1 + d.unit() * .4) - (size.height > 300 ? lift : 0);
      final tint = Color.lerp(const Color(0xFFFFFFFF), tone.middle, .22 + tone.night * .6)!;
      paintCloud(
        canvas,
        Offset(x, y),
        w,
        tint.withValues(alpha: (.5 + depth * .4) * (1 - tone.night * .62)),
      );
    }
  }

  @override
  bool shouldRepaint(SkyPainter old) =>
      old.hour != hour ||
      old.dim != dim ||
      old.sun != sun ||
      old.clouds != clouds ||
      old.horizon != horizon ||
      old.lift != lift ||
      old.time != time;
}

/// A flat-bottomed cloud, [w] wide, sitting on [at].
void paintCloud(Canvas canvas, Offset at, double w, Color color) {
  final h = w * .3;
  final p = Path()
    ..moveTo(at.dx, at.dy)
    ..cubicTo(
      at.dx - w * .04,
      at.dy - h * .5,
      at.dx + w * .12,
      at.dy - h * .62,
      at.dx + w * .2,
      at.dy - h * .46,
    )
    ..cubicTo(
      at.dx + w * .24,
      at.dy - h * 1.05,
      at.dx + w * .5,
      at.dy - h * 1.15,
      at.dx + w * .56,
      at.dy - h * .62,
    )
    ..cubicTo(
      at.dx + w * .68,
      at.dy - h * .95,
      at.dx + w * .86,
      at.dy - h * .7,
      at.dx + w * .82,
      at.dy - h * .36,
    )
    ..cubicTo(at.dx + w * .96, at.dy - h * .4, at.dx + w * 1.02, at.dy - h * .12, at.dx + w, at.dy)
    ..close();
  canvas.drawPath(p, Paint()..color = color);
}
