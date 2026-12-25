import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';

import '../design/theme.dart';
import '../design/type.dart';
import '../motion/motion.dart';

/// A thin progress bar. [goal] draws a named mark across it.
class MeterBar extends StatelessWidget {
  const MeterBar(this.value, {super.key, this.color, this.goal, this.goalLabel, this.thick = 9, this.label});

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
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: value.clamp(0, 1)),
            duration: context.motion(const Duration(milliseconds: 900)),
            curve: Moves.inOut,
            builder: (_, v, _) => CustomPaint(
              size: Size(double.infinity, goal == null ? thick : thick + 8),
              painter: _MeterPainter(v, ink, Color.alphaBlend(ink.withValues(alpha: .18), h.paper), goal, h.ink, thick),
            ),
          ),
          if (goal != null && goalLabel != null)
            Align(
              alignment: Alignment((goal! * 2 - 1).clamp(-1, 1), 0),
              child: Padding(padding: const EdgeInsets.only(top: 3), child: Text(goalLabel!, style: T.tiny.tint(h.inkSoft))),
            ),
        ]),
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
        ..drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(0, top, math.max(thick, size.width * v), thick), r), Paint()..color = color)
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
            ..strokeCap = StrokeCap.round);
    }
  }

  @override
  bool shouldRepaint(_MeterPainter old) => old.v != v || old.color != color || old.goal != goal || old.ink != ink;
}

/// A ring that fills clockwise, with anything in the middle.
class Ring extends StatelessWidget {
  const Ring(this.value, {super.key, this.size = 72, this.stroke = 8, this.color, this.child, this.label});
  final double value;
  final double size;
  final double stroke;
  final Color? color;
  final Widget? child;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final ink = color ?? h.bloom;
    return Semantics(
      label: label,
      value: '${(value * 100).round()}%',
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: value.clamp(0, 1)),
        duration: context.motion(const Duration(milliseconds: 1000)),
        curve: Moves.inOut,
        builder: (_, v, child) => CustomPaint(
          painter: _RingPainter(v, ink, Color.alphaBlend(ink.withValues(alpha: .18), h.paper), stroke),
          child: SizedBox.square(dimension: size, child: Center(child: child)),
        ),
        child: child,
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.v, this.color, this.track, this.stroke);
  final double v;
  final Color color;
  final Color track;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Rect.fromCircle(center: size.center(Offset.zero), radius: (size.shortestSide - stroke) / 2);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawOval(r, p..color = track);
    if (v > 0) canvas.drawArc(r, -math.pi / 2, v * 2 * math.pi, false, p..color = color);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.v != v || old.color != color || old.track != track;
}

/// A column chart. Slide a finger along it to read any column; the chosen one
/// is in full colour with its value above it.
class Columns extends StatefulWidget {
  const Columns({super.key, required this.values, required this.labels, required this.format, this.height = 150, this.color, this.goal, this.goalLabel, this.initial, this.onPick, this.name = 'Chart'});
  final List<num> values;

  /// One per column. Leave some empty when there are many.
  final List<String> labels;
  final String Function(num) format;

  /// Height of the plot, without the labels.
  final double height;
  final Color? color;

  /// A dashed line across the plot with a name.
  final num? goal;
  final String? goalLabel;

  /// Column shown first. The last one when null.
  final int? initial;
  final ValueChanged<int>? onPick;

  /// What the chart shows, for screen readers.
  final String name;

  @override
  State<Columns> createState() => _ColumnsState();
}

