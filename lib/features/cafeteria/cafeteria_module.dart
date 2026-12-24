import '../../core/core.dart';

final cafeteriaModule = RoleModule(
  role: Role.cafeteria,
  tabs: [
    RoleTab(label: 'Rail', icon: Icons.circle_outlined, activeIcon: Icons.circle_rounded, builder: (_) => const CampusPage(title: 'Rail')),
  ],
);
