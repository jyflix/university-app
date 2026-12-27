import 'dart:math' as math;

import '../../../../core/core.dart';

/// A ring that is turned to choose a time in minutes. One full round is an hour.
/// [child] is shown inside the ring.
class FocusDial extends StatefulWidget {
  const FocusDial({
    super.key,
    required this.minutes,
    required this.onChanged,
    required this.color,
    required this.size,
    required this.child,
  });
  final int minutes;
  final ValueChanged<int> onChanged;
  final Color color;
  final double size;
  final Widget child;

  /// The shortest and the longest time, and the distance between two notches, in
  /// minutes.
  static const least = 5, most = 90, step = 5;

  @override
  State<FocusDial> createState() => _FocusDialState();
}

class _FocusDialState extends State<FocusDial> {
  /// The exact minutes under the finger, which can lie between two notches. Null
  /// when nobody turns the ring.
  double? _turning;
  double _grip = 0;

  double _angle(Offset at) => (at - Offset(widget.size / 2, widget.size / 2)).direction;

  void _set(double v) {
    final next = v.clamp(FocusDial.least.toDouble(), FocusDial.most.toDouble());
    final notch = (next / FocusDial.step).round() * FocusDial.step;
    if (notch != widget.minutes) {
      Buzz.tick(context);
      widget.onChanged(notch);
    }
    setState(() => _turning = next);
  }

  void _by(int notches) => widget.onChanged(
    (widget.minutes + notches * FocusDial.step).clamp(FocusDial.least, FocusDial.most),
  );

  @override
  Widget build(BuildContext context) => Semantics(
    slider: true,
    label: 'How long',
    value: '${widget.minutes} minutes',
    increasedValue: '${math.min(FocusDial.most, widget.minutes + FocusDial.step)} minutes',
    decreasedValue: '${math.max(FocusDial.least, widget.minutes - FocusDial.step)} minutes',
    onIncrease: () => _by(1),
    onDecrease: () => _by(-1),
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onPanStart: (d) {
        _grip = _angle(d.localPosition);
        setState(() => _turning = widget.minutes.toDouble());
      },
      onPanUpdate: (d) {
        final a = _angle(d.localPosition);
        var by = a - _grip;
        if (by > math.pi) by -= 2 * math.pi;
        if (by < -math.pi) by += 2 * math.pi;
        _grip = a;
        _set((_turning ?? widget.minutes) + by / (2 * math.pi) * 60);
      },
      onPanEnd: (_) => setState(() => _turning = null),
      onPanCancel: () => setState(() => _turning = null),
      onTapUp: (d) {
        // A tap on the ring picks that minute of the first round.
        final arm = (d.localPosition - Offset(widget.size / 2, widget.size / 2)).distance;
        if (arm < widget.size * .36) return;
        final m = ((_angle(d.localPosition) + math.pi / 2) % (2 * math.pi)) / (2 * math.pi) * 60;
        _set(m < 2.5 ? 60 : m);
        setState(() => _turning = null);
      },
      child: SizedBox.square(
        dimension: widget.size,
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: _turning ?? widget.minutes.toDouble()),
          duration: _turning != null ? Duration.zero : context.motion(Moves.brisk),
          curve: Moves.spring,
          builder: (context, v, child) => CustomPaint(
            painter: _DialPainter(v, widget.color, held: _turning != null),
            child: child,
          ),
          child: widget.child,
        ),
      ),
    ),
  );
}

class _DialPainter extends CustomPainter {
  _DialPainter(this.minutes, this.color, {required this.held});
  final double minutes;
  final Color color;
  final bool held;

  /// The face is light paper in both themes, so its ink never changes.
  static const _ink = Hues.slipInk;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2 - 15;
    final box = Rect.fromCircle(center: c, radius: r);
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawCircle(
        c + const Offset(0, 5),
        r + 8,
        Paint()
          ..color = const Color(0xFF1C1030).withValues(alpha: .2)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
      )
      ..drawCircle(c, r + 10, Paint()..color = const Color(0xFFFFF7EA));
    canvas.drawCircle(
      c,
      r,
      ring
        ..strokeWidth = 14
        ..color = _ink.withValues(alpha: .1),
    );
    final tick = Paint()
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..color = _ink.withValues(alpha: .5);
    for (var i = 0; i < 12; i++) {
      final a = i / 12 * 2 * math.pi;
      final d = Offset(math.sin(a), -math.cos(a));
      canvas.drawLine(c + d * (r - 15), c + d * (r - (i % 3 == 0 ? 25 : 20)), tick);
    }
    final sweep = minutes / 60 * 2 * math.pi;
    canvas.drawArc(
      box,
      -math.pi / 2,
      math.min(sweep, 2 * math.pi),
      false,
      ring
        ..strokeWidth = 14
        ..color = color,
    );
    // A second round lies on top of the first.
    if (sweep > 2 * math.pi) {
      canvas.drawArc(
        box,
        -math.pi / 2,
        sweep - 2 * math.pi,
        false,
        ring..color = Color.lerp(color, const Color(0xFF1C1030), .34)!,
      );
    }
    final knob = c + Offset(math.sin(sweep), -math.cos(sweep)) * r;
    canvas
      ..drawCircle(
        knob + const Offset(0, 3),
        15,
        Paint()
          ..color = const Color(0xFF1C1030).withValues(alpha: .3)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      )
      ..drawCircle(knob, held ? 17 : 15, Paint()..color = Colors.white)
      ..drawCircle(knob, held ? 7 : 5.5, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_DialPainter old) =>
      old.minutes != minutes || old.color != color || old.held != held;
}
