import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../design/hues.dart';
import '../design/type.dart';
import '../motion/motion.dart';
import 'fresh.dart';

/// A conductor's punch: a hole through the slip, with the time beside it.
class Punch extends StatefulWidget {
  const Punch({
    super.key,
    required this.label,
    required this.time,
    required this.through,
    this.newest = true,
    this.size = 26,
  });
  final String label;

  /// The time printed beside the hole. Null while there is no hole.
  final String? time;

  /// Colour of whatever is behind the paper.
  final Color through;

  /// See [Stamped.newest].
  final bool newest;
  final double size;

  @override
  State<Punch> createState() => _PunchState();
}

class _PunchState extends State<Punch> with SingleTickerProviderStateMixin, FreshMark {
  @override
  AnimationController get mark => _c;
  @override
  bool get newest => widget.time != null && widget.newest;

  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
    value: widget.time == null ? 0 : 1,
  );

  @override
  void didUpdateWidget(Punch old) {
    super.didUpdateWidget(old);
    if ((widget.time == null) == (old.time == null)) return;
    if (widget.time == null) {
      _c.value = 0;
    } else if (context.calm) {
      _c.value = 1;
    } else {
      Buzz.thud(context);
      _c.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: widget.time == null ? '${widget.label}: not yet' : '${widget.label}: ${widget.time}',
    excludeSemantics: true,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedBuilder(
          animation: _c,
          builder: (_, _) => CustomPaint(
            size: Size.square(widget.size),
            painter: _PunchPainter(_c.value, widget.through),
          ),
        ),
        const SizedBox(width: 9),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(widget.label, style: T.tiny.tint(Hues.slipInkSoft)),
              Text(
                widget.time ?? 'Not yet',
                style: T.figureSmall.tint(widget.time == null ? Hues.slipInkSoft : Hues.slipInk),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _PunchPainter extends CustomPainter {
  _PunchPainter(this.t, this.through);
  final double t;
  final Color through;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2 - 2;
    if (t < 1) {
      final dash = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = Hues.slipInk.withValues(alpha: .45 * (1 - t));
      for (var i = 0; i < 14; i++) {
        canvas.drawArc(
          Rect.fromCircle(center: c, radius: r),
          i / 14 * 2 * math.pi,
          .25,
          false,
          dash,
        );
      }
    }
    if (t == 0) return;
    final cut = Curves.easeOutBack.transform((t / .4).clamp(0, 1));
    canvas
      ..drawCircle(c, r * cut, Paint()..color = through)
      ..save()
      ..clipPath(Path()..addOval(Rect.fromCircle(center: c, radius: r * cut)))
      // The thickness of the paper, seen at the edge of the hole.
      ..drawCircle(
        c + const Offset(0, 2),
        r * cut,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = const Color(0xFF1C1030).withValues(alpha: .28)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.6),
      )
      ..restore();
    if (t < 1) {
      final f = Curves.easeIn.transform(t);
      canvas
        ..save()
        ..translate(c.dx + 9 * t, c.dy + 44 * f)
        ..rotate(t * 4)
        ..scale(1, math.cos(t * 7).abs().clamp(.2, 1))
        ..drawCircle(
          Offset.zero,
          r * .92,
          Paint()..color = const Color(0xFFFFE79A).withValues(alpha: 1 - f),
        )
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_PunchPainter old) => old.t != t || old.through != through;
}
