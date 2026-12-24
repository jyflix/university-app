import '../../core/core.dart';
import 'ask/ask_page.dart';
import 'ask/poll_page.dart';
import 'marking/marking_tab.dart';
import 'marking/work_page.dart';
import 'people/class_tab.dart';
import 'register/register_page.dart';
import 'today/today_page.dart';

final teacherModule = RoleModule(
  role: Role.teacher,
  tabs: [
    RoleTab(label: 'Today', icon: Icons.co_present_outlined, activeIcon: Icons.co_present_rounded, builder: (_) => const TeacherToday(), badge: (context) => context.watch<AttendanceStore>().openRegisters(context.me.id).length),
    RoleTab(label: 'Class', icon: Icons.groups_outlined, activeIcon: Icons.groups_rounded, builder: (_) => const ClassTab()),
    RoleTab(label: 'Marking', icon: Icons.edit_note_outlined, activeIcon: Icons.edit_note_rounded, builder: (_) => const MarkingTab(), badge: _toMark),
  ],
  pageFor: (context, link) => switch (link) {
    AppLink(kind: LinkKind.register, :final id?) => context.campus.timetable.sessionById(id) == null ? null : RegisterPage(id),
    AppLink(kind: LinkKind.register) => _registerNow(context),
    AppLink(kind: LinkKind.work, :final id?) => WorkPage(id),
    AppLink(kind: LinkKind.work) => const MarkingTab(),
    AppLink(kind: LinkKind.poll, :final id?) => PollPage(id),
    AppLink(kind: LinkKind.poll) => const AskPage(),
    _ => null,
  },
);

int _toMark(BuildContext context) {
  final work = context.watch<WorkStore>();
  return work.byTeacher(context.me.id).fold(0, (sum, a) => sum + work.unmarked(a.id).length);
}

/// Without an id: the class that is on, or the next one.
Widget? _registerNow(BuildContext context) {
  final s = context.campus.timetable.teacherNowOrNext(context.me.id, context.campus.clock.now);
  return s == null ? null : RegisterPage(s.id);
}
