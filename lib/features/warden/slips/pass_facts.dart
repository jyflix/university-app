import '../../../core/core.dart';
import '../rooms/pass_record.dart';

/// What helps to decide on a trip: how the earlier ones went, what it costs in
/// classes, and whether there is a test.
class PassFacts extends StatelessWidget {
  const PassFacts(this.pass, {super.key});
  final Outpass pass;

  @override
  Widget build(BuildContext context) {
    final c = context.campus, h = context.hues;
    final who = c.people.byId(pass.studentId);
    final share = c.attendance.overall(who.id);
    final low = share < University.attendanceBar;
    final record = PassRecord(c, who.id, except: pass.id);
    final missed = _missed(c, who);
    final codes = who.section == null
        ? const <String>{}
        : {
            for (var d = 0; d < 7; d++)
              for (final s in c.timetable.sectionDay(who.section!, dayPlus(pass.leaveAt, d)))
                s.course.code,
          };
    final exams = [
      for (final e in c.exams.exams)
        if (codes.contains(e.code) &&
            e.start.isBefore(pass.backBy) &&
            e.start.add(Duration(minutes: e.minutes)).isAfter(pass.leaveAt))
          e,
    ];
    final nights = daysBetween(pass.leaveAt, pass.backBy);
    return Column(
      children: [
        Fact('Trips before', record.line, valueColor: record.late > 0 ? h.warn : null, rule: true),
        Fact('Nights away', nights == 0 ? 'None, back the same day' : '$nights', rule: true),
        Fact(
          'Classes missed',
          missed.isEmpty
              ? 'None'
              : (missed.length == 1
                    ? missed.first.course.name
                    : '${missed.length}, ${missed.first.course.name} first'),
          rule: true,
        ),
        Fact(
          'Tests in that time',
          exams.isEmpty
              ? 'None'
              : '${exams.length}, ${exams.first.code} ${Fmt.onDay(exams.first.start, context.watchNow())}',
          valueColor: exams.isEmpty ? null : h.bad,
          rule: true,
        ),
        Fact(
          'Attendance',
          '${Fmt.percent(share)}${low ? ', ${Fmt.percent(University.attendanceBar)} needed' : ''}',
          valueColor: low ? h.warn : null,
        ),
      ],
    );
  }

  List<ClassSession> _missed(Campus c, Person who) => [
    if (who.section case final section?)
      for (
        var d = dateOnly(pass.leaveAt);
        !d.isAfter(pass.backBy);
        d = DateTime(d.year, d.month, d.day + 1)
      )
        for (final s in c.timetable.sectionDay(section, d))
          if (!s.cancelled && s.end.isAfter(pass.leaveAt) && s.start.isBefore(pass.backBy)) s,
  ];
}
