import '../../core/core.dart';

final teacherModule = RoleModule(
  role: Role.teacher,
  tabs: [
    RoleTab(label: 'Today', icon: Icons.circle_outlined, activeIcon: Icons.circle_rounded, builder: (_) => const CampusPage(title: 'Today')),
  ],
);
