import '../../../core/core.dart';

/// The thread that ties the classes of a day together, beside one of them. It
/// fills as the class goes by.
class DayThread extends StatelessWidget {
  const DayThread(this.session, this.now, {super.key, required this.last});
  final ClassSession session;
  final DateTime now;

  /// Whether this is the last class of the day, where the thread ends.
  final bool last;

  @override
  Widget build(BuildContext context) {
    final h = context.hues, phase = session.phase(now);
    return SizedBox(
      width: 22,
      child: CustomPaint(
        painter: _ThreadPainter(
          session.cancelled ? h.inkFaint : h.tone(session.course.tone),
          h.line,
          session.progress(now),
          live: phase == SessionPhase.live,
          over: phase == SessionPhase.after || session.cancelled,
          last: last,
        ),
      ),
    );
  }
}

class _ThreadPainter extends CustomPainter {
  _ThreadPainter(
    this.color,
    this.rest,
    this.progress, {
    required this.live,
    required this.over,
    required this.last,
  });
  final Color color;
  final Color rest;
  final double progress;
  final bool live;
  final bool over;
  final bool last;

  @override
  void paint(Canvas canvas, Size size) {
    const y = 24.0;
    final x = size.width / 2;
    final line = Paint()
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..color = rest;
    if (!last) {
      canvas.drawLine(Offset(x, y), Offset(x, size.height + y), line);
      if (live || over) {
        canvas.drawLine(
          Offset(x, y),
          Offset(x, y + size.height * (over ? 1 : progress)),
          line..color = color.withValues(alpha: over ? .4 : 1),
        );
      }
    }
    if (live) canvas.drawCircle(Offset(x, y), 10, Paint()..color = color.withValues(alpha: .25));
    canvas.drawCircle(
      Offset(x, y),
      6,
      Paint()..color = over ? Color.lerp(rest, color, .5)! : color,
    );
  }

  @override
  bool shouldRepaint(_ThreadPainter old) =>
      old.progress != progress ||
      old.color != color ||
      old.live != live ||
      old.over != over ||
      old.last != last;
}
