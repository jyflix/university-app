import 'dart:math' as math;
import 'dart:ui' as ui;

import '../../../core/core.dart';

/// The picture at the top of the Today tab: a sky whose sun (at night the moon)
/// stands at [hour], the day's classes as coloured beads on the path of the
/// sun, and the campus below in the light of that hour.
///
/// It only draws. Whoever uses it moves the sun by passing another [hour], and
/// turns places on the picture into hours with [hourAt] and [perWidth].
class DayScene extends StatelessWidget {
  const DayScene({
    super.key,
    required this.hour,
    required this.classes,
    required this.held,
    required this.hint,
    required this.room,
  });

  /// The hour shown, as a number with a fraction: 13.5 is half past one. While
  /// somebody drags the sun it differs from the campus time.
  final double hour;
  final List<ClassSession> classes;

  /// Whether a finger holds the sun. Arrows then point to both sides of it.
  final bool held;

  /// Whether the arrows pulse beside the sun, to show that it can be dragged.
  final bool hint;

  /// Height of the picture below the headline, in logical pixels.
  final double room;

  /// How far the sun gets from the middle, as a share of the width. It has to
  /// be the same share as in [sunAt].
  static const _reach = .43;

  /// The hour at which the sun stands at [x], a share of the width from the
  /// left. The result lies between sunrise and sunset.
  static double hourAt(double x) =>
      sunset - (sunset - sunrise) * math.acos(((x - .5) / _reach).clamp(-1.0, 1.0)) / math.pi;

  /// How many hours pass for a drag across the whole width while the sun stands
  /// at [hour]. At this rate the sun stays under the finger. Near the horizon,
  /// where the path is steep, the rate is limited and the sun falls behind.
  static double perWidth(double hour) =>
      (sunset - sunrise) /
      (_reach * math.pi * math.max(.45, math.sin(math.pi * (hour - sunrise) / (sunset - sunrise))));

  @override
  Widget build(BuildContext context) {
    final time = Ambient.of(context);
    final dim = context.hues.dark ? .22 : 0.0;
    return LayoutBuilder(
      builder: (context, box) {
        // Measured from the bottom, because the scene grows upwards while the
        // page is pulled down. So the ring around the sun never reaches the
        // headline.
        final horizon = 1 - room * .36 / box.maxHeight, peak = 1 - (room - 40) / box.maxHeight;
        return Stack(
          fit: StackFit.expand,
          children: [
            Sky(hour: hour, dim: dim, horizon: horizon, peak: peak, clouds: 6),
            TweenAnimationBuilder<double>(
              tween: Tween(end: held ? 1 : 0),
              duration: context.motion(Moves.brisk),
              curve: Moves.ease,
              builder: (context, grip, _) => RepaintBoundary(
                child: CustomPaint(
                  painter: _ArcPainter(
                    hour,
                    classes,
                    dim,
                    time,
                    horizon: horizon,
                    peak: peak,
                    grip: grip,
                    hint: hint,
                  ),
                ),
              ),
            ),
            RepaintBoundary(
              child: CustomPaint(painter: _GroundsPainter(hour, classes, dim, time, room: room)),
            ),
            const PetalDrift(flower: Flowers.gulmohar, count: 6, size: 11),
          ],
        );
      },
    );
  }
}

/// Draws the path of the sun as a row of dots and every class as a thick bead on
/// it: in the colour of its course, grey when it is cancelled, pale when it is
/// over at [hour]. While a class is on, a ring around the sun fills up with its
/// colour. The sun itself is drawn by [Sky].
class _ArcPainter extends CustomPainter {
  _ArcPainter(
    this.hour,
    this.classes,
    this.dim,
    this.time, {
    required this.horizon,
    required this.peak,
    required this.grip,
    required this.hint,
  }) : super(repaint: hint ? time : null);
  final double hour;
  final List<ClassSession> classes;

  /// How much darker the colours are in the dark theme, 0 to 1.
  final double dim;

  /// Seconds of the ambient clock. They only move the pulse of the [hint].
  final ValueNotifier<double> time;

  /// Where the path of the sun starts and where it is highest, as shares of the
  /// height measured from the top.
  final double horizon;
  final double peak;

  /// How far the arrows beside the sun have faded in because it is held, 0 to 1.
  final double grip;

  /// Draws a pulsing ring and arrows, whether the sun is held or not.
  final bool hint;

  /// The time of [d] as an hour with a fraction.
  static double _h(DateTime d) => d.hour + d.minute / 60;

