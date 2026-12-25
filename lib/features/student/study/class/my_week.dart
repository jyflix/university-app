import '../../../../core/core.dart';
import '../../../shared/week/week_page.dart';
import '../course_look.dart';

/// The student's week: what is on, and where.
class StudentWeek extends StatelessWidget {
  const StudentWeek({super.key});

  @override
  Widget build(BuildContext context) => WeekPage(
        classesOn: (table, day) => table.sectionDay(context.me.section!, day),
        words: (c) => (c.course.nick, c.room.split(' ').last),
        onTap: (c) => context.openLink(AppLink(LinkKind.register, c.id)),
      );
}
