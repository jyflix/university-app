import '../../../core/core.dart';
import 'class/class_page.dart';
import 'class/my_week.dart';
import 'home/study_home.dart';
import 'poll/poll_page.dart';
import 'results/grades_page.dart';
import 'results/result_page.dart';
import 'work/assignment_page.dart';
import 'work/work_list.dart';

/// The student's second tab, with attendance, work, exams and results. Its
/// content is [StudyHome].
class StudyTab extends StatelessWidget {
  const StudyTab({super.key});

  @override
  Widget build(BuildContext context) => const StudyHome();
}

/// The student's page for a [link] to a class, a piece of work, a result or a
/// poll. Null for every other kind of link.
Widget? studyPage(BuildContext context, AppLink link) => switch (link) {
  AppLink(kind: LinkKind.register, :final id?) => ClassPage(id),
  AppLink(kind: LinkKind.register) => const StudentWeek(),
  AppLink(kind: LinkKind.work, :final id?) when context.campus.work.all.any((a) => a.id == id) =>
    AssignmentPage(id),
  AppLink(kind: LinkKind.work) => const WorkPage(),
  AppLink(kind: LinkKind.result, :final id?) when ExamStore.terms.any((t) => t.id == id) =>
    ResultPage(id),
  AppLink(kind: LinkKind.result) => const GradesPage(),
  AppLink(kind: LinkKind.poll, :final id) => PollPage(id),
  _ => null,
};
