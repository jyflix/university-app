import '../../core/core.dart';

final transportModule = RoleModule(
  role: Role.transport,
  tabs: [
    RoleTab(label: 'Drive', icon: Icons.circle_outlined, activeIcon: Icons.circle_rounded, builder: (_) => const CampusPage(title: 'Drive')),
  ],
);
