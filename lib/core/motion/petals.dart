import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../blossom/blossom_painter.dart';
import '../blossom/blossom_spec.dart';
import '../campus/store.dart' show Dice;
import 'ambient.dart';
import 'motion.dart';

/// Petals falling in the background, all day, a few at a time.
class PetalDrift extends StatelessWidget {
  const PetalDrift({
    super.key,
    required this.flower,
    this.count = 9,
    this.size = 15,
    this.seed = 3,
  });
  final BlossomSpec flower;
  final int count;
  final double size;
  final int seed;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: RepaintBoundary(
      child: CustomPaint(
        size: Size.infinite,
        painter: _DriftPainter(Ambient.of(context), flower, count, size, seed),
      ),
    ),
  );
}

class _DriftPainter extends CustomPainter {
  _DriftPainter(this.time, this.flower, this.count, this.petal, this.seed) : super(repaint: time);
  final ValueNotifier<double> time;
  final BlossomSpec flower;
  final int count;
  final double petal;
  final int seed;
  late final Path _shape = petalPath(flower, petal).shift(Offset(0, petal / 2));
  final _paint = Paint();

  @override
  void paint(Canvas canvas, Size size) {
    final d = Dice(seed);
    for (var i = 0; i < count; i++) {
      final fall = 9 + d.unit() * 8;
      final phase = d.unit();
      final lane = d.unit();
      final sway = 14 + d.unit() * 26;
      final scale = .6 + d.unit() * .6;
      final spin = .4 + d.unit();
      final t = (time.value / fall + phase) % 1;
      final x = lane * size.width + math.sin(t * 7 + i) * sway + t * 34 - 17;
      final y = -petal * 2 + t * (size.height + petal * 4);
      final fade = t < .08 ? t / .08 : (t > .9 ? (1 - t) / .1 : 1.0);
      canvas
        ..save()
        ..translate(x, y)
        ..rotate(time.value * spin + i * 1.7)
        // Turning edge-on as it tumbles.
        ..scale(scale, scale * (.35 + .65 * math.sin(time.value * spin * 1.6 + i * 2.1).abs()));
      _paint.color = (i % 5 == 4 ? flower.crownEdge : flower.edge).withValues(alpha: .92 * fade);
      canvas
        ..drawPath(_shape, _paint)
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_DriftPainter old) => old.flower != flower || old.count != count;
}

/// Throws a handful of petals into the air. For approvals, full marks and
/// other good news.
abstract final class PetalBurst {
  /// Fires from the middle of [context]'s widget, or from [at] on the screen.
  static void fire(
    BuildContext context,
    BlossomSpec flower, {
    Offset? at,
    int count = 26,
    double power = 1,
  }) {
    if (context.calm) return;
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;
    final box = context.findRenderObject() as RenderBox?;
    final screen =
        at ??
        (box == null || !box.hasSize
            ? Offset.zero
            : box.localToGlobal(box.size.center(Offset.zero)));
    // On a tablet the app does not begin at the edge of the screen, so the
    // point is converted to the overlay's own coordinates.
    final from = (overlay.context.findRenderObject()! as RenderBox).globalToLocal(screen);
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => IgnorePointer(
        child: _Burst(
          from: from,
          flower: flower,
          count: count,
          power: power,
          onDone: () => entry.remove(),
        ),
      ),
    );
    overlay.insert(entry);
  }
}

class _Burst extends StatefulWidget {
  const _Burst({
    required this.from,
    required this.flower,
    required this.count,
    required this.power,
    required this.onDone,
  });
  final Offset from;
  final BlossomSpec flower;
  final int count;
  final double power;
  final VoidCallback onDone;

  @override
  State<_Burst> createState() => _BurstState();
}

class _BurstState extends State<_Burst> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1900))
    ..forward().whenComplete(widget.onDone);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      size: Size.infinite,
      painter: _BurstPainter(_c, widget.from, widget.flower, widget.count, widget.power),
    ),
  );
}

class _BurstPainter extends CustomPainter {
  _BurstPainter(this.t, this.from, this.flower, this.count, this.power) : super(repaint: t);
  final Animation<double> t;
  final Offset from;
  final BlossomSpec flower;
  final int count;
  final double power;
  late final Path _shape = petalPath(flower, 17).shift(const Offset(0, 8));
  final _paint = Paint();

  @override
  void paint(Canvas canvas, Size size) {
    final s = t.value * 1.9;
    final d = Dice(count * 7 + from.dx.round());
    for (var i = 0; i < count; i++) {
      final a = -math.pi / 2 + (d.unit() - .5) * 2.5;
      final v = (230 + d.unit() * 380) * power;
      final drag = 1.9 + d.unit() * .8;
      // Fast out of the hand, then air resistance, then a slow fall.
      final gone = (1 - math.exp(-drag * s)) / drag;
      final x = from.dx + math.cos(a) * v * gone + math.sin(s * 4 + i) * 9 * s;
      final y = from.dy + math.sin(a) * v * gone + 105 * s * s * (.6 + d.unit() * .5);
      final spin = 2 + d.unit() * 6;
      final scale = (.7 + d.unit() * .7) * Curves.easeOutBack.transform((s * 5).clamp(0, 1));
      final fade = ((1.9 - s) / .5).clamp(0.0, 1.0);
      canvas
        ..save()
        ..translate(x, y)
        ..rotate(s * spin + i)
        ..scale(scale, scale * (.3 + .7 * math.cos(s * spin * .9 + i).abs()));
      _paint.color = switch (i % 6) {
        5 => flower.crownBase,
        4 => flower.base,
        _ => flower.edge,
      }.withValues(alpha: fade);
      canvas
        ..drawPath(_shape, _paint)
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_BurstPainter old) => false;
}
