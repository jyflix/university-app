import '../../../core/core.dart';
import '../kite/kite_paint.dart';
import '../kite/ward_day.dart';
import 'kite_chart.dart';

/// The page of one class: whether the student was there, and what that means
/// for the exam.
class MissedPage extends StatelessWidget {
  const MissedPage(this.sessionId, {super.key});
  final String sessionId;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final now = context.watchNow();
    final ward = context.ward;
    final table = context.watch<TimetableStore>();
    final attendance = context.watch<AttendanceStore>();
    final s = table.sessionById(sessionId);
    if (s == null) return const AttendancePage();
    final mark = attendance.markOf(ward.id, s);
    final phase = s.phase(now);
    final teacher = context.campus.people.byId(s.teacherId);
    final tally = attendance.tallies(ward.id)[s.course.code];
    final next = _next(table, ward.section!, s, now);
    final name = ward.first;
    final (title, state, ink) = switch (mark) {
      _ when s.cancelled => ('This class was cancelled', MarkState.off, 'Cancelled'),
      Mark.absent => ('$name missed this class', MarkState.missed, 'Absent'),
      Mark.late => ('$name came late', MarkState.late, 'Late'),
      Mark.present => ('$name was there', MarkState.good, 'Present'),
      Mark.excused => ('$name was excused', MarkState.plain, 'Excused'),
      null => switch (phase) {
        SessionPhase.before => ('Still to come', MarkState.ahead, 'Not yet'),
        SessionPhase.live => ('On right now', MarkState.now, 'Not marked yet'),
        _ => ('Not marked yet', MarkState.plain, 'Not marked yet'),
      },
    };
    return CampusPage(
      title: title,
      children: [
        const SizedBox(height: 8),
        Slip(
          paper: Paper.buff,
          top: SlipEdge.cut,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: SlipHead(title: s.course.name, issuer: 'Register, ${s.slot.section}'),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                    child: Transform.rotate(
                      angle: -.14,
                      child: CustomPaint(
                        size: const Size(40, 30),
                        painter: _BowPainter(state, Hues.toneSolid(s.course.tone)),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SlipField(
                'When',
                '${Fmt.date(s.date)}, ${Fmt.timeShort(s.start)} to ${Fmt.time(s.end)}',
              ),
              const SizedBox(height: 8),
              SlipField('Where', '${s.room}, ${teacher.styled}'),
              const SizedBox(height: 8),
              Text('Mark', style: T.tiny.tint(Hues.slipInkSoft)),
              const SizedBox(height: 2),
              Text(
                ink,
                style: T.lead.size(18).tint(mark == Mark.absent ? Hues.stampRed : Hues.slipInk),
              ),
            ],
          ),
        ),
        if (attendance.registerFor(s).queries[ward.id] case final query?)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Text(switch (query.changed) {
              null => '$name says they were there. ${teacher.styled} looks at the register again.',
              true => '$name said they were there, and ${teacher.styled} changed the mark.',
              false => '$name says they were there. ${teacher.styled} looked again, and it stays.',
            }, style: T.body.size(16.5)),
          ),
        if (tally != null) ...[
          const SectionHead('What it means'),
          MeterBar(
            tally.rate,
            color: tally.rate < University.attendanceBar ? h.bad : h.bloom,
            goal: University.attendanceBar,
            goalLabel: '${Fmt.percent(University.attendanceBar)} needed',
            label: '${s.course.name} attendance',
          ),
          const SizedBox(height: 12),
          Text(
            '${Fmt.percent(tally.rate)} in ${s.course.name}. ${standing(tally, name)}',
            style: T.body.size(16.5),
          ),
        ] else ...[
          const SizedBox(height: 20),
          Text('This course does not count towards sitting an exam.', style: T.body.size(16.5)),
        ],
        if (next != null) ...[
          const SectionHead('Next one'),
          Text('${Fmt.dayTime(next.start, now)}, ${next.room}.', style: T.body.size(16.5)),
        ],
        const SizedBox(height: 24),
        CampusButton(
          'Write to $name',
          tone: mark == Mark.absent || mark == Mark.late ? Tone.bloom : Tone.quiet,
          icon: Icons.chat_bubble_rounded,
          onTap: () => context.writeTo(ward),
        ),
        const SizedBox(height: 10),
        CampusButton(
          'Write to ${teacher.styled}',
          tone: Tone.quiet,
          onTap: () => context.writeTo(teacher),
        ),
      ],
    );
  }

  static ClassSession? _next(TimetableStore table, String section, ClassSession s, DateTime now) {
    final from = dateOnly(now);
    for (var i = 0; i < 8; i++) {
      for (final x in table.sectionDay(section, DateTime(from.year, from.month, from.day + i))) {
        if (x.course.code == s.course.code &&
            x.id != s.id &&
            !x.cancelled &&
            x.start.isAfter(now) &&
            x.start.isAfter(s.start)) {
          return x;
        }
      }
    }
    return null;
  }
}

class _BowPainter extends CustomPainter {
  _BowPainter(this.state, this.color);
  final MarkState state;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(size.width / 2, size.height / 2);
    paintBow(canvas, size.width * .5, color, state);
  }

  @override
  bool shouldRepaint(_BowPainter old) => old.state != state || old.color != color;
}

/// Attendance over the semester: a chart of all courses, then every day, then
/// each course with what it means for the exam.
class AttendancePage extends StatelessWidget {
  const AttendancePage({super.key});

  @override
  Widget build(BuildContext context) {
    final ward = context.ward;
    final store = context.watch<AttendanceStore>();
    final now = context.watchNow();
    final tallies = store.tallies(ward.id);
    final held = tallies.values.fold(0, (s, t) => s + t.held),
        came = tallies.values.fold(0, (s, t) => s + t.present);
    return CampusPage(
      title: 'Attendance',
      lead:
          '${ward.first} came to $came of $held classes this semester, ${Fmt.percent(store.overall(ward.id))}.',
      children: [
        KiteChart(ward.id),
        const SectionHead('Day by day'),
        DayGrid(
          values: store.dayLog(ward.id),
          end: now,
          name: 'Days attended',
          legend: const ('Missed', 'All classes'),
        ),
        const SectionHead('Courses'),
        for (final e in tallies.entries) _Course(context.campus.timetable.course(e.key), e.value),
      ],
    );
  }
}

class _Course extends StatelessWidget {
  const _Course(this.course, this.tally);
  final Course course;
  final Tally tally;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final low = tally.rate < University.attendanceBar;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(child: Text(course.name, style: T.lead)),
              const SizedBox(width: 12),
              Text(
                Fmt.percent(tally.rate),
                style: T.figureSmall.size(17).tint(low ? h.bad : h.ink),
              ),
            ],
          ),
          const SizedBox(height: 5),
          MeterBar(
            tally.rate,
            color: low ? h.bad : h.bloom,
            goal: University.attendanceBar,
            label: course.name,
          ),
          const SizedBox(height: 5),
          Text(standing(tally, context.ward.first), style: T.small.tint(low ? h.bad : h.inkSoft)),
        ],
      ),
    );
  }
}
