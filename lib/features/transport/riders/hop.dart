import 'dart:math' as math;
import 'dart:ui' as ui;

import '../../../core/core.dart';

/// Somebody in the air between the pavement and their seat.
///
/// They crouch, jump in an arc, turn a little, and land. [from] and [to] are
/// on the screen: the shoes when standing, the middle of the seat when sitting.
class Hop extends StatefulWidget {
  const Hop({
    super.key,
    required this.face,
    required this.from,
    required this.to,
    required this.tallFrom,
    required this.tallTo,
    required this.onLand,
    this.wait = Duration.zero,
  });
  final Face face;
  final Offset from, to;
  final double tallFrom, tallTo;
  final VoidCallback onLand;
  final Duration wait;

  /// Shows one hop above the whole page, and removes it when it has landed.
  static void run(
    BuildContext context, {
    required Face face,
    required Offset from,
    required Offset to,
    required double tallFrom,
    required double tallTo,
    required VoidCallback onLand,
    Duration wait = Duration.zero,
  }) {
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => Hop(
        face: face,
        from: from,
        to: to,
        tallFrom: tallFrom,
        tallTo: tallTo,
        wait: wait,
        onLand: () {
          entry.remove();
          entry.dispose();
          onLand();
        },
      ),
    );
    Overlay.of(context).insert(entry);
  }

  @override
  State<Hop> createState() => _HopState();
}

class _HopState extends State<Hop> with SingleTickerProviderStateMixin {
  late final _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 640) + widget.wait)
        ..addStatusListener((s) {
          if (s == AnimationStatus.completed) widget.onLand();
        })
        ..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: CustomPaint(
      size: Size.infinite,
      painter: _HopPainter(_c, widget, widget.wait.inMilliseconds / _c.duration!.inMilliseconds),
    ),
  );
}

class _HopPainter extends CustomPainter {
  _HopPainter(this.t, this.of, this.wait) : super(repaint: t);
  final Animation<double> t;
  final Hop of;

  /// The share of the time, 0 to 1, that passes before the jump begins, so that
  /// several people hop one after the other.
  final double wait;

  @override
  void paint(Canvas canvas, Size size) {
    final all = ((t.value - wait) / (1 - wait)).clamp(0.0, 1.0);
    final crouch = math.sin((all / .22).clamp(0, 1) * math.pi) * .12;
    final fly = ((all - .16) / .84).clamp(0.0, 1.0);
    final along = Curves.easeInOutSine.transform(fly);
    final high = (of.from.dy - of.to.dy).abs() * .3 + 70;
    final at = Offset.lerp(of.from, of.to, along)! - Offset(0, math.sin(fly * math.pi) * high);
    final tall = ui.lerpDouble(of.tallFrom, of.tallTo, along)!;
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..rotate(math.sin(fly * math.pi) * .16 * (of.to.dx > of.from.dx ? 1 : -1))
      ..scale(1 + crouch * .6, 1 - crouch);
    paintFigure(
      canvas,
      Offset.zero,
      tall,
      of.face,
      step: fly > 0 && fly < 1 ? .5 : 0,
      raise: math.sin(fly * math.pi) * .9,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_HopPainter old) => false;
}
