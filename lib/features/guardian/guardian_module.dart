import '../../core/core.dart';

final guardianModule = RoleModule(
  role: Role.guardian,
  tabs: [
    RoleTab(label: 'Ira', icon: Icons.circle_outlined, activeIcon: Icons.circle_rounded, builder: (_) => const CampusPage(title: 'Ira')),
  ],
);
