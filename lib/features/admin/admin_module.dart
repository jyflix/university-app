import '../../core/core.dart';

final adminModule = RoleModule(
  role: Role.admin,
  tabs: [
    RoleTab(label: 'Pulse', icon: Icons.circle_outlined, activeIcon: Icons.circle_rounded, builder: (_) => const CampusPage(title: 'Pulse')),
  ],
);
