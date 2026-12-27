import 'dart:math' as math;

import '../../../../core/core.dart';

/// The pass, folded into a plane. Throw it at the guest and it loops across
/// and lands in their hand. [PaperPlaneState.fly] does the same for a button.
class PaperPlane extends StatefulWidget {
  const PaperPlane({
    super.key,
    required this.from,
    required this.to,
    required this.peak,
    required this.onLanded,
  });

  /// Where it waits to be thrown.
  final Offset from;
  final Offset to;

  /// How high it may climb, in pixels from the top.
  final double peak;
  final VoidCallback onLanded;

  @override
  State<PaperPlane> createState() => PaperPlaneState();
}

/// Public, so that a button on the page can call [fly] as well.
class PaperPlaneState extends State<PaperPlane> with TickerProviderStateMixin {
  /// 0 is a flat sheet, 1 a plane.
  late final AnimationController _fold = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  late final AnimationController _flight = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );
  Offset _pull = Offset.zero;
  Path? _way;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_fold.value > 0 || _fold.isAnimating) return;
    if (context.calm) {
      _fold.value = 1;
    } else {
      Future<void>.delayed(const Duration(milliseconds: 500), () {
        if (mounted) _fold.forward();
      });
    }
  }

  @override
  void dispose() {
    _fold.dispose();
    _flight.dispose();
    super.dispose();
  }

  /// Sends the plane to the guest, and calls [PaperPlane.onLanded] when it is
  /// there. Does nothing while it is in the air.
  Future<void> fly() async {
    if (_way != null) return;
    _fold.value = 1;
    Buzz.tap(context);
    if (!context.calm) {
      setState(() => _way = _course(widget.from + _pull));
      await _flight.forward().orCancel.catchError((_) {});
      if (!mounted) return;
    }
    Buzz.thud(context);
    widget.onLanded();
  }

  /// The way it flies: up, once around, and down to the guest.
  Path _course(Offset from) {
    final to = widget.to;
    final wide = to.dx - from.dx;
    final top = widget.peak + 18;
    final r = math.min(26.0, wide * .14);
    final loop = Offset(from.dx + wide * .46, top + r);
    return Path()
      ..moveTo(from.dx, from.dy)
      ..cubicTo(
        from.dx + wide * .2,
        from.dy - 4,
        loop.dx - r * 2.2,
        loop.dy + r,
        loop.dx,
        loop.dy + r,
      )
      ..arcTo(Rect.fromCircle(center: loop, radius: r), math.pi / 2, -math.pi * 1.98, false)
      ..cubicTo(loop.dx + wide * .2, loop.dy + r, to.dx - wide * .16, to.dy - 40, to.dx, to.dy);
  }

  void _release(DragEndDetails d) {
    final v = d.velocity.pixelsPerSecond.dx;
    _pull.dx > 46 || v > 260 ? fly() : setState(() => _pull = Offset.zero);
  }

  @override
  Widget build(BuildContext context) {
    final time = Ambient.of(context);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(
              painter: _PlanePainter(
                widget.from + _pull,
                _way,
                _course(widget.from),
                _fold,
                _flight,
                time,
                Listenable.merge([_fold, _flight, time]),
              ),
            ),
          ),
        ),
        if (_way == null)
          Positioned(
            left: widget.from.dx + _pull.dx - 48,
            top: widget.from.dy + _pull.dy - 48,
            width: 96,
            height: 84,
            child: Semantics(
              button: true,
              label: 'Throw the pass to the guest',
              onTap: fly,
              excludeSemantics: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: fly,
                onHorizontalDragStart: (_) => Buzz.tick(context),
                onHorizontalDragUpdate: (d) => setState(
                  () => _pull = Offset(
                    (_pull.dx + d.delta.dx).clamp(-34, 90),
                    (_pull.dy + d.delta.dy).clamp(-60, 14),
                  ),
                ),
                onHorizontalDragEnd: _release,
                onHorizontalDragCancel: () => setState(() => _pull = Offset.zero),
              ),
            ),
          ),
      ],
    );
  }
}

