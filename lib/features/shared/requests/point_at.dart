import 'dart:math' as math;

import '../../../core/core.dart';

/// A part of a drawing you can point at: what it stands for, what it is
/// called, where it is in the units of the drawing, and on which side its name
/// hangs.
typedef Part<V> = ({V value, String name, Offset at, bool left});

/// A drawing with rings on the parts you can choose and their names beside it.
/// [place] is told how much room the names need, so that none of them covers
/// the drawing.
class PointAt<V> extends StatelessWidget {
  const PointAt({
    super.key,
    required this.parts,
    required this.picked,
    required this.onPick,
    required this.place,
    required this.picture,
  });
  final List<Part<V>> parts;
  final V? picked;
  final ValueChanged<V> onPick;

  /// Where the drawing goes in a box of this size, when the names need this
  /// much room on the left and on the right.
  final Placement Function(Size box, double left, double right) place;
  final Widget Function(Placement at) picture;

  static const _apart = 46.0, _edge = 6.0, _pad = 11.0, _most = 1.15;
  static final _style = T.small.weight(640);

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final size = box.biggest;
      final at = place(size, _room(context, true), _room(context, false));
      return Stack(
        children: [
          Positioned.fill(child: picture(at)),
          for (final left in const [true, false])
            for (final (i, (part, spot, y)) in _column([
              for (final p in parts)
                if (p.left == left) (p, at.spot(p.at)),
            ], size.height).indexed)
              ..._mark(context, part, spot, y, i),
        ],
      );
    },
  );

  /// The width that the longest name on one side takes away from the drawing.
  double _room(BuildContext context, bool left) {
    final paint = TextPainter(
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: _most),
    );
    var widest = 0.0;
    for (final p in parts) {
      if (p.left != left) continue;
      paint
        ..text = TextSpan(text: p.name, style: _style)
        ..layout();
      widest = math.max(widest, paint.width);
    }
    paint.dispose();
    return widest == 0 ? 16 : _edge + widest + _pad * 2 + 8;
  }

  /// Names on one side, moved apart so that none covers another.
  List<(Part<V>, Offset, double)> _column(List<(Part<V>, Offset)> side, double height) {
    side.sort((a, b) => a.$2.dy.compareTo(b.$2.dy));
    final placed = <(Part<V>, Offset, double)>[];
    var top = _edge;
    for (final (i, (part, spot)) in side.indexed) {
      final lowest = math.max(top, height - _edge - _apart * (side.length - i));
      final y = (spot.dy - 22).clamp(top, lowest);
      placed.add((part, spot, y));
      top = y + _apart;
    }
    return placed;
  }

  List<Widget> _mark(BuildContext context, Part<V> part, Offset spot, double y, int i) {
    final h = context.hues;
    final on = part.value == picked;
    void pick() {
      Buzz.tap(context);
      onPick(part.value);
    }

    return [
      Positioned(
        left: spot.dx - 24,
        top: spot.dy - 24,
        child: ExcludeSemantics(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: pick,
            child: _Ring(on: on, seed: i),
          ),
        ),
      ),
      Positioned(
        left: part.left ? _edge : null,
        right: part.left ? null : _edge,
        top: y,
        child: Press(
          onTap: pick,
          selected: on,
          label: part.name,
          child: SizedBox(
            height: 44,
            child: Center(
              child: AnimatedContainer(
                duration: context.motion(Moves.quick),
                padding: const EdgeInsets.symmetric(horizontal: _pad, vertical: 7),
                decoration: ShapeDecoration(
                  color: on ? h.bloom : const Color(0xF5FFFFFF),
                  shape: Corners.soft(12),
                ),
                child: MediaQuery.withClampedTextScaling(
                  maxScaleFactor: _most,
                  child: Text(part.name, style: _style.tint(on ? h.onBloom : Hues.slipInk)),
                ),
              ),
            ),
          ),
        ),
      ),
    ];
  }
}

/// Where a drawing starts, and how large one of its units is.
@immutable
class Placement {
  const Placement(this.origin, this.unit);

  /// As large as fits between the names, but no taller than [tallest]. [solid]
  /// is what the drawing covers in its own units. It stands on [foot], in the
  /// middle if the names on the [left] and the [right] leave room for that.
  factory Placement.fit(
    Size box,
    Rect solid, {
    required double left,
    required double right,
    required double foot,
    required double tallest,
  }) {
    final u = math.min(tallest / solid.height, (box.width - left - right) / solid.width);
    final wide = solid.width * u;
    final x = ((box.width - wide) / 2).clamp(left, math.max(left, box.width - right - wide));
    return Placement(Offset(x - solid.left * u, foot - solid.bottom * u), u);
  }

  final Offset origin;
  final double unit;

  /// Where a point of the drawing is on the screen.
  Offset spot(Offset at) => origin + at * unit;

  /// Moves and scales [canvas], so that whatever is painted next can use the
  /// units of the drawing.
  void apply(Canvas canvas) => canvas
    ..translate(origin.dx, origin.dy)
    ..scale(unit);

  @override
  bool operator ==(Object other) =>
      other is Placement && other.origin == origin && other.unit == unit;

  @override
  int get hashCode => Object.hash(origin, unit);
}

class _Ring extends StatelessWidget {
  const _Ring({required this.on, required this.seed});
  final bool on;
  final int seed;

  @override
  Widget build(BuildContext context) {
    final color = context.hues.bloom;
    return LivePaint(of: (on, color), size: const Size.square(48), (canvas, size, time) {
      final c = size.center(Offset.zero);
      final wave = (time * .6 + seed / 3) % 1;
      final ring = Paint()..style = PaintingStyle.stroke;
      if (!on) {
        canvas.drawCircle(
          c,
          8 + wave * 13,
          ring
            ..strokeWidth = 2
            ..color = Colors.white.withValues(alpha: .9 * (1 - wave)),
        );
      }
      canvas
        ..drawCircle(
          c,
          on ? 17 : 8.5,
          ring
            ..strokeWidth = 5
            ..color = Colors.white,
        )
        ..drawCircle(
          c,
          on ? 17 : 8.5,
          ring
            ..strokeWidth = 2.6
            ..color = color,
        );
    });
  }
}
