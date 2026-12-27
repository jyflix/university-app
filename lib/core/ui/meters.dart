import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';

import '../design/theme.dart';
import '../design/type.dart';
import '../motion/motion.dart';

/// A thin progress bar. [goal] draws a named mark across it.
class MeterBar extends StatelessWidget {
  const MeterBar(
    this.value, {
    super.key,
    this.color,
    this.goal,
    this.goalLabel,
    this.thick = 9,
    this.label,
  });

  /// 0 to 1.
  final double value;
  final Color? color;
  final double? goal;

  /// `75% needed`. Shown under the bar at the goal.
  final String? goalLabel;
  final double thick;

  /// Spoken description.
  final String? label;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final ink = color ?? h.bloom;
    return Semantics(
      label: label,
      value: '${(value * 100).round()}%',
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: value.clamp(0, 1)),
              duration: context.motion(const Duration(milliseconds: 900)),
              curve: Moves.inOut,
              builder: (_, v, _) => CustomPaint(
                size: Size(double.infinity, goal == null ? thick : thick + 8),
                painter: _MeterPainter(
                  v,
                  ink,
                  Color.alphaBlend(ink.withValues(alpha: .18), h.paper),
                  goal,
                  h.ink,
                  thick,
                ),
              ),
            ),
            if (goal != null && goalLabel != null)
              Align(
                alignment: Alignment((goal! * 2 - 1).clamp(-1, 1), 0),
                child: Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text(goalLabel!, style: T.tiny.tint(h.inkSoft)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _MeterPainter extends CustomPainter {
  _MeterPainter(this.v, this.color, this.track, this.goal, this.ink, this.thick);
  final double v;
  final Color color;
  final Color track;
  final double? goal;
  final Color ink;
  final double thick;

  @override
  void paint(Canvas canvas, Size size) {
    final top = (size.height - thick) / 2;
    final r = Radius.circular(thick / 2);
    final whole = RRect.fromRectAndRadius(Rect.fromLTWH(0, top, size.width, thick), r);
    canvas.drawRRect(whole, Paint()..color = track);
    if (v > 0) {
      canvas
        ..save()
        ..clipRRect(whole)
        ..drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(0, top, math.max(thick, size.width * v), thick), r),
          Paint()..color = color,
        )
        ..restore();
    }
    if (goal != null) {
      final x = size.width * goal!;
      canvas.drawLine(
        Offset(x, 0),
        Offset(x, size.height),
        Paint()
          ..color = ink
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(_MeterPainter old) =>
      old.v != v || old.color != color || old.goal != goal || old.ink != ink;
}

/// A ring that fills clockwise, with anything in the middle.
class Ring extends StatelessWidget {
  const Ring(this.value, {super.key, this.color, this.child});
  final double value;
  final Color? color;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final ink = color ?? h.bloom;
    return Semantics(
      value: '${(value * 100).round()}%',
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: value.clamp(0, 1)),
        duration: context.motion(const Duration(milliseconds: 1000)),
        curve: Moves.inOut,
        builder: (_, v, child) => CustomPaint(
          painter: _RingPainter(v, ink, Color.alphaBlend(ink.withValues(alpha: .18), h.paper)),
          child: SizedBox.square(dimension: 72, child: Center(child: child)),
        ),
        child: child,
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.v, this.color, this.track);
  final double v;
  final Color color;
  final Color track;
  static const _thick = 8.0;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: (size.shortestSide - _thick) / 2,
    );
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _thick
      ..strokeCap = StrokeCap.round;
    canvas.drawOval(r, p..color = track);
    if (v > 0) canvas.drawArc(r, -math.pi / 2, v * 2 * math.pi, false, p..color = color);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.v != v || old.color != color || old.track != track;
}

/// A bar that shows how a whole is split into named parts. Each part brings its
/// own colour.
class SplitBar extends StatelessWidget {
  const SplitBar({super.key, required this.parts, this.format});

  /// (name, amount, colour)
  final List<(String, num, Color)> parts;
  final String Function(num)? format;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final whole = parts.fold<num>(0, (s, p) => s + p.$2);
    final write = format ?? (n) => '$n';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: context.motion(const Duration(milliseconds: 900)),
            curve: Moves.inOut,
            builder: (_, t, _) => CustomPaint(
              size: const Size(double.infinity, 14),
              painter: _SplitPainter([
                for (final p in parts) (whole == 0 ? 0.0 : p.$2 / whole, p.$3),
              ], t),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 18,
          runSpacing: 6,
          children: [
            for (final p in parts)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(color: p.$3, borderRadius: BorderRadius.circular(3)),
                  ),
                  const SizedBox(width: 7),
                  Text(p.$1, style: T.small.tint(h.inkSoft)),
                  const SizedBox(width: 5),
                  Text(write(p.$2), style: T.figureSmall.tint(h.ink)),
                ],
              ),
          ],
        ),
      ],
    );
  }
}

