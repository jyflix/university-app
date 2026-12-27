import '../../../core/core.dart';
import '../../shared/week/week_page.dart';
import 'class_sheet.dart';

/// The teacher's week: which section when and where, and who stands in.
class TeacherWeek extends StatelessWidget {
  const TeacherWeek({super.key});

  @override
  Widget build(BuildContext context) => WeekPage(
    classesOn: (table, day) => table.teacherDay(context.me.id, day),
    words: (c) => (
      c.slot.section.split('-').last,
      c.teacherId == context.me.id
          ? c.room.split(' ').last
          : context.campus.people.byId(c.teacherId).first,
    ),
    onTap: (c) => showClassSheet(context, c.id),
    hint: 'Tap one to move or cancel it.',
  );
}