class _PlanePainter extends CustomPainter {
  _PlanePainter(
    this.rest,
    this.way,
    this.hint,
    this.fold,
    this.flight,
    this.time,
    Listenable repaint,
  ) : super(repaint: repaint);
  final Offset rest;
  final Path? way;
  final Path hint;
  final Animation<double> fold;
  final Animation<double> flight;
  final ValueNotifier<double> time;

  @override
  void paint(Canvas canvas, Size size) {
    var at = rest;
    var turn = -.32;
    var scale = 1.0;
    if (way case final way?) {
      final m = way.computeMetrics().first;
      final k = Curves.easeInOutSine.transform(flight.value);
      final tangent = m.getTangentForOffset(m.length * k)!;
      at = tangent.position;
      turn = -tangent.angle;
      scale = 1 - .55 * k;
      // The trail it leaves.
      canvas.drawPath(
        m.extractPath(m.length * math.max(0, k - .3), m.length * k),
        Paint()
          ..color = const Color(0xCCFFFFFF)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4
          ..strokeCap = StrokeCap.round,
      );
    } else {
      at += Offset(0, math.sin(time.value * 1.8) * 3 * fold.value);
      if (fold.value == 1) _dots(canvas);
    }
    if (flight.value >= 1) return;
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..rotate(turn * fold.value)
      ..scale(scale);
    _plane(canvas, Curves.easeInOut.transform(fold.value));
    canvas.restore();
  }

  /// Dots that run along the way it will take.
  void _dots(Canvas canvas) {
    final m = hint.computeMetrics().first;
    final dot = Paint();
    final run = time.value * 26 % 15;
    for (var d = 52 + run; d < m.length - 14; d += 15) {
      canvas.drawCircle(
        m.getTangentForOffset(d)!.position,
        1.9,
        dot..color = Colors.white.withValues(alpha: .85 * (1 - d / m.length * .5)),
      );
    }
  }

  /// A sheet of lilac paper folding itself. The fold line is the x axis.
  void _plane(Canvas canvas, double k) {
    Offset mix(Offset flat, Offset folded) => Offset.lerp(flat, folded, k)!;
    final nose = mix(const Offset(26, 0), const Offset(36, 2));
    final tail = mix(const Offset(-26, 0), const Offset(-24, 6));
    final far = Path()
      ..addPolygon([
        nose,
        mix(const Offset(26, -20), const Offset(30, 0)),
        mix(const Offset(-26, -20), const Offset(-30, -17)),
        tail,
      ], true);
    final near = Path()
      ..addPolygon([
        nose,
        mix(const Offset(26, 20), const Offset(32, 4)),
        mix(const Offset(-26, 20), const Offset(-33, 3)),
        mix(const Offset(-26, 0), const Offset(-20, 7)),
      ], true);
    final keel = Path()
      ..addPolygon([
        nose,
        mix(const Offset(-26, 0), const Offset(-20, 7)),
        mix(const Offset(-26, 0), const Offset(-15, 19)),
      ], true);
    final day = Paper.lilac.day;
    final edge = Paint()
      ..color = const Color(0xFFFFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeJoin = StrokeJoin.round;
    canvas
      ..drawPath(far.shift(const Offset(0, 5)), Paint()..color = const Color(0x22120C20))
      ..drawPath(far, Paint()..color = Color.lerp(day, const Color(0xFFB9A2EE), k)!)
      ..drawPath(keel, Paint()..color = Color.lerp(day, const Color(0xFF9379D6), k)!)
      ..drawPath(near, Paint()..color = Color.lerp(day, const Color(0xFFE6DBFF), k)!)
      ..drawPath(near, edge..color = Colors.white.withValues(alpha: .9 * k));
  }

  @override
  bool shouldRepaint(_PlanePainter old) => old.rest != rest || old.way != way;
}
