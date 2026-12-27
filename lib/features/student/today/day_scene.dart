import 'dart:math' as math;
import 'dart:ui' as ui;

import '../../../core/core.dart';

/// The day as a sky. The sun runs along the timetable: every class is a bead on
/// its path, and the campus below lives at the same hour.
class DayScene extends StatelessWidget {
  const DayScene({
    super.key,
    required this.hour,
    required this.classes,
    required this.held,
    required this.hint,
    required this.room,
  });

  /// Hour shown, which is not always the hour now.
  final double hour;
  final List<ClassSession> classes;

  /// The sun is under a finger.
  final bool held;

  /// Shows that the sun can be moved.
  final bool hint;

  /// Height of the picture below the headline.
  final double room;

  /// How far the sun walks to each side, as a share of the width.
  static const _reach = .43;

  /// The hour at which the sun stands [x] of the width from the left.
  static double hourAt(double x) =>
      sunset - (sunset - sunrise) * math.acos(((x - .5) / _reach).clamp(-1.0, 1.0)) / math.pi;

  /// Hours that go by while a finger drags the sun at [hour] over the whole
  /// width. The sun stays under the finger, except close to the ground.
  static double perWidth(double hour) =>
      (sunset - sunrise) /
      (_reach * math.pi * math.max(.45, math.sin(math.pi * (hour - sunrise) / (sunset - sunrise))));

  @override
  Widget build(BuildContext context) {
    final time = Ambient.of(context);
    final dim = context.hues.dark ? .22 : 0.0;
    return LayoutBuilder(
      builder: (context, box) {
        // Measured from the ground up, so the ring round the sun stays clear of
        // the headline, also while the page is pulled down.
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

/// The sun's path with the day's classes on it. While a class runs, the ring
/// round the sun fills with its colour.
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
  final double dim;
  final ValueNotifier<double> time;
  final double horizon;
  final double peak;

  /// 1 while the sun is under a finger.
  final double grip;
  final bool hint;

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

    // At night the moon does the sun's job. Beads pass behind either.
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
      // On the face of the sun, but beside the moon, which is too thin for them.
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

/// The campus itself, low enough to leave the sky to the timetable.
class _GroundsPainter extends CustomPainter {
  _GroundsPainter(this.hour, this.classes, this.dim, this.time, {required this.room})
    : super(repaint: time);
  final double hour;
  final List<ClassSession> classes;
  final double dim;
  final ValueNotifier<double> time;
  final double room;

  /// How many people are about: most just before a class starts.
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
    // Where there is little room the buildings shrink and the farthest hill
    // goes: the sun has to pass over them with its ring.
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

  /// Every campus has one. It sleeps under the same tree all day.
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