  @override
  void paint(Canvas canvas, Size size) {
    final tone = SkyTone.at(hour, dim: dim);
    Offset at(double h) => sunAt(size, h, horizon: horizon, peak: peak);
    Path stretch(double from, double to) {
      final p = Path()..moveTo(at(from).dx, at(from).dy);
      final n = math.max(4, ((to - from) * 8).round());
      for (var i = 1; i <= n; i++) {
        final o = at(from + (to - from) * i / n);
        p.lineTo(o.dx, o.dy);
      }
      return p;
    }

    // At night the moon takes the place of the sun. The clip keeps the path out
    // of the ring, so it seems to pass behind either of them.
    final day = hour > sunrise - .5 && hour < sunset + .5;
    final sun = day ? at(hour) : moonAt(size, hour, horizon: horizon, peak: peak);
    final ring = 29 + 3 * grip;
    canvas
      ..save()
      ..clipPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(Offset.zero & size)
          ..addOval(Rect.fromCircle(center: sun, radius: ring + 4)),
      );
    final ink = tone.ink;
    final dot = Paint()..color = ink.withValues(alpha: tone.darkSky ? .42 : .3);
    for (var h = sunrise; h <= sunset; h += .22) {
      if (!classes.any((c) => h > _h(c.start) && h < _h(c.end))) canvas.drawCircle(at(h), 1.1, dot);
    }
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    for (final c in classes) {
      final done = hour >= _h(c.end);
      final color = c.cancelled ? const Color(0xFF9A93A6) : Hues.toneSolid(c.course.tone);
      final path = stretch(_h(c.start) + .1, _h(c.end) - .1);
      final fade = done ? .5 - tone.night * .22 : 1.0;
      canvas
        ..drawPath(
          path,
          line
            ..strokeWidth = 12.5
            ..color = Colors.white.withValues(alpha: .96 * fade),
        )
        ..drawPath(
          path,
          line
            ..strokeWidth = 7.5
            ..color = color.withValues(alpha: fade),
        );
    }
    canvas.restore();

