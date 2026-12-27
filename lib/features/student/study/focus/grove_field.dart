import 'dart:math' as math;

import '../../../../core/core.dart';
import 'tree.dart';

/// Where one tree of the grove stands: its index in the list of trees, the foot
/// of its trunk and its height in pixels.
typedef GroveSpot = ({int index, Offset base, double height});

/// Places [trees] in a field of [size], oldest on the left. The newest stands
/// in the front row, and trees planted one after the other stand in different
/// rows. [scale] sizes the trees, [ground] is the back edge of the grass.
/// The result is sorted from the back to the front, ready to be painted.
List<GroveSpot> plantOut(
  List<(int, DateTime, String)> trees,
  Size size, {
  required double ground,
  double scale = 1,
}) {
  final n = trees.length;
  final rows = n < 4 ? 1 : (n < 9 ? 2 : 3);
  final depth = size.height - ground - 14;
  final out = <GroveSpot>[];
  for (var i = 0; i < n; i++) {
    final row = rows - 1 - (n - 1 - i) % rows;
    final near = rows == 1 ? .6 : (row + .6) / rows;
    final d = Dice(i * 31 + 7);
    final height = treeHeight(trees[i].$1) * scale * (.74 + .3 * near), half = height * .52;
    // A tree is as wide as it is tall, and its crown stays in the field.
    final x = math.max(
      half,
      math.min(size.width - half, (i + .5) / n * (size.width - 84) + 42 + (d.unit() - .5) * 14),
    );
    out.add((index: i, base: Offset(x, ground + depth * near), height: height));
  }
  return out..sort((a, b) => a.base.dy.compareTo(b.base.dy));
}

/// The pin over the chosen [tree]. It drops in from above, or glides over from
/// the tree [from], which had it before. Both are indices in the list of trees.
@immutable
class GrovePin {
  const GrovePin(this.tree, this.move, {this.from});
  final int tree;
  final int? from;
  final Animation<double> move;
}

/// The trees planted so far, on grass, in the light of the hour.
class GroveField extends CustomPainter {
  GroveField({
    required this.trees,
    required this.spots,
    required this.tone,
    required this.time,
    required this.colorOf,
    required this.ground,
    this.rise,
    this.pin,
    this.hole,
    this.young,
  }) : super(repaint: Listenable.merge([time, rise, pin?.move]));
  final List<(int, DateTime, String)> trees;
  final List<GroveSpot> spots;
  final SkyTone tone;
  final ValueNotifier<double> time;
  final Color Function(String code) colorOf;
  final double ground;

  /// The trees come up one after the other while this runs, the newest last.
  final Animation<double>? rise;
  final GrovePin? pin;

  /// The hole for the next tree. Null draws none.
  final Offset? hole;

  /// The tree that is growing in the [hole] at the moment: how far it is, 0 to 1,
  /// and its colour. It needs a [hole].
  final (double, Color)? young;

  @override
  void paint(Canvas canvas, Size size) {
    paintMeadow(canvas, size, tone, ground);
    if (hole case final o?) {
      canvas
        ..drawOval(
          Rect.fromCenter(center: o, width: 34, height: 11),
          Paint()..color = tone.on(const Color(0xFF6B4A3E)),
        )
        ..drawOval(
          Rect.fromCenter(center: o + const Offset(0, 1.5), width: 24, height: 6),
          Paint()..color = tone.on(const Color(0xFF3F2A26)),
        );
    }
    for (final s in spots) {
      final up = _up(s.index);
      if (up <= 0) continue;
      paintGroveTree(
        canvas,
        s.base,
        s.height * up,
        tone,
        growth: (.3 + .7 * up).clamp(0, 1),
        flower: colorOf(trees[s.index].$3),
        time: time.value,
        seed: s.index + 2,
      );
    }
    if (young case (final growth, final color)?) {
      paintGroveTree(
        canvas,
        hole!,
        size.height - ground + 34,
        tone,
        growth: math.max(.04, growth),
        flower: color,
        time: time.value,
        seed: 4,
      );
    }
    _pin(canvas);
  }

  /// How far tree [i] has come up. Only the latest ones take turns. The older ones
  /// all start at once, because they are out of view when the grove opens.
  double _up(int i) {
    final t = rise?.value ?? 1;
    if (t >= 1) return 1;
    const shown = 9, each = .06;
    final turn = math.max(0, i - (trees.length - shown)) * each;
    return Moves.spring.transform(((t - turn) / (1 - (shown - 1) * each)).clamp(0, 1));
  }

  /// Hangs over the crown, where no other tree can hide it.
  void _pin(Canvas canvas) {
    final pin = this.pin;
    final to = spots.where((s) => s.index == pin?.tree).firstOrNull;
    if (pin == null || to == null || pin.move.value == 0) return;
    final from = spots.where((s) => s.index == pin.from).firstOrNull,
        t = Moves.spring.transform(pin.move.value);
    Offset over(GroveSpot s) => s.base - Offset(0, s.height * .98 + 6);
    final tip =
        Offset.lerp(from == null ? over(to) - const Offset(0, 44) : over(from), over(to), t)! -
        Offset(0, 3 * math.sin(time.value * 3));
    final alpha = from == null ? (pin.move.value * 3).clamp(0.0, 1.0) : 1.0;
    final color = Color.lerp(
      from == null ? null : colorOf(trees[from.index].$3),
      colorOf(trees[to.index].$3),
      from == null ? 1 : t.clamp(0, 1),
    )!;
    final drop = Path()
      ..moveTo(tip.dx, tip.dy)
      ..cubicTo(tip.dx - 5, tip.dy - 9, tip.dx - 12, tip.dy - 13, tip.dx - 12, tip.dy - 22)
      ..arcToPoint(tip + const Offset(12, -22), radius: const Radius.circular(12))
      ..cubicTo(tip.dx + 12, tip.dy - 13, tip.dx + 5, tip.dy - 9, tip.dx, tip.dy);
    canvas
      ..drawPath(
        drop.shift(const Offset(0, 2)),
        Paint()
          ..color = const Color(0xFF1C1030).withValues(alpha: .3 * alpha)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      )
      ..drawPath(drop, Paint()..color = const Color(0xFFFFF4E2).withValues(alpha: alpha))
      ..drawCircle(tip - const Offset(0, 22), 5.5, Paint()..color = color.withValues(alpha: alpha));
  }

  @override
  bool shouldRepaint(GroveField old) =>
      old.pin != pin ||
      old.spots.length != spots.length ||
      old.tone != tone ||
      old.ground != ground ||
      old.young != young;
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
      Paint()..color = tone.on(const Color(0xFF6BA95C)),
    )
    ..drawPath(
      Path()
        ..moveTo(0, ground + (size.height - ground) * .42)
        ..quadraticBezierTo(
          w * .4,
          ground + (size.height - ground) * .2,
          w,
          ground + (size.height - ground) * .5,
        )
        ..lineTo(w, size.height)
        ..lineTo(0, size.height)
        ..close(),
      Paint()..color = tone.on(const Color(0xFF5E9C57)),
    );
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
