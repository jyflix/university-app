import 'dart:math' as math;

import '../../../core/core.dart';
import 'student_page.dart';

/// A whole section on one line: everybody's face stands at their attendance,
/// and the crowd thins out towards the ones who are slipping. Slide a finger
/// along to read names, tap a face to open their page.
class AttendanceSwarm extends StatefulWidget {
  const AttendanceSwarm({super.key, required this.people, required this.rate});
  final List<Person> people;

  /// The share of classes somebody attended, from 0 to 1.
  final double Function(Person) rate;

  @override
  State<AttendanceSwarm> createState() => _AttendanceSwarmState();
}

class _AttendanceSwarmState extends State<AttendanceSwarm> {
  String? _on;

  static const _face = 30.0, _axis = 30.0, _head = 40.0;

  /// Finds a place for every face, best attendance first: across by the rate,
  /// then up until it is clear of the others. [from] is the rate at the left end.
  List<(Person, double rate, Offset)> _place(double width, double from) {
    final sorted = [...widget.people]..sort((a, b) => widget.rate(b).compareTo(widget.rate(a)));
    final out = <(Person, double, Offset)>[];
    for (final p in sorted) {
      final r = widget.rate(p);
      final x = _x(r, width, from);
      var y = 0.0;
      while (out.any((o) => (o.$3 - Offset(x, y)).distance < _face * .9)) {
        y += 2;
      }
      out.add((p, r, Offset(x, y)));
    }
    return out;
  }

  static double _x(double rate, double width, double from) =>
      _face / 2 + (width - _face) * ((rate - from) / (1 - from)).clamp(0, 1);

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final low = widget.people.map(widget.rate).reduce(math.min);
    final from = math.min(.6, (low * 20).floor() / 20);
    return LayoutBuilder(
      builder: (context, box) {
        final width = box.maxWidth;
        final all = _place(width, from);
        final tall = all.map((a) => a.$3.dy).reduce(math.max) + _face;
        final height = _head + tall + 6;
        void read(Offset at, {bool open = false}) {
          (Person, double, Offset)? best;
          var near = double.infinity;
          for (final a in all) {
            final d = (Offset(a.$3.dx, height - 6 - _face / 2 - a.$3.dy) - at).distance;
            if (d < near) (near, best) = (d, a);
          }
          if (best == null || (open && near > 34)) return;
          if (best.$1.id != _on) {
            Buzz.tick(context);
            setState(() => _on = best!.$1.id);
          }
          if (open) context.push(StudentPage(best.$1.id));
        }

        final on = all.where((a) => a.$1.id == _on).firstOrNull;
        final bar = _x(University.attendanceBar, width, from);
        return Semantics(
          label:
              '${widget.people.where((p) => widget.rate(p) < University.attendanceBar).length} of ${widget.people.length} are below 75 percent. Names are in the list below.',
          child: ExcludeSemantics(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (d) => read(d.localPosition, open: true),
              onHorizontalDragStart: (d) => read(d.localPosition),
              onHorizontalDragUpdate: (d) => read(d.localPosition),
              child: SizedBox(
                height: height + _axis,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned.fill(
                      child: CustomPaint(
                        painter: _AxisPainter(
                          bar: bar,
                          floor: height,
                          line: h.line,
                          ink: h.inkSoft,
                          wash: h.badWash,
                          ticks: [
                            for (final t in const [.6, .75, .9, 1.0])
                              if (t > from) (_x(t, width, from), '${(t * 100).round()}%', t == .75),
                          ],
                          scaler: MediaQuery.textScalerOf(context),
                        ),
                      ),
                    ),
                    for (final (i, a) in all.indexed)
                      Positioned(
                        key: ValueKey(a.$1.id),
                        left: a.$3.dx - _face / 2,
                        top: height - 6 - _face - a.$3.dy,
                        child: Appear(
                          index: i ~/ 4,
                          from: const Offset(70, -10),
                          scale: .6,
                          child: AnimatedScale(
                            scale: a.$1.id == _on ? 1.45 : 1,
                            duration: context.motion(Moves.quick),
                            child: DecoratedBox(
                              decoration: BoxDecoration(shape: BoxShape.circle, color: h.ground),
                              child: Padding(
                                padding: const EdgeInsets.all(1.2),
                                child: FaceAvatar.of(a.$1, size: _face - 2.4),
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (on != null)
                      Positioned(
                        left: 0,
                        right: 0,
                        top: 0,
                        child: Align(
                          alignment: Alignment((on.$3.dx / width * 2 - 1).clamp(-1, 1), 0),
                          child: DecoratedBox(
                            decoration: ShapeDecoration(color: h.ink, shape: const StadiumBorder()),
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(12, 5, 12, 6),
                              child: Text(
                                '${on.$1.name}, ${Fmt.percent(on.$2)}',
                                maxLines: 1,
                                style: T.label.size(13.5).tint(h.ground),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _AxisPainter extends CustomPainter {
  _AxisPainter({
    required this.bar,
    required this.floor,
    required this.line,
    required this.ink,
    required this.wash,
    required this.ticks,
    required this.scaler,
  });
  final double bar;
  final double floor;
  final Color line;
  final Color ink;
  final Color wash;
  final List<(double x, String text, bool strong)> ticks;
  final TextScaler scaler;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = wash;
    canvas.drawRRect(
      RRect.fromLTRBAndCorners(0, 36, bar, floor, topLeft: const Radius.circular(12)),
      p,
    );
    canvas.drawLine(
      Offset(0, floor),
      Offset(size.width, floor),
      p
        ..color = line
        ..strokeWidth = 1.4,
    );
    p
      ..color = ink
      ..strokeWidth = 1.6;
    for (var y = 36.0; y < floor; y += 7) {
      canvas.drawLine(Offset(bar, y), Offset(bar, math.min(floor, y + 3.6)), p);
    }
    for (final (x, text, strong) in ticks) {
      final t = TextPainter(
        text: TextSpan(
          text: strong ? '$text needed' : text,
          style: T.tiny.weight(strong ? 660 : 520).tint(ink),
        ),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout();
      t.paint(canvas, Offset((x - t.width / 2).clamp(0, size.width - t.width), floor + 7));
      t.dispose();
    }
  }

  @override
  bool shouldRepaint(_AxisPainter old) =>
      old.bar != bar || old.floor != floor || old.ink != ink || old.scaler != scaler;
}
