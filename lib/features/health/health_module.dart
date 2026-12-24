import '../../core/core.dart';

final healthModule = RoleModule(
  role: Role.health,
  tabs: [
    RoleTab(label: 'Queue', icon: Icons.circle_outlined, activeIcon: Icons.circle_rounded, builder: (_) => const CampusPage(title: 'Queue')),
  ],
);
