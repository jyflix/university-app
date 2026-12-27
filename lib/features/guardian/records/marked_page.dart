import '../../../core/core.dart';
import '../kite/ward_day.dart';

/// One assignment of the student: whether it is handed in, and the marks once
/// the teacher has given them.
class MarkedPage extends StatelessWidget {
  const MarkedPage(this.id, {super.key});
  final String id;

  @override
  Widget build(BuildContext context) {
    final work = context.watch<WorkStore>();
    final now = context.watchNow();
    final ward = context.ward;
    final a = work.all.where((a) => a.id == id).firstOrNull;
    if (a == null) {
      return const GonePage(
        title: 'Work',
        line: 'This work is not set any more.',
        action: 'See the results',
        link: AppLink(LinkKind.result),
      );
    }
    final handed = work.submission(id, ward.id);
    final course = context.campus.timetable.course(a.code);
    final teacher = context.campus.people.byId(course.teacherId);
    final name = ward.first;
    return CampusPage(
      title: a.title,
      lead: switch (work.stateOf(a, ward.id)) {
        WorkState.open => '$name hands it in ${Fmt.dayTimeIn(a.due, now)} at the latest.',
        WorkState.late =>
          '$name is ${a.lateAt(now)}. It is still taken until ${Fmt.dayIn(a.shut, now)}.',
        WorkState.submitted =>
          'Handed in ${Fmt.dayTimeIn(handed!.at, now)}. ${teacher.styled} marks it.',
        WorkState.marked =>
          '${teacher.styled} gave $name ${handed!.score} out of ${a.points} in ${course.name}.',
        WorkState.missed => '$name did not hand it in.',
      },
      children: [
        const SizedBox(height: 6),
        AssignmentSlip(a, handed: handed),
        const SizedBox(height: 26),
        CampusButton(
          'Write to $name',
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
}
