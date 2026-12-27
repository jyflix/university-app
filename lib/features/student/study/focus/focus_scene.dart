import 'dart:math' as math;
import 'dart:ui' as ui;

import '../../../../core/core.dart';
import 'grove_field.dart';
import 'seed.dart';
import 'tree.dart';

/// Where everything stands on the focus page, on every size of phone.
@immutable
class FocusPlan {
  const FocusPlan(this.size, {required this.clear});
  final Size size;

  /// Where the headline ends while the time is chosen, in pixels from the top.
  final double clear;

  /// Where the horizon lies and where the sun is highest, as shares of the height
  /// from the top. [Sky] gets the same numbers.
  static const horizon = .7, peak = .5;

  double get ground => size.height * horizon;

  /// The top of the row of courses to choose from. It lies in front of the hills.
  double get chips => ground - 56;

  /// The spot of earth that takes the seed and later carries the tree.
  Offset get base => Offset(size.width / 2, ground + size.height * .06 + 26);

  Rect get dial {
    final side = math.min(size.width * .68, chips - clear - 18);
    return Offset((size.width - side) / 2, clear + (chips - clear - side) / 2) & Size.square(side);
  }

  /// Height of the tree when [minutes] are over.
  double tall(int minutes) => math.min(size.height * .4, treeHeight(minutes) * 2.1);
}

/// The face of the dial on its way to its place in the sky, where it goes on
/// shining as the sun or, at night, as the moon. It starts as `FocusDial`
/// looks and ends as [Sky] draws them.
class DialFlight {
  DialFlight(this.plan, this.tone, double hour)
    : _night = tone.night >= .5,
      _home = tone.night >= .5
          ? moonAt(plan.size, hour, horizon: FocusPlan.horizon, peak: FocusPlan.peak)
          : sunAt(plan.size, hour, horizon: FocusPlan.horizon, peak: FocusPlan.peak);
  final FocusPlan plan;
  final SkyTone tone;
  final bool _night;
  final Offset _home;

  static const _paper = Color(0xFFFFF7EA), _pale = Color(0xFFF6EFD9);

  /// Middle and radius of the face when it is [e] of the way there, 0 to 1. Its
  /// path is a flat arc.
  (Offset, double) face(double e) {
    final dial = plan.dial;
    final way = Offset.lerp(dial.center, _home, e)!;
    return (
      way - Offset(0, math.sin(e * math.pi) * 34),
      ui.lerpDouble(dial.width / 2 - 5, _night ? 20 : 25, e)!,
    );
  }

  void paint(Canvas canvas, double e) {
    final (c, r) = face(e);
    if (_night) {
      final fade = ((tone.night - .5) * 2).clamp(0.0, 1.0),
          halo = math.max(62.0, r * 1.2),
          k = r / 20;
      // The shadow of the earth comes over the full moon last.
      final bite = Curves.easeInOut.transform(((e - .62) / .38).clamp(0, 1));
      final full = Path()..addOval(Rect.fromCircle(center: c, radius: r));
      final shape = bite == 0
          ? full
          : Path.combine(
              PathOperation.difference,
              full,
              Path()..addOval(
                Rect.fromCircle(
                  center: c + Offset.lerp(const Offset(36, -22), const Offset(10, -6), bite)! * k,
                  radius: 17 * k,
                ),
              ),
            );
      canvas
        ..drawCircle(
          c,
          halo,
          Paint()
            ..shader = ui.Gradient.radial(c, halo, [
              _pale.withValues(alpha: .3 * fade * e),
              _pale.withValues(alpha: 0),
            ]),
        )
        ..drawPath(shape, Paint()..color = Color.lerp(_paper, _pale.withValues(alpha: fade), e)!);
      return;
    }
    final halo = math.max(88.0, r * 1.2);
    final core = Color.lerp(const Color(0xFFFFF3C4), const Color(0xFFFFB05C), tone.glow)!;
    final middle = Color.lerp(const Color(0xFFFFFFFF), const Color(0xFFFFD27E), tone.glow)!;
    canvas
      ..drawCircle(
        c,
        halo,
        Paint()
          ..shader = ui.Gradient.radial(c, halo, [
            core.withValues(alpha: .55 * e),
            core.withValues(alpha: 0),
          ]),
      )
      ..drawCircle(c, r, Paint()..color = Color.lerp(_paper, core, e)!)
      ..drawCircle(c, r * .82, Paint()..color = middle.withValues(alpha: .85 * e));
  }
}

/// Paints a [DialFlight] while it lasts.
class DialFlightPainter extends CustomPainter {
  DialFlightPainter(this.flight, this.e) : super(repaint: e);
  final DialFlight flight;
  final Animation<double> e;

  @override
  void paint(Canvas canvas, Size size) => flight.paint(canvas, e.value);

  @override
  bool shouldRepaint(DialFlightPainter old) => old.flight != flight || old.e != e;
}

/// The hills, the grass and the tree that is growing on the focus page.
class FocusField extends CustomPainter {
  FocusField(
    this.plan,
    this.tone, {
    required this.time,
    required this.sown,
    required this.growth,
    required this.minutes,
    required this.color,
  }) : super(repaint: Listenable.merge([time, sown, growth]));
  final FocusPlan plan;
  final SkyTone tone;
  final ValueNotifier<double> time;

  /// 0 until the seed is in the ground, 1 when its first leaves are out.
  final Animation<double> sown;

  /// How much of the time is over, 0 to 1.
  final Animation<double> growth;
  final int minutes;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final ground = plan.ground, base = plan.base, t = sown.value;
    paintHills(canvas, size, tone, y: ground - 6, seed: 5);
    paintTree(canvas, Offset(size.width * .08, ground + 4), 78, tone, far: .3, seed: 3);
    paintTree(canvas, Offset(size.width * .94, ground + 2), 62, tone, far: .3, seed: 8);
    paintMeadow(canvas, size, tone, ground);
    if (t == 0) return;
    // The ring round the seed widens over the grass and fades.
    final wave = Curves.easeOut.transform((t / .5).clamp(0, 1));
    if (wave < 1) {
      canvas.drawOval(
        Rect.fromCenter(
          center: base + const Offset(0, 4),
          width: 130 * (1 + wave * .7),
          height: 44 * (1 + wave * .7),
        ),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.5 * (1 - wave * .6)
          ..color = const Color(0xFFFFF4E2).withValues(alpha: 1 - wave),
      );
    }
    paintSoil(canvas, base, tone, hole: 1 - Curves.easeOut.transform((t / .26).clamp(0, 1)));
    // Something shows above the ground from the first second.
    final leaves = Moves.bouncy.transform(((t - .3) / .7).clamp(0, 1));
    paintGroveTree(
      canvas,
      base,
      plan.tall(minutes),
      tone,
      growth: .05 * leaves + .95 * growth.value,
      flower: color,
      time: time.value,
      seed: 4,
    );
  }

  @override
  bool shouldRepaint(FocusField old) =>
      old.tone != tone ||
      old.plan.size != plan.size ||
      old.minutes != minutes ||
      old.color != color;
}
