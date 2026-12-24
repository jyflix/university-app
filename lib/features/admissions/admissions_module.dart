import '../../core/core.dart';

final admissionsModule = RoleModule(
  role: Role.admissions,
  tabs: [
    RoleTab(label: 'Garden', icon: Icons.circle_outlined, activeIcon: Icons.circle_rounded, builder: (_) => const CampusPage(title: 'Garden')),
  ],
);
