import 'dart:math' as math;
import 'dart:ui' as ui;

import '../../../core/core.dart';

/// The weather over the road. Every few minutes a bank of cloud comes up from
/// ahead, covers the sun, rains, and moves on. By day a rainbow stands over
/// the fields for a moment afterwards.
class Weather {
  /// Where the cloud is: 0 still ahead, 1 overhead, 2 gone by.
  double _way = 0;
  double? _last;

  /// Seconds it takes to come over, and to move on.
  static const _coming = 9.0, _going = 14.0;

  /// Moves the weather on to [time], in seconds. It rains as long as it is [wet],
  /// and with [showers] for a short while every few minutes. A [still] picture
  /// has no showers and shows every change at once.
  void step(double time, {required bool wet, required bool showers, required bool still}) {
    final raining = wet || showers && (time % 170 - 73).abs() < 11;
    final before = _last;
    _last = time;
    if (still || before == null) {
      _way = (still ? wet : raining) ? 1 : 0;
    } else if (raining ? _way != 1 : _way > 0) {
      final next = _way + (time - before) / (_way < 1 ? _coming : _going);
      _way = raining && _way < 1 && next >= 1 ? 1 : (next >= 2 ? 0 : next);
    }
  }

  /// How hard it rains, 0 to 1.
  double get rain => (_way <= 1 ? (_way - .8) / .2 : 1 - (_way - 1) / .3).clamp(0.0, 1.0);

  /// How much of the sky is covered, 0 to 1.
  double get cover =>
      Curves.easeInOut.transform((_way <= 1 ? _way / .9 : 1 - (_way - 1) / .8).clamp(0, 1));
  double get _bow => _way <= 1 ? 0 : math.sin(((_way - 1.12) / .8).clamp(0, 1) * math.pi);

  /// The light under the cloud, made from [tone], the light of the hour.
  SkyTone light(SkyTone tone) {
    final grey = cover;
    if (grey == 0) return tone;
    final dull = cloud(tone, 0);
    return SkyTone.lerp(
      tone,
      SkyTone(
        tone.top,
        dull,
        Color.lerp(tone.low, dull, .5)!,
        math.min(1, tone.night + .16),
        glow: tone.glow * .4,
      ),
      grey,
    );
  }

  /// The colour of one layer of the cloud: [deck] 0 is the one behind, 1 the one
  /// in front. The headline can be read on both at any hour.
  static Color cloud(SkyTone tone, int deck) {
    final grey = tone.on(deck == 0 ? const Color(0xFFB4C0CD) : const Color(0xFF9AA9BA));
    return tone.darkSky
        ? Color.lerp(Color.lerp(grey, tone.top, .6), const Color(0xFF1B1B36), .3)!
        : Color.lerp(grey, tone.top, .12)!;
  }

  Size _for = Size.zero;
  double _down = 0;
  final _decks = <Path>[];

  /// Paints the cloud over the sky, behind the hills. Its lower edge hangs
  /// between the headline, which ends at [clear], and the [horizon].
  void paintSky(
    Canvas canvas,
    Size size,
    SkyTone tone, {
    required double clear,
    required double horizon,
  }) {
    if (_way == 0) return;
    final down = clear + (horizon - clear) * .3;
    if (_for != size || _down != down) {
      _for = size;
      _down = down;
      _decks
        ..clear()
        ..addAll([_deck(size.width, down + 14, 3), _deck(size.width, down - 12, 8)]);
    }
    for (final (i, late) in const [(0, 0.0), (1, .16)]) {
      // The layer in front comes and leaves a little later.
      final u = _way <= 1
          ? ((_way - late) / (1 - late)).clamp(0.0, 1.0) - 1
          : ((_way - 1 - late * .5) / (1 - late * .5)).clamp(0.0, 1.0);
      final x =
          -(u < 0 ? -Curves.easeOut.transform(-u) : Curves.easeIn.transform(u)) * size.width * 1.5;
      canvas
        ..save()
        ..translate(x, 0)
        ..drawPath(_decks[i], Paint()..color = cloud(tone, i))
        ..restore();
    }
    final bow = _bow * (1 - tone.night * 4);
    if (bow <= 0) return;
    final r = size.width * .62, middle = Offset(size.width * .54, clear + 12 + r);
    final band = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5.2;
    for (final (i, c) in const [
      Color(0xFFF0604D),
      Color(0xFFF9A23C),
      Color(0xFFFFE066),
      Color(0xFF62C583),
      Color(0xFF4FA3E3),
      Color(0xFF9A7BD6),
    ].indexed) {
      canvas.drawCircle(middle, r - i * 5, band..color = c.withValues(alpha: .5 * bow));
    }
  }

  /// A cloud wider than the scene, with lumps along its ends and underside.
  static Path _deck(double width, double down, int seed) {
    final d = Dice(seed);
    final p = Path()..addRect(Rect.fromLTRB(-width * .1, -40, width * 1.1, down - 8));
    void lump(double x, double y, double r) =>
        p.addOval(Rect.fromCenter(center: Offset(x, y), width: r * 2.5, height: r * 1.7));
    for (var x = -width * .12; x < width * 1.14; x += 46) {
      lump(x + d.unit() * 14, down - 14, 20 + d.unit() * 12);
    }
    for (var y = -10.0; y < down - 24; y += 42) {
      lump(-width * .1 - d.unit() * 22, y, 34 + d.unit() * 16);
      lump(width * 1.1 + d.unit() * 22, y, 34 + d.unit() * 16);
    }
    return p;
  }

  /// The rain itself, over everything, and its rings on the road between
  /// [road] and [near]. [s] is how far the bus has come in pixels.
  void paintRain(
    Canvas canvas,
    Size size,
    SkyTone tone,
    double time, {
    required double road,
    required double near,
    required double s,
    required double v,
  }) {
    final hard = rain;
    if (hard == 0) return;
    final light = Color.lerp(tone.low, Colors.white, .55)!;
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    for (var i = 0; i < 16 * hard; i++) {
      final d = Dice(i * 11 + 3);
      final age = (time * (1.2 + d.unit() * .5) + d.unit()) % 1;
      final span = size.width + 40,
          x = (d.unit() * span - s) % span - 20,
          y = road + 10 + (near - road - 12) * d.unit();
      canvas.drawOval(
        Rect.fromCenter(center: Offset(x, y), width: 5 + age * 15, height: 2 + age * 5),
        ring..color = light.withValues(alpha: .5 * (1 - age)),
      );
    }
    final lean = -6 - v * .07;
    final points = <Offset>[];
    for (var i = 0; i < 90 * hard; i++) {
      final d = Dice(i * 7 + 1);
      final fall = (d.unit() + time * (1.25 + d.unit() * .5)) % 1;
      final x = d.unit() * (size.width + 80), y = fall * (size.height + 30) - 20;
      points
        ..add(Offset(x + lean * fall * 4, y))
        ..add(Offset(x + lean * fall * 4 + lean, y + 14));
    }
    canvas.drawPoints(
      ui.PointMode.lines,
      points,
      Paint()
        ..strokeWidth = 1.3
        ..strokeCap = StrokeCap.round
        ..color = light.withValues(alpha: .62),
    );
  }
}
