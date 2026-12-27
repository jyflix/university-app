import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../design/theme.dart';
import '../design/type.dart';
import '../motion/motion.dart';

/// A column chart. Slide a finger along it to read any column; the chosen one
/// is in full colour with its value above it.
class Columns extends StatefulWidget {
  const Columns({
    super.key,
    required this.values,
    required this.labels,
    required this.format,
    this.height = 150,
    this.goal,
    this.goalLabel,
    this.initial,
    this.onPick,
    this.name = 'Chart',
  });
  final List<num> values;

  /// One per column. Leave some empty when there are many.
  final List<String> labels;
  final String Function(num) format;

  /// Height of the plot, without the labels.
  final double height;

  /// A dashed line across the plot with a name.
  final num? goal;
  final String? goalLabel;

  /// Index of the column that is chosen at first. The last one when null.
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
      label:
          '${widget.name}. ${[for (final (i, v) in widget.values.indexed) '${widget.labels[i].isEmpty ? i + 1 : widget.labels[i]}: ${widget.format(v)}'].join(', ')}',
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
                  color: h.bloom,
                  rest: Color.alphaBlend(h.bloom.withValues(alpha: .34), h.ground),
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

TextPainter _words(String s, TextStyle style, TextScaler scaler) => TextPainter(
  text: TextSpan(text: s, style: style),
  textDirection: TextDirection.ltr,
  textScaler: scaler,
  maxLines: 1,
)..layout();

class _ColumnsPainter extends CustomPainter {
  _ColumnsPainter({
    required this.values,
    required this.labels,
    required this.text,
    required this.on,
    required this.t,
    required this.color,
    required this.rest,
    required this.ink,
    required this.soft,
    required this.line,
    required this.goal,
    required this.goalLabel,
    required this.scaler,
  });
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
        canvas.drawRRect(
          RRect.fromRectAndCorners(
            Rect.fromLTWH(x - w / 2, base - hgt, w, hgt),
            topLeft: r,
            topRight: r,
          ),
          Paint()..color = i == on ? color : rest,
        );
      }
      if (labels[i].isNotEmpty) {
        final l = _words(
          labels[i],
          T.tiny.tint(i == on ? ink : soft).weight(i == on ? 700 : 520),
          scaler,
        );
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
    final x = (slot * (on + .5) - label.width / 2).clamp(
      0.0,
      math.max<double>(0, size.width - label.width),
    );
    final y = base - tall(values[on], on) - label.height - 4;
    label.paint(canvas, Offset(x, math.max(0.0, y)));
  }

  @override
  bool shouldRepaint(_ColumnsPainter old) =>
      old.t != t || old.on != on || old.values != values || old.color != color || old.ink != ink;
}

/// A single line over time. Slide a finger along it to read a point.
class TrendLine extends StatefulWidget {
  const TrendLine({
    super.key,
    required this.values,
    required this.labels,
    required this.format,
    this.height = 130,
    this.floor = 0,
    this.name = 'Trend',
  });
  final List<num> values;
  final List<String> labels;
  final String Function(num) format;
  final double height;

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
      label:
          '${widget.name}. ${[for (final (i, v) in widget.values.indexed) '${widget.labels[i].isEmpty ? i + 1 : widget.labels[i]}: ${widget.format(v)}'].join(', ')}',
      child: ExcludeSemantics(
        child: LayoutBuilder(
          builder: (context, box) {
            void pick(Offset at) {
              final i = (at.dx / box.maxWidth * (widget.values.length - 1)).round().clamp(
                0,
                widget.values.length - 1,
              );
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
                  painter: _TrendPainter(
                    widget.values,
                    widget.labels,
                    widget.format,
                    _on ?? widget.values.length - 1,
                    Moves.inOut.transform(_c.value),
                    h.bloom,
                    h.ground,
                    h.ink,
                    h.inkSoft,
                    h.line,
                    widget.floor,
                    scaler,
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _TrendPainter extends CustomPainter {
  _TrendPainter(
    this.values,
    this.labels,
    this.format,
    this.on,
    this.t,
    this.color,
    this.ground,
    this.ink,
    this.soft,
    this.line,
    this.floor,
    this.scaler,
  );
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
    Offset at(int i) => Offset(
      6 + (size.width - 12) * (values.length == 1 ? .5 : i / (values.length - 1)),
      base - (values[i] - floor) / span * (base - top),
    );
    canvas.drawLine(
      Offset(0, base + .5),
      Offset(size.width, base + .5),
      Paint()
        ..color = line
        ..strokeWidth = 1,
    );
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
          ..color = color,
      )
      ..restore();
    // The picked point always has its label. Of the others, every one has it if
    // there is room, or else every second, third and so on, counted from the
    // last.
    final words = [
      for (final (i, l) in labels.indexed)
        l.isEmpty ? null : _words(l, T.tiny.tint(i == on ? ink : soft), scaler),
    ];
    double from(int i) =>
        math.max(0, math.min(at(i).dx - words[i]!.width / 2, size.width - words[i]!.width));
    bool clear(int a, int b) => from(a) + words[a]!.width + 10 <= from(b);
    List<int> every(int step) => [
      for (var i = labels.length - 1; i >= 0; i -= step)
        if (words[i] != null) i,
    ];
    var step = 1;
    while (step < labels.length &&
        every(step).indexed.any((e) => e.$1 > 0 && !clear(e.$2, every(step)[e.$1 - 1]))) {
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
          ..strokeWidth = 1,
      )
      ..drawCircle(o, 7, Paint()..color = ground)
      ..drawCircle(o, 5, Paint()..color = color);
    final w = _words(format(values[on]), T.figureSmall.weight(720).tint(ink), scaler);
    w.paint(
      canvas,
      Offset(
        (o.dx - w.width / 2).clamp(0, size.width - w.width),
        math.max(0, o.dy - w.height - 10),
      ),
    );
  }

  @override
  bool shouldRepaint(_TrendPainter old) =>
      old.t != t || old.on != on || old.values != values || old.color != color || old.ink != ink;
}
