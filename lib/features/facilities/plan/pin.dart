import 'dart:async';
import 'dart:math' as math;

import '../../../core/core.dart';
import 'glyphs.dart';
import 'plan_ink.dart';

/// A job on the plan: its shape, on a short needle stuck into the building. It
/// drops in from above, hops when it becomes yours, and gives way to a tick
/// once the job is done.
class Pin extends StatefulWidget {
  const Pin(
    this.job, {
    super.key,
    required this.ink,
    required this.drawn,
    required this.order,
    required this.flight,
    required this.scale,
    required this.picked,
    required this.onTap,
    required this.onGone,
  });
  final Job job;
  final PlanInk ink;

  /// Runs from 0 to 1 while the plan draws itself for the first time. The pins
  /// drop in towards the end, one after the other by [order].
  final Animation<double> drawn;
  final int order;

  /// The flight of the camera. While it runs, a pin waits before it moves, so
  /// that nobody misses it.
  final Animation<double> flight;
  final double scale;
  final bool picked;
  final VoidCallback onTap;

  /// Called once the job is done and the pin has left the plan.
  final VoidCallback onGone;

  @override
  State<Pin> createState() => _PinState();
}

class _PinState extends State<Pin> with TickerProviderStateMixin {
  /// The fall of a pin that is added when the plan is already drawn.
  late final _fall = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 640),
    value: widget.drawn.value < 1 || context.calm ? 1 : 0,
  );

  /// Goes to 1 when the job becomes yours. The pin hops and takes on your
  /// colour.
  late final _own = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 620),
    value: _yours ? 1 : 0,
  );

  /// The end of a finished job: the pin turns into a tick, stands for a moment,
  /// and leaves.
  late final _done = AnimationController(vsync: this, duration: const Duration(milliseconds: 1900));
  Timer? _wait;

  bool get _yours => widget.job.assigneeId == context.me.id;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _follow();
  }

  @override
  void didUpdateWidget(Pin old) {
    super.didUpdateWidget(old);
    _follow();
  }

  /// Plays what has happened to the job, as soon as the pin is on the screen.
  void _follow() {
    final own = _yours ? 1.0 : 0.0;
    if (context.calm) {
      _own.value = own;
      return;
    }
    if (_fall.value == 1 && _own.value == own && widget.job.open) return;
    if (!TickerMode.valuesOf(context).enabled || (_wait?.isActive ?? false) || _done.isAnimating) {
      return;
    }
    _wait = Timer(Duration(milliseconds: widget.flight.isAnimating ? 640 : 90), () {
      _fall.forward();
      _own.animateTo(_yours ? 1 : 0);
      if (!widget.job.open) _done.forward().whenComplete(() => mounted ? widget.onGone() : null);
    });
  }

  @override
  void dispose() {
    _wait?.cancel();
    _fall.dispose();
    _own.dispose();
    _done.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final job = widget.job, ink = widget.ink;
    final urgent = job.urgent && job.open;
    final time = urgent && !context.calm ? Ambient.of(context) : null;
    final other = job.assigneeId == null || _yours ? ink.line : ink.soft;
    return AnimatedBuilder(
      animation: Listenable.merge([_fall, _own, _done]),
      builder: (context, _) {
        final fell =
            _fall.value * ((widget.drawn.value - .72 - widget.order * .015) / .2).clamp(0.0, 1.0);
        final own = _own.value, hop = math.sin(own * math.pi);
        // The pin turns on its needle, rests, and rises.
        final turn = Curves.easeInOut.transform(((_done.value - .2) / .2).clamp(0, 1));
        final up = Curves.easeIn.transform(((_done.value - .78) / .22).clamp(0, 1));
        return Transform.translate(
          offset: Offset(0, -46 * (1 - Curves.bounceOut.transform(fell)) - 13 * hop - 26 * up),
          child: Opacity(
            opacity: math.min(1, fell * 3) * (1 - up),
            child: Press(
              onTap: job.open ? widget.onTap : null,
              give: .86,
              selected: widget.picked,
              label:
                  '${job.title}, ${job.place}${!job.open ? ', done' : '${job.urgent ? ', urgent' : ''}${_yours ? ', yours' : ''}'}',
              child: Transform.scale(
                scale: widget.scale * (1 + .16 * hop),
                alignment: const Alignment(0, .73),
                child: CustomPaint(
                  size: const Size.square(44),
                  painter: _PinPainter(
                    job.kind,
                    ink,
                    Color.lerp(other, ink.mark, Curves.easeInOut.transform(own))!,
                    turn: turn,
                    urgent: urgent,
                    picked: widget.picked,
                    time: time,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _PinPainter extends CustomPainter {
  _PinPainter(
    this.kind,
    this.ink,
    this.color, {
    required this.turn,
    required this.urgent,
    required this.picked,
    required this.time,
  }) : super(repaint: time);
  final JobKind kind;
  final PlanInk ink;
  final Color color;

  /// How far the pin has turned, 0 to 1. From .5 on it shows its other side, a
  /// tick.
  final double turn;
  final bool urgent, picked;
  final ValueNotifier<double>? time;

  @override
  void paint(Canvas canvas, Size size) {
    const foot = Offset(22, 38);
    final wave = ((time?.value ?? .35) * .8) % 1;
    if (urgent) {
      for (final w in [wave, (wave + .5) % 1]) {
        canvas.drawOval(
          Rect.fromCenter(center: foot, width: 12 + w * 34, height: 5 + w * 15),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.4
            ..color = const Color(0xFFFF8A6B).withValues(alpha: 1 - w),
        );
      }
    }
    final needle = Paint()
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..color = color;
    canvas
      ..drawLine(const Offset(22, 26), foot, needle)
      ..drawCircle(foot, 2.6, Paint()..color = color);
    final hop = urgent ? math.max(0.0, math.sin(wave * math.pi * 2)) * 2.4 : 0.0;
    final head = Offset(22, 16 - hop), tall = picked ? 31.0 : 26.0;
    canvas
      ..save()
      ..translate(head.dx, 0)
      ..scale(math.max(.04, math.cos(turn * math.pi).abs()), 1)
      ..translate(-head.dx, 0);
    turn < .5
        ? paintJobShape(canvas, head, tall, kind, color: color, halo: ink.shade)
        : _tick(canvas, head, tall / 24);
    canvas.restore();
    if (urgent) {
      final c = Offset(34, 6 - hop);
      canvas
        ..drawCircle(c, 7.4, Paint()..color = ink.shade)
        ..drawCircle(c, 6, Paint()..color = const Color(0xFFFF8A6B))
        ..drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: c - const Offset(0, 1.2), width: 2, height: 5),
            const Radius.circular(1),
          ),
          Paint()..color = Hues.slipInk,
        )
        ..drawCircle(c + const Offset(0, 3), 1.1, Paint()..color = Hues.slipInk);
    }
  }

  void _tick(Canvas canvas, Offset at, double k) {
    final path = Path()
      ..moveTo(at.dx - 7.6 * k, at.dy + .4 * k)
      ..lineTo(at.dx - 2.4 * k, at.dy + 5.8 * k)
      ..lineTo(at.dx + 7.8 * k, at.dy - 6 * k);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas
      ..drawPath(
        path,
        p
          ..strokeWidth = 9 * k
          ..color = ink.shade,
      )
      ..drawPath(
        path,
        p
          ..strokeWidth = 4.4 * k
          ..color = color,
      );
  }

  @override
  bool shouldRepaint(_PinPainter old) =>
      old.kind != kind ||
      old.color != color ||
      old.turn != turn ||
      old.picked != picked ||
      old.urgent != urgent ||
      old.ink != ink ||
      old.time != time;
}
