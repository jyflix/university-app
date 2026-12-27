import '../../../core/core.dart';
import '../kite/kite_paint.dart';
import '../kite/ward_day.dart';

/// The student's day as a list: the kite's tail laid out straight, with one bow
/// for each thing, in the order of the day.
class DayLine extends StatelessWidget {
  const DayLine(this.marks, {super.key});
  final List<DayMark> marks;

  @override
  Widget build(BuildContext context) {
    if (marks.isEmpty) {
      return Text(
        'Nothing planned, nothing to report. Meals and trips would show here.',
        style: T.body.tint(context.hues.inkSoft),
      );
    }
    return GlideColumn(
      children: [
        for (final (i, m) in marks.indexed)
          Appear(
            key: ValueKey(m.id),
            index: i,
            child: _Row(
              m,
              last: i == marks.length - 1,
              tied: i + 1 < marks.length && marks[i + 1].happened,
            ),
          ),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.m, {required this.last, required this.tied});
  final DayMark m;
  final bool last;

  /// Whether the next thing in the list has happened too. Then the thread down
  /// to it is drawn in red.
  final bool tied;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final ahead = !m.happened;
    final link = m.link;
    return Press(
      onTap: link == null ? null : () => context.openLink(link),
      give: .985,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: 50,
              child: Padding(
                padding: const EdgeInsets.only(top: 14),
                child: Text(
                  Fmt.timeShort(m.at),
                  maxLines: 1,
                  style: T.figureSmall.size(17).tint(ahead ? h.inkSoft : h.ink),
                ),
              ),
            ),
            SizedBox(
              width: 34,
              child: CustomPaint(
                painter: _ThreadPainter(
                  m,
                  thread: const Color(0xFFE0482E),
                  rest: h.line,
                  last: last,
                  tied: tied,
                  dark: h.dark,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            m.title,
                            style: T.lead
                                .tint(ahead ? h.inkSoft : h.ink)
                                .copyWith(
                                  decoration: m.state == MarkState.off
                                      ? TextDecoration.lineThrough
                                      : null,
                                ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            m.line,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: T.small.tint(h.inkSoft),
                          ),
                        ],
                      ),
                    ),
                    if (_pill(m) case final pill?) ...[const SizedBox(width: 10), pill],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static Widget? _pill(DayMark m) => switch (m.state) {
    MarkState.missed => const Pill('Missed', tone: PillTone.bad, icon: Icons.close_rounded),
    MarkState.late =>
      m.kind == MarkKind.clinic
          ? const Pill('Resting', tone: PillTone.warn)
          : const Pill('Late', tone: PillTone.warn),
    MarkState.now => const Pill('Now', tone: PillTone.bloom),
    MarkState.good when m.kind == MarkKind.lesson => const Pill(
      'There',
      tone: PillTone.good,
      icon: Icons.check_rounded,
    ),
    _ => null,
  };
}

class _ThreadPainter extends CustomPainter {
  _ThreadPainter(
    this.mark, {
    required this.thread,
    required this.rest,
    required this.last,
    required this.tied,
    required this.dark,
  });
  final DayMark mark;
  final Color thread;
  final Color rest;
  final bool last;
  final bool tied;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    const y = 24.0;
    final x = size.width / 2;
    final line = Paint()
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    // The thread hangs a little loose between two bows.
    void run(double from, double to, Color color) => canvas.drawPath(
      Path()
        ..moveTo(x, from)
        ..quadraticBezierTo(x + 5, (from + to) / 2, x, to),
      line
        ..style = PaintingStyle.stroke
        ..color = color,
    );
    if (!last) run(y, size.height + y, tied ? thread : rest);
    canvas
      ..save()
      ..translate(x, y);
    paintBow(
      canvas,
      12,
      mark.color,
      mark.state,
      cloth: dark ? const Color(0xFF7C728F) : const Color(0xFFD9D0E6),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ThreadPainter old) =>
      old.mark.state != mark.state || old.tied != tied || old.last != last || old.rest != rest;
}
