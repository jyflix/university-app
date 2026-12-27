import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:flutter/scheduler.dart';

import '../../../../core/core.dart';

/// Twelve days of leave as twelve peepal leaves. Days you ask for turn gold
/// and drop, days that were granted lie brown on the grass, and a refused
/// request sends its leaves back up. The branch can be shaken.
class LeaveBranch extends StatefulWidget {
  const LeaveBranch({
    super.key,
    required this.left,
    required this.asked,
    required this.top,
    this.hour,
    this.leaf = 38,
  });

  /// Days still on the branch.
  final int left;

  /// Days asked for and not decided.
  final int asked;

  /// Where the branch hangs, in pixels from the top.
  final double top;

  /// The hour of the day, from 0 to 24, for the light in the garden behind the
  /// branch. Null leaves the garden out, for forms.
  final double? hour;

  /// Length of a leaf.
  final double leaf;

  /// The days of leave in a year, one leaf for each.
  static const days = 12;

  @override
  State<LeaveBranch> createState() => _LeaveBranchState();
}

class _LeaveBranchState extends State<LeaveBranch> with TickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_step);
  late final AnimationController _gust = AnimationController.unbounded(vsync: this);
  final _moved = ValueNotifier(0);
  late final List<double> _fall = [for (var i = 0; i < LeaveBranch.days; i++) _goal(i)];
  Duration _last = Duration.zero;

  double _goal(int i) => i < widget.left.clamp(0, LeaveBranch.days) ? 0 : 1;

  @override
  void didUpdateWidget(LeaveBranch old) {
    super.didUpdateWidget(old);
    if (old.left == widget.left) return;
    if (context.calm) {
      for (var i = 0; i < _fall.length; i++) {
        _fall[i] = _goal(i);
      }
      _moved.value++;
    } else if (!_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  void _step(Duration at) {
    final dt = (at - _last).inMicroseconds / 1e6;
    _last = at;
    var busy = false;
    for (var i = 0; i < _fall.length; i++) {
      final goal = _goal(i);
      if (_fall[i] == goal) continue;
      busy = true;
      // Each one takes its own time down. Going back up is quicker.
      final pace = goal == 1 ? .8 + (i * 7 % 5) * .09 : 1.9;
      _fall[i] = goal == 1 ? math.min(1, _fall[i] + dt * pace) : math.max(0, _fall[i] - dt * pace);
    }
    _moved.value++;
    if (!busy) _ticker.stop();
  }

  void _pull(double dx) {
    _gust.stop();
    final before = _gust.value;
    _gust.value = (before + dx * .012).clamp(-1.4, 1.4);
    if ((before * 3).truncate() != (_gust.value * 3).truncate()) Buzz.tick(context);
  }

  void _letGo(double velocity) {
    context.calm
        ? _gust.value = 0
        : _gust.animateWith(
            SpringSimulation(
              const SpringDescription(mass: 1, stiffness: 62, damping: 2.6),
              _gust.value,
              0,
              velocity * .006,
            ),
          );
  }

  @override
  void dispose() {
    _ticker.dispose();
    _gust.dispose();
    _moved.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final time = Ambient.of(context);
    return Semantics(
      image: true,
      label:
          '${widget.left} of ${LeaveBranch.days} days of leave are still on the branch${widget.asked > 0 ? ', ${widget.asked} are asked for' : ''}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragUpdate: (d) => _pull(d.delta.dx),
        onHorizontalDragEnd: (d) => _letGo(d.velocity.pixelsPerSecond.dx),
        onHorizontalDragCancel: () => _letGo(0),
        onTapUp: (_) => _letGo(900),
        child: RepaintBoundary(
          child: CustomPaint(
            size: Size.infinite,
            painter: _BranchPainter(
              widget,
              _fall,
              SkyTone.at(
                widget.hour ?? 12,
                dim: widget.hour != null && context.hues.dark ? .22 : 0,
              ),
              time,
              _gust,
              Listenable.merge([time, _moved, _gust]),
            ),
          ),
        ),
      ),
    );
  }
}

class _BranchPainter extends CustomPainter {
  _BranchPainter(this.branch, this.fall, this.tone, this.time, this.gust, Listenable repaint)
    : super(repaint: repaint);
  final LeaveBranch branch;
  final List<double> fall;
  final SkyTone tone;
  final ValueNotifier<double> time;
  final Animation<double> gust;