class _ColumnsState extends State<Columns> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1000));
  late int _on = widget.initial ?? widget.values.length - 1;
  bool _begun = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_begun) return;
    _begun = true;
    context.calm ? _c.value = 1 : _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _pick(Offset at, double width) {
    final i = (at.dx / width * widget.values.length).floor().clamp(0, widget.values.length - 1);
    if (i == _on) return;
    Buzz.tick(context);
    setState(() => _on = i);
    widget.onPick?.call(i);
  }

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final on = _on.clamp(0, widget.values.length - 1);
    final scaler = MediaQuery.textScalerOf(context);
    return Semantics(
      label: '${widget.name}. ${[for (final (i, v) in widget.values.indexed) '${widget.labels[i].isEmpty ? i + 1 : widget.labels[i]}: ${widget.format(v)}'].join(', ')}',
      child: ExcludeSemantics(
        child: LayoutBuilder(
          builder: (context, box) => GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) => _pick(d.localPosition, box.maxWidth),
            onHorizontalDragUpdate: (d) => _pick(d.localPosition, box.maxWidth),
            child: AnimatedBuilder(
              animation: _c,
              builder: (_, _) => CustomPaint(
                size: Size(box.maxWidth, widget.height + scaler.scale(42)),
                painter: _ColumnsPainter(
                  values: widget.values,
                  labels: widget.labels,
                  text: widget.format(widget.values[on]),
                  on: on,
                  t: _c.value,
                  color: widget.color ?? h.bloom,
                  rest: Color.alphaBlend((widget.color ?? h.bloom).withValues(alpha: .34), h.ground),
                  ink: h.ink,
                  soft: h.inkSoft,
                  line: h.line,
                  goal: widget.goal,
                  goalLabel: widget.goalLabel,
                  scaler: scaler,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

TextPainter _words(String s, TextStyle style, TextScaler scaler) => TextPainter(text: TextSpan(text: s, style: style), textDirection: TextDirection.ltr, textScaler: scaler, maxLines: 1)..layout();

class _ColumnsPainter extends CustomPainter {
  _ColumnsPainter({required this.values, required this.labels, required this.text, required this.on, required this.t, required this.color, required this.rest, required this.ink, required this.soft, required this.line, required this.goal, required this.goalLabel, required this.scaler});
  final List<num> values;
  final List<String> labels;
  final String text;
  final int on;
  final double t;
  final Color color;
  final Color rest;
  final Color ink;
  final Color soft;
  final Color line;
  final num? goal;
  final String? goalLabel;
  final TextScaler scaler;

  @override
  void paint(Canvas canvas, Size size) {
    final top = scaler.scale(22), foot = scaler.scale(20);
    final base = size.height - foot;
    final plot = base - top;
    final most = math.max<num>(values.fold<num>(0, math.max), goal ?? 0).toDouble();
    final slot = size.width / values.length;
    final w = math.min(24.0, slot - math.max(2.0, slot * .28));
    final hair = Paint()
      ..color = line
      ..strokeWidth = 1;
    canvas.drawLine(Offset(0, base + .5), Offset(size.width, base + .5), hair);

    double tall(num v, int i) {
      final wait = values.length < 2 ? 0.0 : i / (values.length - 1) * .4;
      final grow = Moves.spring.transform(((t - wait) / .6).clamp(0, 1));
      return most == 0 ? 0.0 : v / most * plot * grow;
    }

    for (final (i, v) in values.indexed) {
      final x = slot * (i + .5);
      final hgt = v == 0 ? 0.0 : math.max(3.0, tall(v, i));
      if (hgt > 0) {
        final r = Radius.circular(math.min(4, hgt / 2));
        canvas.drawRRect(RRect.fromRectAndCorners(Rect.fromLTWH(x - w / 2, base - hgt, w, hgt), topLeft: r, topRight: r), Paint()..color = i == on ? color : rest);
      }
      if (labels[i].isNotEmpty) {
        final l = _words(labels[i], T.tiny.tint(i == on ? ink : soft).weight(i == on ? 700 : 520), scaler);
        l.paint(canvas, Offset((x - l.width / 2).clamp(0, size.width - l.width), base + 5));
      }
    }

    if (goal != null && most > 0) {
      final y = base - goal! / most * plot;
      final dash = Paint()
        ..color = soft
        ..strokeWidth = 1.5;
      for (var x = 0.0; x < size.width; x += 10) {
        canvas.drawLine(Offset(x, y), Offset(math.min(x + 6, size.width), y), dash);
      }
      if (goalLabel != null) {
        final l = _words(goalLabel!, T.tiny.tint(soft), scaler);
        l.paint(canvas, Offset(size.width - l.width, y - l.height - 1));
      }
    }

    final label = _words(text, T.figureSmall.weight(720).tint(ink), scaler);
    final x = (slot * (on + .5) - label.width / 2).clamp(0.0, math.max<double>(0, size.width - label.width));
    final y = base - tall(values[on], on) - label.height - 4;
    label.paint(canvas, Offset(x, math.max(0.0, y)));
  }

  @override
  bool shouldRepaint(_ColumnsPainter old) => old.t != t || old.on != on || old.values != values || old.color != color || old.ink != ink;
}

/// A single line over time. Slide a finger along it to read a point.
class TrendLine extends StatefulWidget {
  const TrendLine({super.key, required this.values, required this.labels, required this.format, this.height = 130, this.color, this.floor = 0, this.name = 'Trend'});
  final List<num> values;
  final List<String> labels;
  final String Function(num) format;
  final double height;
  final Color? color;

  /// Value at the bottom of the plot.
  final num floor;
  final String name;

  @override
  State<TrendLine> createState() => _TrendLineState();
}

class _TrendLineState extends State<TrendLine> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));
  int? _on;
  bool _begun = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_begun) return;
    _begun = true;
    context.calm ? _c.value = 1 : _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final scaler = MediaQuery.textScalerOf(context);
    return Semantics(
      label: '${widget.name}. ${[for (final (i, v) in widget.values.indexed) '${widget.labels[i].isEmpty ? i + 1 : widget.labels[i]}: ${widget.format(v)}'].join(', ')}',
      child: ExcludeSemantics(
        child: LayoutBuilder(builder: (context, box) {
          void pick(Offset at) {
            final i = (at.dx / box.maxWidth * (widget.values.length - 1)).round().clamp(0, widget.values.length - 1);
            if (i != _on) {
              Buzz.tick(context);
              setState(() => _on = i);
            }
          }

          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) => pick(d.localPosition),
            onHorizontalDragUpdate: (d) => pick(d.localPosition),
            child: AnimatedBuilder(
              animation: _c,
              builder: (_, _) => CustomPaint(
                size: Size(box.maxWidth, widget.height + scaler.scale(42)),
                painter: _TrendPainter(widget.values, widget.labels, widget.format, _on ?? widget.values.length - 1, Moves.inOut.transform(_c.value), widget.color ?? h.bloom, h.ground, h.ink, h.inkSoft, h.line, widget.floor, scaler),
              ),
            ),
          );
        }),
      ),
    );
  }
}

