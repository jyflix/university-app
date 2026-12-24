import 'dart:math' as math;

import '../../../../core/core.dart';
import 'tree.dart';

/// Where one tree of the grove stands.
typedef GroveSpot = ({int index, Offset base, double height});

/// Places [trees] in a field of [size]: oldest at the back, newest in front.
/// [scale] sizes the trees, [ground] is the line the back row stands on.
List<GroveSpot> plantOut(List<(int, DateTime, String)> trees, Size size, {required double ground, double scale = 1}) {
  final n = trees.length;
  final rows = n < 4 ? 1 : (n < 9 ? 2 : 3);
  final depth = size.height - ground - 14;
  final out = <GroveSpot>[];
  for (var i = 0; i < n; i++) {
    // Neighbours in time stand in different rows.
    final row = i % rows;
    final near = rows == 1 ? .6 : (row + .6) / rows;
    final d = Dice(i * 31 + 7);
    final x = (i + .5) / n * (size.width - 70) + 35 + (d.unit() - .5) * 14;
    out.add((index: i, base: Offset(x, ground + depth * near), height: treeHeight(trees[i].$1) * scale * (.74 + .3 * near)));
  }
  return out..sort((a, b) => a.base.dy.compareTo(b.base.dy));
}

/// The trees planted so far, on grass, in the light of the hour.
class GroveField extends CustomPainter {
  GroveField({required this.trees, required this.spots, required this.tone, required this.time, required this.colorOf, required this.ground, this.chosen, this.hole}) : super(repaint: time);
  final List<(int, DateTime, String)> trees;
  final List<GroveSpot> spots;
  final SkyTone tone;
  final ValueNotifier<double> time;
  final Color Function(String code) colorOf;
  final double ground;

  /// Tree with a pin over it.
  final int? chosen;

  /// An empty place for the next one.
  final Offset? hole;

  @override
  void paint(Canvas canvas, Size size) {
    paintMeadow(canvas, size, tone, ground);
    if (hole case final o?) {
      canvas
        ..drawOval(Rect.fromCenter(center: o, width: 34, height: 11), Paint()..color = tone.on(const Color(0xFF6B4A3E)))
        ..drawOval(Rect.fromCenter(center: o + const Offset(0, 1.5), width: 24, height: 6), Paint()..color = tone.on(const Color(0xFF3F2A26)));
    }
    for (final s in spots) {
      final (_, _, code) = trees[s.index];
      paintGroveTree(canvas, s.base, s.height, tone, growth: 1, flower: colorOf(code), time: time.value, seed: s.index + 2);
    }
    for (final s in spots) {
      if (s.index == chosen) _pin(canvas, s.base - Offset(0, s.height * .98 + 6 + 3 * math.sin(time.value * 3)), colorOf(trees[s.index].$3));
    }
  }

  /// Hangs over the crown, where no other tree can hide it.
  static void _pin(Canvas canvas, Offset tip, Color color) {
    final drop = Path()
      ..moveTo(tip.dx, tip.dy)
      ..cubicTo(tip.dx - 5, tip.dy - 9, tip.dx - 12, tip.dy - 13, tip.dx - 12, tip.dy - 22)
      ..arcToPoint(tip + const Offset(12, -22), radius: const Radius.circular(12))
      ..cubicTo(tip.dx + 12, tip.dy - 13, tip.dx + 5, tip.dy - 9, tip.dx, tip.dy);
    canvas
      ..drawPath(
          drop.shift(const Offset(0, 2)),
          Paint()
            ..color = const Color(0xFF1C1030).withValues(alpha: .3)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3))
      ..drawPath(drop, Paint()..color = const Color(0xFFFFF4E2))
      ..drawCircle(tip - const Offset(0, 22), 5.5, Paint()..color = color);
  }

  @override
  bool shouldRepaint(GroveField old) => old.chosen != chosen || old.trees.length != trees.length || old.tone != tone || old.spots.length != spots.length || old.ground != ground;
}

/// Grass with a soft back edge, tufts and a few flowers.
void paintMeadow(Canvas canvas, Size size, SkyTone tone, double ground) {
  final w = size.width;
  canvas
    ..drawPath(
        Path()
          ..moveTo(0, ground - 4)
          ..quadraticBezierTo(w * .3, ground - 16, w * .6, ground - 6)
          ..quadraticBezierTo(w * .85, ground + 2, w, ground - 8)
          ..lineTo(w, size.height)
          ..lineTo(0, size.height)
          ..close(),
        Paint()..color = tone.on(const Color(0xFF6BA95C)))
    ..drawPath(
        Path()
          ..moveTo(0, ground + (size.height - ground) * .42)
          ..quadraticBezierTo(w * .4, ground + (size.height - ground) * .2, w, ground + (size.height - ground) * .5)
          ..lineTo(w, size.height)
          ..lineTo(0, size.height)
          ..close(),
        Paint()..color = tone.on(const Color(0xFF5E9C57)));
  final blade = Paint()
    ..strokeWidth = 1.6
    ..strokeCap = StrokeCap.round
    ..color = tone.on(const Color(0xFF3F7F47)).withValues(alpha: .7);
  final d = Dice(19);
  for (var i = 0; i < w / 13; i++) {
    final o = Offset(d.unit() * w, ground + 6 + d.unit() * math.max(1, size.height - ground - 8));
    for (final k in const [-2.6, 0.0, 2.6]) {
      canvas.drawLine(o + Offset(k * .4, 0), o + Offset(k, -5 + k.abs() * .5), blade);
    }
  }
}