class _SplitPainter extends CustomPainter {
  _SplitPainter(this.shares, this.t);
  final List<(double, Color)> shares;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0, 0, size.width * t, size.height),
        Radius.circular(size.height / 2),
      ),
    );
    final there = [
      for (final s in shares)
        if (s.$1 > 0) s,
    ];
    final room = size.width - 2 * (there.length - 1);
    var x = 0.0;
    for (final (share, color) in there) {
      canvas.drawRect(Rect.fromLTWH(x, 0, room * share, size.height), Paint()..color = color);
      x += room * share + 2;
    }
  }

  @override
  bool shouldRepaint(_SplitPainter old) => old.t != t || !listEquals(old.shares, shares);
}

/// Days as squares, one week to a column, in a stronger colour where more
/// happened. [values] go from 0 to 1 and run from the oldest day to [end]. Null
/// means that nothing was planned on that day.
class DayGrid extends StatelessWidget {
  const DayGrid({
    super.key,
    required this.values,
    required this.end,
    this.name = 'Days',
    this.legend = ('Less', 'More'),
  });
  final List<double?> values;
  final DateTime end;
  final String name;
  final (String, String) legend;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    Color step(double v) => Color.alphaBlend(h.bloom.withValues(alpha: .16 + .84 * v), h.ground);
    return Semantics(
      label: name,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LayoutBuilder(
            builder: (context, box) {
              // Empty squares before the first day, so that the rows are Monday to
              // Sunday.
              final lead = (7 - values.length % 7 + end.weekday) % 7;
              final weeks = ((values.length + lead) / 7).ceil();
              final cell = math.min(24.0, (box.maxWidth - (weeks - 1) * 3) / weeks);
              return TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: context.motion(const Duration(milliseconds: 1000)),
                builder: (_, t, _) => CustomPaint(
                  size: Size(cell * weeks + 3 * (weeks - 1), cell * 7 + 18),
                  painter: _DayGridPainter(values, lead, cell, t, step, h.well),
                ),
              );
            },
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Text(legend.$1, style: T.tiny.tint(h.inkSoft)),
              const SizedBox(width: 6),
              for (final v in const [0.0, .25, .5, .75, 1.0])
                Padding(
                  padding: const EdgeInsets.only(right: 3),
                  child: Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: step(v),
                      borderRadius: BorderRadius.circular(3.5),
                    ),
                  ),
                ),
              const SizedBox(width: 3),
              Text(legend.$2, style: T.tiny.tint(h.inkSoft)),
            ],
          ),
        ],
      ),
    );
  }
}

class _DayGridPainter extends CustomPainter {
  _DayGridPainter(this.values, this.lead, this.cell, this.t, this.step, this.none);
  final List<double?> values;
  final int lead;
  final double cell;
  final double t;
  final Color Function(double) step;
  final Color none;

  @override
  void paint(Canvas canvas, Size size) {
    final weeks = ((values.length + lead) / 7).ceil();
    for (final (i, v) in values.indexed) {
      final week = (i + lead) ~/ 7, day = (i + lead) % 7;
      final wait = week / weeks * .6;
      final grow = Moves.spring.transform(((t - wait) / .4).clamp(0, 1));
      if (grow <= 0) continue;
      final c = Offset(week * (cell + 3) + cell / 2, day * (cell + 3) + cell / 2);
      final r = Rect.fromCenter(center: c, width: cell * grow, height: cell * grow);
      canvas.drawRRect(
        RRect.fromRectAndRadius(r, Radius.circular(cell * .28)),
        Paint()..color = v == null ? none : step(v),
      );
    }
  }

  @override
  bool shouldRepaint(_DayGridPainter old) =>
      old.t != t || old.values != values || old.cell != cell || old.none != none;
}
