import 'dart:math' as math;
import 'dart:ui' as ui;

import '../../../core/core.dart';

/// The day as a sky. The sun runs along the timetable: every class is a bead on
/// its path, and the campus below lives at the same hour.
class DayScene extends StatelessWidget {
  const DayScene({super.key, required this.hour, required this.classes, required this.held, required this.hint});

  /// Hour shown, which is not always the hour now.
  final double hour;
  final List<ClassSession> classes;

  /// The sun is under a finger.
  final bool held;

  /// Shows that the sun can be moved.
  final bool hint;

  static const horizon = .8, peak = .55;

  @override
  Widget build(BuildContext context) {
    final time = Ambient.of(context);
    final dim = context.hues.dark ? .22 : 0.0;
    return Stack(fit: StackFit.expand, children: [
      Sky(hour: hour, dim: dim, horizon: horizon, peak: peak, clouds: 6),
      RepaintBoundary(child: CustomPaint(painter: _ArcPainter(hour, classes, dim, time, held: held, hint: hint && !context.calm))),
      RepaintBoundary(child: CustomPaint(painter: _GroundsPainter(hour, classes, dim, time))),
      PetalDrift(flower: Flowers.gulmohar, count: 6, size: 11),
    ]);
  }
}

/// The sun's path with the day's classes on it.
class _ArcPainter extends CustomPainter {
  _ArcPainter(this.hour, this.classes, this.dim, this.time, {required this.held, required this.hint}) : super(repaint: held || hint ? time : null);
  final double hour;
  final List<ClassSession> classes;
  final double dim;
  final ValueNotifier<double> time;
  final bool held;
  final bool hint;

  static double _h(DateTime d) => d.hour + d.minute / 60;

  @override
  void paint(Canvas canvas, Size size) {
    final tone = SkyTone.at(hour, dim: dim);
    Offset at(double h) => sunAt(size, h, horizon: DayScene.horizon, peak: DayScene.peak);
    Path stretch(double from, double to) {
      final p = Path()..moveTo(at(from).dx, at(from).dy);
      final n = math.max(4, ((to - from) * 8).round());
      for (var i = 1; i <= n; i++) {
        final o = at(from + (to - from) * i / n);
        p.lineTo(o.dx, o.dy);
      }
      return p;
    }

    final dot = Paint()..color = tone.ink.withValues(alpha: tone.darkSky ? .42 : .3);
    for (var h = sunrise; h <= sunset; h += .22) {
      canvas.drawCircle(at(h), 1.1, dot);
    }

    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    for (final c in classes) {
      final from = _h(c.start) + .1, to = _h(c.end) - .1;
      final done = hour >= _h(c.end);
      final live = hour >= _h(c.start) && !done;
      final color = c.cancelled ? const Color(0xFF9A93A6) : Hues.toneSolid(c.course.tone);
      final path = stretch(from, to);
      final fade = done ? .5 - tone.night * .22 : 1.0;
      canvas
        ..drawPath(path, line..strokeWidth = live ? 17 : 12.5
          ..color = Colors.white.withValues(alpha: .96 * fade))
        ..drawPath(path, line..strokeWidth = live ? 11.5 : 7.5
          ..color = color.withValues(alpha: fade));
    }

    // At night the moon does the sun's job.
    final day = hour > sunrise - .5 && hour < sunset + .5;
    final c = day ? at(hour) : moonAt(size, hour, horizon: DayScene.horizon, peak: DayScene.peak);
    if (held || hint) {
      final wave = held ? 1.0 : .5 + .5 * math.sin(time.value * 2.4);
      final arrow = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = tone.ink.withValues(alpha: .4 + .5 * wave);
      for (final s in const [-1.0, 1.0]) {
        final o = c + Offset(s * (37 + 4 * wave), 0);
        canvas.drawPath(
            Path()
              ..moveTo(o.dx - s * 4, o.dy - 6)
              ..lineTo(o.dx + s * 2, o.dy)
              ..lineTo(o.dx - s * 4, o.dy + 6),
            arrow);
      }
      canvas.drawCircle(
          c,
          29,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = tone.ink.withValues(alpha: .3 + .4 * wave));
    }
  }