class _TrendPainter extends CustomPainter {
  _TrendPainter(this.values, this.labels, this.format, this.on, this.t, this.color, this.ground, this.ink, this.soft, this.line, this.floor, this.scaler);
  final List<num> values;
  final List<String> labels;
  final String Function(num) format;
  final int on;
  final double t;
  final Color color;
  final Color ground;
  final Color ink;
  final Color soft;
  final Color line;
  final num floor;
  final TextScaler scaler;

  @override
  void paint(Canvas canvas, Size size) {
    final top = scaler.scale(24), foot = scaler.scale(20);
    final base = size.height - foot;
    final most = values.fold<num>(floor, math.max);
    final span = most == floor ? 1 : most - floor;
    Offset at(int i) => Offset(6 + (size.width - 12) * (values.length == 1 ? .5 : i / (values.length - 1)), base - (values[i] - floor) / span * (base - top));
    canvas.drawLine(
        Offset(0, base + .5),
        Offset(size.width, base + .5),
        Paint()
          ..color = line
          ..strokeWidth = 1);
    final path = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 1; i < values.length; i++) {
      final a = at(i - 1), b = at(i);
      final mid = (a.dx + b.dx) / 2;
      path.cubicTo(mid, a.dy, mid, b.dy, b.dx, b.dy);
    }
    canvas
      ..save()
      ..clipRect(Rect.fromLTRB(0, 0, 6 + (size.width - 6) * t, size.height));
    final wash = Path.from(path)
      ..lineTo(at(values.length - 1).dx, base)
      ..lineTo(at(0).dx, base)
      ..close();
    canvas
      ..drawPath(wash, Paint()..color = color.withValues(alpha: .1))
      ..drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.4
            ..strokeJoin = StrokeJoin.round
            ..strokeCap = StrokeCap.round
            ..color = color)
      ..restore();
    // The picked point always has its name. Of the others every one is named, or
    // every second, third and so on, counted from the last.
    final words = [for (final (i, l) in labels.indexed) l.isEmpty ? null : _words(l, T.tiny.tint(i == on ? ink : soft), scaler)];
    double from(int i) => math.max(0, math.min(at(i).dx - words[i]!.width / 2, size.width - words[i]!.width));
    bool clear(int a, int b) => from(a) + words[a]!.width + 10 <= from(b);
    List<int> every(int step) => [for (var i = labels.length - 1; i >= 0; i -= step) if (words[i] != null) i];
    var step = 1;
    while (step < labels.length && every(step).indexed.any((e) => e.$1 > 0 && !clear(e.$2, every(step)[e.$1 - 1]))) {
      step++;
    }
    for (final i in {if (words[on] != null) on, ...every(step)}) {
      if (i != on && words[on] != null && !(i < on ? clear(i, on) : clear(on, i))) continue;
      words[i]!.paint(canvas, Offset(from(i), base + 5));
    }
    if (t < .98) return;
    final o = at(on);
    canvas
      ..drawLine(
          Offset(o.dx, o.dy),
          Offset(o.dx, base),
          Paint()
            ..color = line
            ..strokeWidth = 1)
      ..drawCircle(o, 7, Paint()..color = ground)
      ..drawCircle(o, 5, Paint()..color = color);
    final w = _words(format(values[on]), T.figureSmall.weight(720).tint(ink), scaler);
    w.paint(canvas, Offset((o.dx - w.width / 2).clamp(0, size.width - w.width), math.max(0, o.dy - w.height - 10)));
  }

  @override
  bool shouldRepaint(_TrendPainter old) => old.t != t || old.on != on || old.values != values || old.color != color || old.ink != ink;
}

