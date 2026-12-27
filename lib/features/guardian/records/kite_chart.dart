import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;

import '../../../core/core.dart';
import '../kite/ward_day.dart';

/// Attendance as a row of small kites, one per course, against the line that
/// decides who may sit the exam. Slide a finger along to read any of them.
class KiteChart extends StatefulWidget {
  const KiteChart(this.studentId, {super.key, this.sky = 150});
  final String studentId;

  /// The height of the chart's sky, in pixels.
  final double sky;

  @override
  State<KiteChart> createState() => _KiteChartState();
}

class _KiteChartState extends State<KiteChart> with SingleTickerProviderStateMixin {
  late final _rise = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));
  bool _begun = false;
  String? _code;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_begun) return;
    _begun = true;
    context.calm ? _rise.value = 1 : _rise.forward();
  }

  @override
  void dispose() {
    _rise.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final tallies = context.watch<AttendanceStore>().tallies(widget.studentId).entries.toList();
    if (tallies.isEmpty) return const SizedBox.shrink();
    // The chart opens on the course with the lowest attendance.
    final lowest = tallies.reduce((a, b) => a.value.rate <= b.value.rate ? a : b).key;
    final on = tallies.indexWhere((e) => e.key == (_code ?? lowest));
    final MapEntry(key: code, value: tally) = tallies[on];
    final name = context.campus.timetable.course(code).name;
    final first = context.ward.first;
    final low = tally.rate < University.attendanceBar;
    final scaler = MediaQuery.textScalerOf(context);

    void pick(Offset at, double width) {
      final code =
          tallies[((at.dx - _ChartPainter.gutter) / (width - _ChartPainter.gutter) * tallies.length)
                  .floor()
                  .clamp(0, tallies.length - 1)]
              .key;
      if (code == (_code ?? lowest)) return;
      Buzz.tick(context);
      setState(() => _code = code);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          label:
              'Attendance by course. ${[for (final e in tallies) '${context.campus.timetable.course(e.key).name}: ${Fmt.percent(e.value.rate)}'].join(', ')}. ${Fmt.percent(University.attendanceBar)} is needed.',
          child: ExcludeSemantics(
            child: LayoutBuilder(
              builder: (context, box) => GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (d) => pick(d.localPosition, box.maxWidth),
                onHorizontalDragUpdate: (d) => pick(d.localPosition, box.maxWidth),
                child: AnimatedBuilder(
                  animation: _rise,
                  builder: (_, _) => CustomPaint(
                    size: Size(box.maxWidth, widget.sky + scaler.scale(18)),
                    painter: _ChartPainter(
                      rates: [for (final e in tallies) e.value.rate],
                      on: on,
                      t: _rise.value,
                      r: widget.sky * .113,
                      hues: h,
                      scaler: scaler,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Swap(
          child: Column(
            key: ValueKey(code),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name, style: T.lead),
              const SizedBox(height: 2),
              Text(standing(tally, first), style: T.body.tint(low ? h.bad : h.inkSoft)),
            ],
          ),
        ),
      ],
    );
  }
}

/// What the tally [t] of one course means for the exam, in words. [name] is the
/// student's first name.
String standing(Tally t, String name) {
  final came = 'Came to ${t.present} of ${t.held}.';
  if (t.mustAttend > 0) {
    return '$came $name must come to the next ${Fmt.plural(t.mustAttend, 'class', 'classes')} to sit the exam.';
  }
  if (t.canMiss == 0) return '$came Missing the next one drops it below the line.';
  return '$came Room to miss ${t.canMiss} more.';
}

class _ChartPainter extends CustomPainter {
  _ChartPainter({
    required this.rates,
    required this.on,
    required this.t,
    required this.r,
    required this.hues,
    required this.scaler,
  });
  final List<double> rates;
  final int on;
  final double t;

  /// Half the height of a kite.
  final double r;
  final Hues hues;
  final TextScaler scaler;

  /// The attendance at the bottom of the chart. Anything lower is drawn there
  /// too.
  static const _floor = .5;

  /// Room on the left for the percentage the exam asks for.
  static const gutter = 40.0;

  TextPainter _text(String s, TextStyle style) => TextPainter(
    text: TextSpan(text: s, style: style),
    textDirection: TextDirection.ltr,
    textScaler: scaler,
    maxLines: 1,
  )..layout();

  @override
  void paint(Canvas canvas, Size size) {
    final top = r + scaler.scale(19), ground = size.height - 5;
    double y(double rate) =>
        ground - 14 - (ground - 14 - top) * ((rate - _floor) / (1 - _floor)).clamp(0, 1);
    final slot = (size.width - gutter) / rates.length;

    final bar = y(University.attendanceBar);
    canvas.drawRect(
      Rect.fromLTRB(gutter, bar, size.width, ground),
      Paint()..color = hues.bloomWash.withValues(alpha: .6),
    );
    final dash = Paint()
      ..color = hues.inkSoft
      ..strokeWidth = 1.5;
    for (var x = gutter; x < size.width; x += 10) {
      canvas.drawLine(Offset(x, bar), Offset(math.min(x + 6, size.width), bar), dash);
    }
    canvas.drawLine(Offset(gutter, ground), Offset(size.width, ground), Paint()..color = hues.line);

    for (final (i, rate) in rates.indexed) {
      final wait = i * .1;
      final up = Moves.spring.transform(((t - wait) / (1 - .1 * (rates.length - 1))).clamp(0, 1));
      final x = gutter + slot * (i + .5);
      final low = rate < University.attendanceBar;
      final at = Offset(x + 5, ground + (y(rate) - ground) * up);
      final picked = i == on;
      final fill = low ? hues.bad : hues.bloom;
      final sail = picked ? fill : Color.alphaBlend(fill.withValues(alpha: .42), hues.ground);
      canvas.drawPath(
        Path()
          ..moveTo(x - 9, ground)
          ..quadraticBezierTo(x - 6, (ground + at.dy) / 2 + 8, at.dx, at.dy),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = picked ? 1.8 : 1.3
          ..color = picked ? hues.ink : hues.inkFaint,
      );
      canvas
        ..save()
        ..translate(at.dx, at.dy)
        ..rotate(-.16);
      final half = r * .92;
      final p = Paint();
      canvas
        ..drawPath(
          Path()..addPolygon([
            Offset(0, r * .7),
            Offset(-r * .3, r * 1.3),
            Offset(r * .3, r * 1.3),
          ], true),
          p..color = Color.lerp(sail, hues.ink, .18)!,
        )
        ..drawPath(
          Path()
            ..addPolygon([Offset(0, -r), Offset(-half, 0), Offset(0, r), Offset(half, 0)], true),
          p..color = sail,
        )
        ..drawPath(
          Path()..addPolygon([Offset(0, -r), Offset(half, 0), Offset(0, r)], true),
          p..color = Color.lerp(sail, hues.ink, .1)!,
        )
        ..restore();
      if (picked) {
        final l = _text(Fmt.percent(rate), T.figureSmall.weight(740).tint(hues.ink));
        final o = Offset(
          (at.dx - l.width / 2).clamp(0, size.width - l.width),
          at.dy - r - l.height - 2,
        );
        // Hides the dashed line behind the figure, so it can be read.
        if (low) {
          canvas.drawRect(
            Rect.fromLTRB(o.dx - 4, bar - 1, o.dx + l.width + 4, bar + 1),
            Paint()..color = Color.alphaBlend(hues.bloomWash.withValues(alpha: .6), hues.ground),
          );
        }
        l.paint(canvas, o);
      }
    }
    final line = _text(
      Fmt.percent(University.attendanceBar),
      T.tiny.weight(640).tint(hues.inkSoft),
    );
    line.paint(canvas, Offset(0, bar - line.height / 2));
  }

  @override
  bool shouldRepaint(_ChartPainter old) =>
      old.t != t || old.on != on || old.r != r || !listEquals(old.rates, rates) || old.hues != hues;
}
