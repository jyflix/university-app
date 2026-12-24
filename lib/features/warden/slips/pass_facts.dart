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
    final codes = who.section == null ? const <String>{} : {for (var d = 0; d < 7; d++) for (final s in c.timetable.sectionDay(who.section!, pass.leaveAt.add(Duration(days: d)))) s.course.code};
    final exams = [for (final e in c.exams.exams) if (codes.contains(e.code) && e.start.isBefore(pass.backBy) && e.start.add(Duration(minutes: e.minutes)).isAfter(pass.leaveAt)) e];
    final nights = dateOnly(pass.backBy).difference(dateOnly(pass.leaveAt)).inDays;
    return Column(children: [
      FactLine('Trips before', record.line, warn: record.late > 0 ? h.warn : null),
      FactLine('Nights away', nights == 0 ? 'None, back the same day' : '$nights'),
      FactLine('Classes missed', missed.isEmpty ? 'None' : (missed.length == 1 ? missed.first.course.name : '${missed.length}, ${missed.first.course.name} first')),
      FactLine('Tests in that time', exams.isEmpty ? 'None' : '${exams.length}, ${exams.first.code} ${Fmt.onDay(exams.first.start, context.watchNow())}', warn: exams.isEmpty ? null : h.bad),
      FactLine('Attendance', '${Fmt.percent(share)}${low ? ', ${Fmt.percent(University.attendanceBar)} needed' : ''}', warn: low ? h.warn : null, rule: false),
    ]);
  }

  List<ClassSession> _missed(Campus c, Person who) => [
        if (who.section case final section?)
          for (var d = dateOnly(pass.leaveAt); !d.isAfter(pass.backBy); d = DateTime(d.year, d.month, d.day + 1))
            for (final s in c.timetable.sectionDay(section, d))
              if (!s.cancelled && s.end.isAfter(pass.leaveAt) && s.start.isBefore(pass.backBy)) s,
      ];
}

/// One fact: what it is on the left, what it says on the right.
class FactLine extends StatelessWidget {
  const FactLine(this.label, this.value, {super.key, this.warn, this.rule = true});
  final String label;
  final String value;
  final Color? warn;
  final bool rule;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(border: rule ? Border(bottom: BorderSide(color: context.hues.line)) : null),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(flex: 4, child: Text(label, style: T.body.tint(context.hues.inkSoft))),
            const SizedBox(width: 12),
            Expanded(flex: 6, child: Text(value, textAlign: TextAlign.end, style: T.body.weight(600).tint(warn ?? context.hues.ink))),
          ]),
        ),
      );
}

/// Everyone the slip goes through. Residents without a guardian on file have
/// one pair of hands fewer.
Hands passHands(BuildContext context, Outpass p) {
  final people = context.campus.people;
  final who = people.byId(p.studentId);
  final guardian = people.find(who.guardianId);
  final no = p.status == PassStatus.declined ? p.declinedBy : null;
  return Hands([
    Hand(who, 'Asked', p.requestedAt),
    if (guardian != null) Hand(guardian, no == Role.guardian ? 'Declined' : (p.consentAt == null ? 'Signs' : 'Signed'), p.consentAt, stopped: no == Role.guardian),
    Hand(people.persona(Role.warden), no == Role.warden ? 'Declined' : (p.approvedAt == null ? 'Stamps' : 'Stamped'), p.approvedAt, stopped: no == Role.warden),
    Hand(people.persona(Role.security), p.outAt == null ? 'Opens the gate' : 'Opened the gate', p.outAt),
  ]);
}
