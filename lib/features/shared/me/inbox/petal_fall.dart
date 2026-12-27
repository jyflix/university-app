import 'dart:math' as math;

import 'package:flutter/scheduler.dart';

import '../../../../core/core.dart';

/// The length of the petal that marks something new, and its angle at rest in
/// radians.
const markSize = 17.0;
const markTurn = .5;

/// The mark on something you have not read: one petal of your own flower.
class PetalMark extends StatelessWidget {
  const PetalMark({super.key});

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: const Size(16, 20),
    painter: _MarkPainter(RoleLook.of(context.me.role).flower),
  );
}

class _MarkPainter extends CustomPainter {
  _MarkPainter(this.flower);
  final BlossomSpec flower;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..translate(size.width / 2, size.height / 2)
      ..rotate(markTurn);
    _paintPetal(canvas, flower);
  }

  @override
  bool shouldRepaint(_MarkPainter old) => old.flower != flower;
}

/// One petal around the origin. Pale flowers get a darker edge, so the mark
/// shows on white paper too.
void _paintPetal(Canvas canvas, BlossomSpec flower, [double alpha = 1]) {
  final path = petalPath(flower, markSize, wide: 1.25).shift(const Offset(0, markSize / 2));
  final pale = flower.edge.computeLuminance() > .6;
  canvas.drawPath(path, Paint()..color = flower.edge.withValues(alpha: alpha));
  if (pale) {
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = Color.lerp(flower.edge, const Color(0xFF5A3A10), .5)!.withValues(alpha: alpha),
    );
  }
}

/// Goes around a page, so that anything on it can let a petal [drop].
class PetalFall extends StatefulWidget {
  const PetalFall({super.key, required this.child});
  final Widget child;

  /// Drops one petal from the middle of [context]'s widget. Does nothing when
  /// motion is turned down.
  static void drop(BuildContext context) {
    if (context.calm) return;
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    context.findAncestorStateOfType<_PetalFallState>()?._add(
      box.localToGlobal(box.size.center(Offset.zero)),
    );
  }

  @override
  State<PetalFall> createState() => _PetalFallState();
}

class _PetalFallState extends State<PetalFall> with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker((d) {
    _time.value = d.inMicroseconds / 1e6;
    _petals.removeWhere((p) => _time.value - p.$2 > 1.8);
    if (_petals.isEmpty) _ticker.stop();
  });
  final _time = ValueNotifier<double>(0);

  /// Where each falling petal started, and when, in seconds of the ticker.
  final _petals = <(Offset, double)>[];

  void _add(Offset global) {
    final at = (context.findRenderObject()! as RenderBox).globalToLocal(global);
    if (!_ticker.isActive) {
      _time.value = 0;
      _ticker.start();
    }
    _petals.add((at, _time.value));
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      widget.child,
      Positioned.fill(
        child: IgnorePointer(
          child: RepaintBoundary(
            child: CustomPaint(
              painter: _FallPainter(_petals, _time, RoleLook.of(context.me.role).flower),
            ),
          ),
        ),
      ),
    ],
  );
}

class _FallPainter extends CustomPainter {
  _FallPainter(this.petals, this.time, this.flower) : super(repaint: time);
  final List<(Offset, double)> petals;
  final ValueNotifier<double> time;
  final BlossomSpec flower;

  @override
  void paint(Canvas canvas, Size size) {
    for (final (i, (from, since)) in petals.indexed) {
      final t = time.value - since;
      // It lets go, then rocks from side to side as the air takes it.
      final rock = math.sin(t * 5.2 + i) * math.min(1, t * 2.4);
      canvas
        ..save()
        ..translate(from.dx - 26 * t + rock * 20, from.dy + 40 * t + 190 * t * t)
        ..rotate(markTurn + rock * .8 + t * (i.isEven ? 1.4 : -1.1))
        ..scale(1, .45 + .55 * math.cos(t * 4 + i * .7).abs());
      _paintPetal(canvas, flower, ((1.8 - t) / .5).clamp(0, 1));
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_FallPainter old) => old.flower != flower;
}