  /// The light on whatever is near. At night it is brighter than the light on
  /// the hills, or the branch would be lost in the dark.
  late final _near = SkyTone(tone.top, tone.middle, tone.low, tone.night * .62, glow: tone.glow);

  static const _green = [Color(0xFF3F8A52), Color(0xFF5BA764), Color(0xFF2F7549)];
  static const _gold = Color(0xFFF2B21E);
  static const _brown = Color(0xFFB9713E);

  @override
  void paint(Canvas canvas, Size size) {
    final t = time.value;
    final w = size.width;
    final scene = branch.hour != null;
    final ground = size.height - (scene ? 42 : 14);
    if (scene) _garden(canvas, size, ground, t);
    final tone = _near;

    final sway = math.sin(t * .8) * .05 + gust.value;
    final dip = sway * 9;
    // The branch comes in from the right and thins out to the left.
    Offset at(double k) {
      final u = 1 - k;
      final a = Offset(w + 14, branch.top + branch.leaf * .12),
          b = Offset(w * .62, branch.top - branch.leaf * .34 + dip * .4),
          c = Offset(w * .34, branch.top + branch.leaf * .95 + dip),
          d = Offset(w * .05, branch.top + branch.leaf * .42 + dip * 1.5);
      return a * (u * u * u) + b * (3 * u * u * k) + c * (3 * u * k * k) + d * (k * k * k);
    }

    final bark = Paint()
      ..color = tone.on(const Color(0xFF6B4A3E))
      ..strokeCap = StrokeCap.round;
    final shine = Paint()
      ..color = tone.on(const Color(0xFF8D6654))
      ..strokeCap = StrokeCap.round;
    const n = 26;
    for (var i = 0; i < n; i++) {
      final wide = branch.leaf * (.36 - .3 * i / n);
      canvas.drawLine(at(i / n), at((i + 1) / n), bark..strokeWidth = wide);
    }
    for (var i = 0; i < n; i++) {
      final up = Offset(0, -branch.leaf * .1 * (1 - i / n));
      canvas.drawLine(
        at(i / n) + up,
        at((i + 1) / n) + up,
        shine..strokeWidth = branch.leaf * (.1 - .08 * i / n),
      );
    }

    final stalk = Paint()
      ..color = tone.on(const Color(0xFF7A9A4C))
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < LeaveBranch.days; i++) {
      final from = at(.1 + i * .88 / (LeaveBranch.days - 1));
      final long = branch.leaf * (i.isEven ? .22 : .62);
      final swing = sway * (.5 + (i * 5 % 4) * .16) + math.sin(t * 1.3 + i * 1.7) * .05;
      final tip = from + Offset(math.sin(-swing) * long, math.cos(swing) * long);
      canvas.drawLine(from, tip, stalk);
      final down = Curves.easeInOutSine.transform(fall[i]);
      final rest = _rest(i, w, ground, scene);
      final settled = branch.asked + branch.left > i;
      final color = down <= 0
          ? _green[i % 3]
          : Color.lerp(_green[i % 3], settled ? _gold : _brown, (down * 2.4).clamp(0, 1))!;
      final wobble = math.sin(down * math.pi * 2.6 + i) * (1 - (down - .5).abs() * 2).clamp(0, 1);
      final o = Offset.lerp(tip, rest, down)! + Offset(wobble * branch.leaf * .9, 0);
      final lying = 1.25 + (i * 37 % 100) / 100 * 1.6;
      canvas
        ..save()
        ..translate(o.dx, o.dy)
        ..rotate((1 - down) * swing + down * lying + wobble * .6)
        // A leaf on the ground is seen at a slant, so it looks flatter.
        ..scale(1, 1 - .28 * down);
      _leaf(canvas, branch.leaf * (.94 + (i * 3 % 4) * .04), tone.on(color));
      canvas.restore();
    }
  }

  /// Where a leaf comes to lie.
  Offset _rest(int i, double w, double ground, bool scene) {
    final x = (i * 61 % 100) / 100;
    return Offset(w * (scene ? .36 + x * .5 : .12 + x * .7), ground + (i * 13 % 3) * 3.5 - 4);
  }

  /// A peepal leaf hanging from the origin: a heart with a long tip.
  void _leaf(Canvas canvas, double l, Color color) {
    final half = Path()
      ..moveTo(0, l * .07)
      ..cubicTo(l * .16, -l * .05, l * .46, l * .06, l * .41, l * .33)
      ..cubicTo(l * .36, l * .58, l * .08, l * .66, 0, l)
      ..close();
    canvas.drawPath(half, Paint()..color = Color.lerp(color, const Color(0xFF16143A), .14)!);
    canvas
      ..save()
      ..scale(-1, 1)
      ..drawPath(half, Paint()..color = color)
      ..restore();
    final vein = Paint()
      ..color = Color.lerp(color, const Color(0xFFFFF4E2), .5)!
      ..strokeWidth = math.max(1, l * .035)
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawLine(Offset(0, l * .08), Offset(0, l * .8), vein)
      ..drawLine(
        Offset(0, l * .34),
        Offset(-l * .24, l * .22),
        vein..strokeWidth = math.max(.8, l * .022),
      )
      ..drawLine(Offset(0, l * .34), Offset(l * .24, l * .22), vein)
      ..drawLine(Offset(0, l * .54), Offset(-l * .18, l * .42), vein)
      ..drawLine(Offset(0, l * .54), Offset(l * .18, l * .42), vein);
  }

  /// A lawn, and a chair that is free.
  void _garden(Canvas canvas, Size size, double ground, double t) {
    final w = size.width;
    paintHills(canvas, size, tone, y: ground - 34, seed: 7);
    final near = _near;
    paintTree(canvas, Offset(w * .93, ground - 4), 58, tone, far: .3, seed: 3);
    paintTree(canvas, Offset(w * .8, ground - 6), 40, tone, far: .4, seed: 5);
    canvas.drawPath(
      Path()
        ..moveTo(0, ground - 12)
        ..quadraticBezierTo(w * .45, ground - 2, w, ground - 14)
        ..lineTo(w, size.height)
        ..lineTo(0, size.height)
        ..close(),
      Paint()..color = tone.on(const Color(0xFF6BA75E)),
    );

    canvas
      ..save()
      ..translate(w * .1, ground + 12);
    final wood = Paint()
      ..color = near.on(const Color(0xFFB87545))
      ..strokeWidth = 4.4
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawOval(const Rect.fromLTRB(-6, -4, 78, 5), Paint()..color = const Color(0x2A120C20))
      ..drawLine(const Offset(2, 0), const Offset(54, -36), wood)
      ..drawLine(const Offset(58, 0), const Offset(8, -70), wood);
    final cloth = Path()
      ..moveTo(8, -72)
      ..quadraticBezierTo(22, -26, 34, -20)
      ..quadraticBezierTo(46, -18, 56, -38)
      ..lineTo(62, -34)
      ..quadraticBezierTo(50, -10, 34, -12)
      ..quadraticBezierTo(16, -16, 2, -68)
      ..close();
    canvas
      ..drawPath(cloth, Paint()..color = near.on(const Color(0xFFE4602A)))
      ..drawPath(
        Path()
          ..moveTo(8, -72)
          ..quadraticBezierTo(22, -26, 34, -20)
          ..quadraticBezierTo(46, -18, 56, -38),
        Paint()
          ..color = near.on(const Color(0xFFFFF4E2))
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6,
      )
      // Tea on a stool, still hot.
      ..drawRRect(
        RRect.fromLTRBR(74, -20, 96, -16, const Radius.circular(2)),
        Paint()..color = near.on(const Color(0xFFB87545)),
      )
      ..drawLine(const Offset(78, -16), const Offset(76, 1), wood..strokeWidth = 3)
      ..drawLine(const Offset(92, -16), const Offset(94, 1), wood)
      ..drawPath(
        Path()
          ..moveTo(80, -31)
          ..lineTo(90, -31)
          ..lineTo(88.4, -20)
          ..lineTo(81.6, -20)
          ..close(),
        Paint()..color = near.on(const Color(0xFFFFF4E2)),
      )
      ..drawRect(
        const Rect.fromLTRB(80.4, -29, 89.6, -26),
        Paint()..color = near.on(const Color(0xFFB5743B)),
      );
    final steam = Paint()
      ..color = const Color(0x88FFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;
    final s = math.sin(t * 1.6) * 2.4;
    canvas
      ..drawPath(
        Path()
          ..moveTo(83, -34)
          ..quadraticBezierTo(81 + s, -40, 84, -46),
        steam,
      )
      ..drawPath(
        Path()
          ..moveTo(87, -34)
          ..quadraticBezierTo(89 - s, -41, 87, -48),
        steam,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_BranchPainter old) =>
      old.branch.left != branch.left ||
      old.branch.asked != branch.asked ||
      old.branch.top != branch.top ||
      old.tone != tone;
}