  @override
  bool shouldRepaint(_ArcPainter old) => old.hour != hour || old.classes != classes || old.held != held || old.hint != hint || old.dim != dim;
}

/// The campus itself, low enough to leave the sky to the timetable.
class _GroundsPainter extends CustomPainter {
  _GroundsPainter(this.hour, this.classes, this.dim, this.time) : super(repaint: time);
  final double hour;
  final List<ClassSession> classes;
  final double dim;
  final ValueNotifier<double> time;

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
    paintHills(canvas, size, tone, y: h * .83, seed: 5);

    void block(double x, double width, double height, Block b, {double far = 0, double drop = 0}) => paintBlock(canvas, Rect.fromLTWH(w * x, ground - height - drop, w * width, height + drop), tone, b, far: far, time: t);
    paintTree(canvas, Offset(w * .3, ground - 12), 62, tone, far: .3, seed: 4);
    paintTree(canvas, Offset(w * .76, ground - 12), 70, tone, far: .3, seed: 9);
    block(.145, .3, 62, const Block(wall: Color(0xFFF1B98C), floors: 2, bays: 6, arches: true, seed: 3), far: .06, drop: 6);
    block(.62, .27, 54, const Block(wall: Color(0xFFE79A86), floors: 2, bays: 5, arches: true, seed: 8), far: .06, drop: 6);
    paintClockTower(canvas, Offset(w * .53, ground), 132, tone, hour: hour);
    paintLamp(canvas, Offset(w * .4, ground + 1), 42, tone);
    paintLamp(canvas, Offset(w * .69, ground + 1), 42, tone);

    final lawn = Paint()..color = tone.on(const Color(0xFF5E9C57));
    canvas.drawPath(
        Path()
          ..moveTo(0, ground - 5)
          ..quadraticBezierTo(w * .5, ground + 6, w, ground - 6)
          ..lineTo(w, h)
          ..lineTo(0, h)
          ..close(),
        lawn);
    paintGulmohar(canvas, Offset(w * .055, ground + 3), 118, tone, time: t, seed: 3);
    paintGulmohar(canvas, Offset(w * .955, ground + 5), 134, tone, time: t, seed: 7);
    _dog(canvas, Offset(w * .155, ground + 6), tone, t);

    final bustle = _bustle;
    const wear = [Color(0xFFDB3515), Color(0xFF2F6FE0), Color(0xFFF2B21E), Color(0xFF1E9E86), Color(0xFFD65A9E), Color(0xFF6D55D8)];
    const skin = [Color(0xFFC98B5E), Color(0xFF8D5A3B), Color(0xFFDDA77B), Color(0xFFA9714A), Color(0xFFC98B5E), Color(0xFF6E4630)];
    final n = (bustle * 6).round();
    for (var i = 0; i < n; i++) {
      final right = i.isEven;
      final pace = 17 + i * 3.7;
      final run = w + 70;
      var x = (t * pace + i * 137) % run - 35;
      if (!right) x = w - x;
      paintWalker(canvas, Offset(x, ground + 5 + (i % 3) * 3.0), 33 - (i % 3) * 1.6, tone, wear: wear[i], skin: skin[i], bag: i % 3 == 0 ? const Color(0xFF3B3350) : (i % 3 == 1 ? const Color(0xFFE0A100) : null), phase: t * (1.9 + i * .1) + i, right: right);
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
      ..drawRRect(RRect.fromRectAndRadius(const ui.Rect.fromLTWH(-1, -1.3, 10, 2.6), const Radius.circular(1.3)), coat)
      ..restore();
  }

  @override
  bool shouldRepaint(_GroundsPainter old) => old.hour != hour || old.dim != dim || old.classes != classes;
}
