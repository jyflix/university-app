import 'dart:math' as math;

import 'package:flutter/physics.dart';

import '../../../core/core.dart';

/// A ruler that slides under a red needle, one notch per mark. It keeps
/// rolling when you flick it and always stops on a whole number.
class ScoreDial extends StatefulWidget {
  const ScoreDial({super.key, required this.value, required this.max, required this.onChanged});

  /// Null until a score was set.
  final int? value;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  State<ScoreDial> createState() => _ScoreDialState();
}

class _ScoreDialState extends State<ScoreDial> with SingleTickerProviderStateMixin {
  late final _c = AnimationController.unbounded(
    vsync: this,
    value: (widget.value ?? widget.max * .5).toDouble(),
  )..addListener(_tell);
  bool _held = false;

  /// True while a button turns the ruler. The new score is reported already, so
  /// the notches on the way are not.
  bool _stepping = false;

  static const _gap = 24.0;

  @override
  void didUpdateWidget(ScoreDial old) {
    super.didUpdateWidget(old);
    if (widget.max != old.max || (widget.value == null && old.value != null)) {
      _c.value = (widget.value ?? widget.max * .5).toDouble();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  int get _at => _c.value.round().clamp(0, widget.max);

  void _tell() {
    if (_stepping || (!_held && !_c.isAnimating) || _at == widget.value) return;
    Buzz.tick(context);
    widget.onChanged(_at);
  }

  void _drag(double dx) {
    var next = _c.value - dx / _gap;
    // Past the ends it gives, but only a little.
    if (next < 0 || next > widget.max) next = _c.value - dx / _gap * .3;
    _c.value = next;
  }

  void _settle(double speed) {
    _held = false;
    final v = -speed / _gap;
    final goal = (_c.value + v * .2).round().clamp(0, widget.max).toDouble();
    if (goal.round() == _at) widget.onChanged(_at);
    if (context.calm) {
      _c.value = goal;
      widget.onChanged(goal.round());
      return;
    }
    _c
        .animateWith(
          SpringSimulation(
            const SpringDescription(mass: 1, stiffness: 120, damping: 20),
            _c.value,
            goal,
            v,
            tolerance: const Tolerance(distance: .004, velocity: .02),
          ),
        )
        .whenCompleteOrCancel(() {
          if (mounted && !_held && _c.status == AnimationStatus.completed) widget.onChanged(_at);
        });
  }

  void _step(int by) {
    final goal = ((widget.value ?? _at) + by).clamp(0, widget.max);
    Buzz.tick(context);
    widget.onChanged(goal);
    _stepping = true;
    context.calm
        ? _c.value = goal.toDouble()
        : _c.animateTo(goal.toDouble(), duration: Moves.quick, curve: Moves.ease);
  }

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    return Row(
      children: [
        RoundButton(Icons.remove_rounded, label: 'One mark less', onTap: () => _step(-1)),
        const SizedBox(width: 6),
        Expanded(
          child: Semantics(
            slider: true,
            label: 'Score out of ${widget.max}',
            value: '${widget.value ?? 'not set'}',
            increasedValue: '${math.min(widget.max, _at + 1)}',
            decreasedValue: '${math.max(0, _at - 1)}',
            onIncrease: () => _step(1),
            onDecrease: () => _step(-1),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (d) {
                final middle = (context.size!.width) / 2;
                final to = _c.value + (d.localPosition.dx + 50 - middle) / _gap;
                _step(to.round().clamp(0, widget.max) - (widget.value ?? _at));
              },
              onHorizontalDragStart: (_) {
                _c.stop();
                _stepping = false;
                _held = true;
              },
              onHorizontalDragUpdate: (d) => _drag(d.primaryDelta!),
              onHorizontalDragEnd: (d) => _settle(d.primaryVelocity ?? 0),
              onHorizontalDragCancel: () => _settle(0),
              child: RepaintBoundary(
                child: CustomPaint(
                  size: Size(
                    double.infinity,
                    62 * MediaQuery.textScalerOf(context).scale(10).clamp(10, 12) / 10,
                  ),
                  painter: _RulerPainter(
                    _c,
                    widget.max,
                    wood: h.dark ? const Color(0xFF6B4B45) : const Color(0xFFF3CE98),
                    red: Hues.stampRed,
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 6),
        RoundButton(Icons.add_rounded, label: 'One mark more', onTap: () => _step(1)),
      ],
    );
  }
}

class _RulerPainter extends CustomPainter {
  _RulerPainter(this.at, this.max, {required this.wood, required this.red}) : super(repaint: at);
  final Animation<double> at;
  final int max;
  final Color wood;
  final Color red;

  @override
  void paint(Canvas canvas, Size size) {
    final mid = size.width / 2;
    final h = size.height;
    final body = RRect.fromLTRBR(0, 6, size.width, h, const Radius.circular(10));
    final p = Paint()..color = wood;
    canvas
      ..drawRRect(body, p)
      ..save()
      ..clipRRect(body);
    final mark = Hues.on(wood);
    for (
      var i = math.max(0, (at.value - mid / 24).floor());
      i <= math.min(max, (at.value + mid / 24).ceil());
      i++
    ) {
      final x = mid + (i - at.value) * 24;
      final far = ((x - mid).abs() / mid).clamp(0.0, 1.0);
      final big = i % 5 == 0;
      canvas.drawLine(
        Offset(x, 6),
        Offset(x, big ? 24 : 17),
        p
          ..color = mark.withValues(alpha: (1 - far * .7) * (big ? .9 : .55))
          ..strokeWidth = big ? 2.2 : 1.5,
      );
      if (big) {
        final t = TextPainter(
          text: TextSpan(
            text: '$i',
            style: T.figureSmall.size(17).tint(mark.withValues(alpha: 1 - far * .6)),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        t.paint(canvas, Offset(x - t.width / 2, h - t.height - 8));
        t.dispose();
      }
    }
    canvas.restore();
    // The needle.
    p.color = red;
    canvas
      ..drawPath(
        Path()
          ..moveTo(mid - 8, 0)
          ..lineTo(mid + 8, 0)
          ..lineTo(mid + 8, 5)
          ..lineTo(mid, 15)
          ..lineTo(mid - 8, 5)
          ..close(),
        p,
      )
      ..drawLine(Offset(mid, 12), Offset(mid, 30), p..strokeWidth = 2.4);
  }

  @override
  bool shouldRepaint(_RulerPainter old) => old.max != max || old.wood != wood;
}