    final wave = math.max(grip, hint ? .5 + .5 * math.sin(time.value * 2.4) : 0.0);
    final live = classes
        .where((c) => !c.cancelled && hour >= _h(c.start) && hour < _h(c.end))
        .firstOrNull;
    if (live != null) {
      final gone = (hour - _h(live.start)) / (_h(live.end) - _h(live.start));
      canvas
        ..drawCircle(
          sun,
          ring,
          line
            ..strokeWidth = 7.5
            ..color = Colors.white.withValues(alpha: .96),
        )
        ..drawArc(
          Rect.fromCircle(center: sun, radius: ring),
          -math.pi / 2,
          2 * math.pi * gone,
          false,
          line
            ..strokeWidth = 4.5
            ..color = Hues.toneSolid(live.course.tone),
        );
    } else if (hint || grip > 0) {
      canvas.drawCircle(
        sun,
        ring,
        line
          ..strokeWidth = 2
          ..color = ink.withValues(alpha: (.3 + .4 * wave) * (hint ? 1 : grip)),
      );
    }
    if (hint || grip > 0) {
      final arrow = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = (day ? Hues.slipInk : ink).withValues(
          alpha: (.4 + .5 * wave) * (hint ? 1 : grip),
        );
      // The arrows lie on the disc of the sun, but beside the moon, whose
      // crescent is too thin for them.
      for (final s in const [-1.0, 1.0]) {
        final o = sun + Offset(s * (day ? 8 + 4 * wave : ring + 11 + 4 * wave), 0);
        canvas.drawPath(
          Path()
            ..moveTo(o.dx - s * 3, o.dy - 5.5)
            ..lineTo(o.dx + s * 2.5, o.dy)
            ..lineTo(o.dx - s * 3, o.dy + 5.5),
          arrow,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_ArcPainter old) =>
      old.hour != hour ||
      old.classes != classes ||
      old.grip != grip ||
      old.hint != hint ||
      old.dim != dim ||
      old.peak != peak ||
      old.horizon != horizon;
}

/// Draws the campus along the lower edge in the light of [hour]: hills, two
/// buildings, the clock tower, trees, lamps, the lawn, people walking by, birds
/// and a sleeping dog.
class _GroundsPainter extends CustomPainter {
  _GroundsPainter(this.hour, this.classes, this.dim, this.time, {required this.room})
    : super(repaint: time);
  final double hour;

  /// Shortly before one of these starts, more people are about.
  final List<ClassSession> classes;

  /// How much darker the colours are in the dark theme, 0 to 1.
  final double dim;

  /// Seconds of the ambient clock. They move people, trees, birds and the dog.
  final ValueNotifier<double> time;

  /// Height of the picture below the headline. In a small one the buildings and
  /// trees shrink and the farthest hill is left out.
  final double room;

  /// How busy the grounds are: 0 is nobody, 1 is six people. It is highest from
  /// about 25 minutes before a class until it starts.
  double get _bustle {
    var b = hour > 7 && hour < 21.5 ? .3 : 0.0;
    for (final c in classes) {
      final to = c.start.hour + c.start.minute / 60 - hour;
      if (to > -.05 && to < .4) b = 1;
    }
    return b;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final tone = SkyTone.at(hour, dim: dim);
    final t = time.value;
    final w = size.width, h = size.height;
    final ground = h - 38;
    // The sun has to pass over the buildings with its ring, so they shrink
    // where there is little room.
    final k = ((room - 105) / 132).clamp(.72, 1.0), tree = .4 + .6 * k;
    paintHills(canvas, size, tone, y: h - 62 * k, seed: 5, layers: k < .9 ? 2 : 3);

    void block(double x, double width, double height, Block b, {double far = 0, double drop = 0}) =>
        paintBlock(
          canvas,
          Rect.fromLTWH(w * x, ground - height * k - drop, w * width, height * k + drop),
          tone,
          b,
          far: far,
          time: t,
        );
    paintTree(canvas, Offset(w * .3, ground - 12), 62 * k, tone, far: .3, seed: 4);
    paintTree(canvas, Offset(w * .76, ground - 12), 70 * k, tone, far: .3, seed: 9);
    block(
      .145,
      .3,
      62,
      const Block(wall: Color(0xFFF1B98C), floors: 2, bays: 6, arches: true, seed: 3),
      far: .06,
      drop: 6,
    );
    block(
      .62,
      .27,
      54,
      const Block(wall: Color(0xFFE79A86), floors: 2, bays: 5, arches: true, seed: 8),
      far: .06,
      drop: 6,
    );
    paintClockTower(canvas, Offset(w * .53, ground), 132 * k, tone, hour: hour);
    paintLamp(canvas, Offset(w * .4, ground + 1), 42 * tree, tone);
    paintLamp(canvas, Offset(w * .69, ground + 1), 42 * tree, tone);

    final lawn = Paint()..color = tone.on(const Color(0xFF5E9C57));
    canvas.drawPath(
      Path()
        ..moveTo(0, ground - 5)
        ..quadraticBezierTo(w * .5, ground + 6, w, ground - 6)
        ..lineTo(w, h)
        ..lineTo(0, h)
        ..close(),
      lawn,
    );
    paintGulmohar(canvas, Offset(w * .055, ground + 3), 118 * tree, tone, time: t, seed: 3);
    paintGulmohar(canvas, Offset(w * .955, ground + 5), 134 * tree, tone, time: t, seed: 7);
    _dog(canvas, Offset(w * .155, ground + 6), tone, t);

    final bustle = _bustle;
    const wear = [
      Color(0xFFDB3515),
      Color(0xFF2F6FE0),
      Color(0xFFF2B21E),
      Color(0xFF1E9E86),
      Color(0xFFD65A9E),
      Color(0xFF6D55D8),
    ];
    const skin = [
      Color(0xFFC98B5E),
      Color(0xFF8D5A3B),
      Color(0xFFDDA77B),
      Color(0xFFA9714A),
      Color(0xFFC98B5E),
      Color(0xFF6E4630),
    ];
    final n = (bustle * 6).round();
    for (var i = 0; i < n; i++) {
      final right = i.isEven;
      final pace = 17 + i * 3.7;
      final run = w + 70;
      var x = (t * pace + i * 137) % run - 35;
      if (!right) x = w - x;
      paintWalker(
        canvas,
        Offset(x, ground + 5 + (i % 3) * 3.0),
        (33 - (i % 3) * 1.6) * tree,
        tone,
        wear: wear[i],
        skin: skin[i],
        bag: i % 3 == 0 ? const Color(0xFF3B3350) : (i % 3 == 1 ? const Color(0xFFE0A100) : null),
        phase: t * (1.9 + i * .1) + i,
        right: right,
      );
    }
    paintBirds(canvas, size, tone, t, y: .5, seed: 2);
  }

  /// The campus dog, asleep beside the tree on the left. It breathes, and now
  /// and then it wags its tail.
  void _dog(Canvas canvas, Offset at, SkyTone tone, double t) {
    final coat = Paint()..color = tone.on(const Color(0xFFC98A4B));
    final dark = Paint()..color = tone.on(const Color(0xFF8A5A30));
    final breath = math.sin(t * 1.5) * .5;
    final wag = math.sin(t * 5) * (math.sin(t * .33) > .6 ? .5 : .04);
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..drawOval(ui.Rect.fromLTWH(-9, -8 - breath * .5, 19, 9 + breath * .5), coat)
      ..drawOval(const ui.Rect.fromLTWH(-15, -6.4, 9.5, 6.6), coat)
      ..drawOval(const ui.Rect.fromLTWH(-13.5, -7.4, 4, 5.4), dark)
      ..drawCircle(const Offset(-15, -3.2), 1.1, Paint()..color = const Color(0xFF241A20));
    canvas
      ..translate(9, -4)
      ..rotate(-.5 + wag)
      ..drawRRect(
        RRect.fromRectAndRadius(
          const ui.Rect.fromLTWH(-1, -1.3, 10, 2.6),
          const Radius.circular(1.3),
        ),
        coat,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_GroundsPainter old) =>
      old.hour != hour || old.dim != dim || old.classes != classes || old.room != room;
}
