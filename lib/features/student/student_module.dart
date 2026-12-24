import '../../core/core.dart';

final studentModule = RoleModule(role: Role.student, tabs: [
  RoleTab(label: 'Today', icon: Icons.wb_sunny_outlined, activeIcon: Icons.wb_sunny_rounded, builder: (_) => const CampusPage(title: 'Today')),
]);
