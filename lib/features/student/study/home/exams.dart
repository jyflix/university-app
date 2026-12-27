import '../../../../core/core.dart';

/// The exams on the Study tab: the next one on a tear-off calendar, and the hall
/// ticket, which lets a student into every exam with enough attendance. Shows
/// nothing when no exam is ahead.
class ExamSection extends StatelessWidget {
  const ExamSection({super.key});

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final now = context.watchNow();
    final exams = [
      for (final e in context.watch<ExamStore>().exams)
        if (e.start.add(Duration(minutes: e.minutes)).isAfter(now)) e,
    ];
    if (exams.isEmpty) return const SizedBox.shrink();
    final table = context.campus.timetable, me = context.me;
    final marks = context.watch<AttendanceStore>();
    final sits = exams.where((e) => marks.maySit(me.id, e.code)).length;
    final next = exams.first;
    final days = daysBetween(now, next.start);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHead('Exams', top: 34),
        const SizedBox(height: 8),
        Row(
          children: [
            _Leaf(next.start),
            const SizedBox(width: 18),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    days == 0 ? 'Today' : (days == 1 ? 'Tomorrow' : 'In $days days'),
                    style: T.title.tint(days < 3 ? h.bad : h.ink),
                  ),
                  const SizedBox(height: 3),
                  Text(table.course(next.code).name, style: T.lead),
                  const SizedBox(height: 2),
                  Text(
                    '${Fmt.time(next.start)}, ${next.hall}, seat\u00A0${next.seat}',
                    style: T.small.tint(h.inkSoft),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Builder(
          builder: (slip) => Press(
            onTap: () => slip.pushPaper(const HallTicketPage(), paper: Paper.white),
            give: .98,
            child: SlipNote(
              paper: Paper.white,
              icon: Icons.badge_rounded,
              title: 'Hall ticket',
              line: sits == exams.length
                  ? 'Bring it to all ${exams.length} exams'
                  : 'It lets you into $sits of ${exams.length} exams',
              figure: me.section,
            ),
          ),
        ),
      ],
    );
  }
}

/// The hall ticket, full size, and what to do about the courses that are not
/// on it yet.
class HallTicketPage extends StatelessWidget {
  const HallTicketPage({super.key});

  @override
  Widget build(BuildContext context) {
    final marks = context.watch<AttendanceStore>(), me = context.me;
    final exams = context.watch<ExamStore>().exams;
    final short = [
      for (final e in exams)
        if (!marks.maySit(me.id, e.code)) context.campus.timetable.course(e.code),
    ];
    return CampusPage(
      title: 'Hall ticket',
      lead: short.isEmpty
          ? 'Show it at the door of the exam hall.'
          : 'It lets you into ${exams.length - short.length} of ${exams.length} exams.',
      children: [
        const SizedBox(height: 6),
        HallTicketSlip(exams, me),
        if (short.isNotEmpty) const SectionHead('Not on it yet'),
        for (final c in short)
          _Missing(c, marks.tally(me.id, c.code), context.campus.people.byId(c.teacherId)),
      ],
    );
  }
}

/// A course that is not on the ticket, and how to get it there.
class _Missing extends StatelessWidget {
  const _Missing(this.course, this.tally, this.teacher);
  final Course course;
  final Tally tally;
  final Person teacher;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 22),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(course.name, style: T.lead),
        const SizedBox(height: 3),
        Text(
          'Come to the next ${Fmt.plural(tally.mustAttend, 'class', 'classes')}, or talk to ${teacher.styled} this week.',
          style: T.body.tint(context.hues.inkSoft),
        ),
        const SizedBox(height: 14),
        CampusButton(
          'Write to ${teacher.styled}',
          icon: Icons.chat_bubble_rounded,
          tone: Tone.quiet,
          onTap: () => context.writeTo(teacher),
        ),
      ],
    ),
  );
}

/// One day of a tear-off calendar.
class _Leaf extends StatelessWidget {
  const _Leaf(this.day);
  final DateTime day;

  @override
  Widget build(BuildContext context) => MediaQuery.withNoTextScaling(
    child: SizedBox(
      width: 82,
      height: 96,
      child: CustomPaint(
        painter: _LeafPainter(context.hues.dark),
        child: Column(
          children: [
            SizedBox(
              height: 27,
              child: Center(
                child: Text(Fmt.month(day), style: T.label.size(14).tint(Colors.white)),
              ),
            ),
            Expanded(
              child: Center(child: Text('${day.day}', style: T.figureLarge.tint(Hues.slipInk))),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 9),
              child: Text(Fmt.weekday(day), style: T.tiny.width(88).tint(Hues.slipInkSoft)),
            ),
          ],
        ),
      ),
    ),
  );
}

class _LeafPainter extends CustomPainter {
  _LeafPainter(this.dark);
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    final paper = dark ? const Color(0xFFE6E1EC) : Colors.white;
    // The days after it, still on the block.
    for (final (i, c) in const [Color(0xFFCFC7DB), Color(0xFFE2DCEB)].indexed) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(r.shift(Offset(0, 6.0 - i * 3)), const Radius.circular(9)),
        Paint()..color = dark ? Color.lerp(c, const Color(0xFF1A1230), .4)! : c,
      );
    }
    canvas
      ..save()
      ..clipRRect(RRect.fromRectAndRadius(r, const Radius.circular(9)))
      ..drawRect(r, Paint()..color = paper)
      ..drawRect(Rect.fromLTWH(0, 0, size.width, 27), Paint()..color = const Color(0xFFC4301A))
      ..restore();
    for (final x in [size.width * .25, size.width * .75]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(x, 0), width: 6, height: 14),
          const Radius.circular(3),
        ),
        Paint()..color = const Color(0xFF4A415B),
      );
    }
  }

  @override
  bool shouldRepaint(_LeafPainter old) => old.dark != dark;
}
