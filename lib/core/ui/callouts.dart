import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../design/hues.dart';
import '../design/theme.dart';
import '../design/type.dart';
import '../motion/live_paint.dart';
import '../motion/motion.dart';
import '../motion/press.dart';

/// A part of a picture you can point at, and what it is called.
typedef Callout<V> = ({V value, String label, Offset at});

/// A picture with rings on the parts you can choose and their names at the
/// nearer edge. Fills the box it is given.
class Callouts<V> extends StatelessWidget {
  const Callouts({super.key, required this.spots, required this.picked, required this.onPick, required this.picture});

  /// Where the parts are, for a picture of this size.
  final List<Callout<V>> Function(Size size) spots;
  final V? picked;
  final ValueChanged<V> onPick;
  final Widget picture;

  static const _apart = 46.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final size = box.biggest;
        return Stack(children: [
          Positioned.fill(child: picture),
          for (final left in const [true, false])
            for (final (i, (spot, y)) in _column([for (final s in spots(size)) if ((s.at.dx < size.width / 2) == left) s], size).indexed) ..._mark(context, spot, size, i, left, y),
        ]);
      });

  /// Names on one side, moved apart so that none covers another.
  List<(Callout<V>, double)> _column(List<Callout<V>> spots, Size size) {
    spots.sort((a, b) => a.at.dy.compareTo(b.at.dy));
    final placed = <(Callout<V>, double)>[];
    var top = 6.0;
    for (final (i, s) in spots.indexed) {
      final lowest = math.max(top, size.height - 6 - _apart * (spots.length - i));
      final y = (s.at.dy - 22).clamp(top, lowest);
      placed.add((s, y));
      top = y + _apart;
    }
    return placed;
  }

  List<Widget> _mark(BuildContext context, Callout<V> spot, Size size, int i, bool left, double y) {
    final on = spot.value == picked;
    void pick() {
      Buzz.tap(context);
      onPick(spot.value);
    }

    return [
      Positioned(
        left: spot.at.dx - 24,
        top: spot.at.dy - 24,
        child: ExcludeSemantics(child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: pick, child: _Ring(on: on, seed: i))),
      ),
      Positioned(
        left: left ? 6 : null,
        right: left ? null : 6,
        top: y,
        child: Press(
          onTap: pick,
          selected: on,
          label: spot.label,
          child: SizedBox(
            height: 44,
            child: Center(
              child: AnimatedContainer(
                duration: context.motion(Moves.quick),
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                decoration: ShapeDecoration(color: on ? context.hues.bloom : const Color(0xF5FFFFFF), shape: Corners.soft(12)),
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: size.width * .32),
                  child: MediaQuery.withClampedTextScaling(
                    maxScaleFactor: 1.15,
                    child: Text(spot.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.small.weight(640).tint(on ? context.hues.onBloom : Hues.slipInk)),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ];
  }
}

class _Ring extends StatelessWidget {
  const _Ring({required this.on, required this.seed});
  final bool on;
  final int seed;

  @override
  Widget build(BuildContext context) {
    final color = context.hues.bloom;
    return LivePaint(
      of: (on, color),
      size: const Size.square(48),
      (canvas, size, time) {
        final c = size.center(Offset.zero);
        final wave = (time * .6 + seed / 3) % 1;
        final ring = Paint()..style = PaintingStyle.stroke;
        if (!on) canvas.drawCircle(c, 8 + wave * 13, ring..strokeWidth = 2..color = Colors.white.withValues(alpha: .9 * (1 - wave)));
        canvas
          ..drawCircle(c, on ? 17 : 8.5, ring..strokeWidth = 5..color = Colors.white)
          ..drawCircle(c, on ? 17 : 8.5, ring..strokeWidth = 2.6..color = color);
      },
    );
  }
}