/// One whole, split into named parts. Colours follow the part, not its size.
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
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      ExcludeSemantics(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: context.motion(const Duration(milliseconds: 900)),
          curve: Moves.inOut,
          builder: (_, t, _) => CustomPaint(size: const Size(double.infinity, 14), painter: _SplitPainter([for (final p in parts) (whole == 0 ? 0.0 : p.$2 / whole, p.$3)], t)),
        ),
      ),
      const SizedBox(height: 10),
      Wrap(spacing: 18, runSpacing: 6, children: [
        for (final p in parts)
          Row(mainAxisSize: MainAxisSize.min, children: [
            Container(width: 10, height: 10, decoration: BoxDecoration(color: p.$3, borderRadius: BorderRadius.circular(3))),
            const SizedBox(width: 7),
            Text(p.$1, style: T.small.tint(h.inkSoft)),
            const SizedBox(width: 5),
            Text(write(p.$2), style: T.figureSmall.tint(h.ink)),
          ]),
      ]),
    ]);
  }
}

class _SplitPainter extends CustomPainter {
  _SplitPainter(this.shares, this.t);
  final List<(double, Color)> shares;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRRect(RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, size.width * t, size.height), Radius.circular(size.height / 2)));
    final there = [for (final s in shares) if (s.$1 > 0) s];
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

/// Days as squares, seven to a column, darker where more happened. [values]
/// runs from the oldest day to today; null means nothing was planned.
class DayGrid extends StatelessWidget {
  const DayGrid({super.key, required this.values, required this.end, this.color, this.name = 'Days', this.legend = ('Less', 'More')});
  final List<double?> values;
  final DateTime end;
  final Color? color;
  final String name;
  final (String, String) legend;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final ink = color ?? h.bloom;
    Color step(double v) => Color.alphaBlend(ink.withValues(alpha: .16 + .84 * v), h.ground);
    return Semantics(
      label: name,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        LayoutBuilder(builder: (context, box) {
          // The grid ends on today's weekday, so rows are Monday to Sunday.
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
        }),
        const SizedBox(height: 8),
        Row(children: [
          Text(legend.$1, style: T.tiny.tint(h.inkSoft)),
          const SizedBox(width: 6),
          for (final v in const [0.0, .25, .5, .75, 1.0])
            Padding(padding: const EdgeInsets.only(right: 3), child: Container(width: 12, height: 12, decoration: BoxDecoration(color: step(v), borderRadius: BorderRadius.circular(3.5)))),
          const SizedBox(width: 3),
          Text(legend.$2, style: T.tiny.tint(h.inkSoft)),
        ]),
      ]),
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
      canvas.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(cell * .28)), Paint()..color = v == null ? none : step(v));
    }
  }

  @override
  bool shouldRepaint(_DayGridPainter old) => old.t != t || old.values != values || old.cell != cell || old.none != none;
}
