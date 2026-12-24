import '../../core/core.dart';

final facilitiesModule = RoleModule(
  role: Role.facilities,
  tabs: [
    RoleTab(label: 'Jobs', icon: Icons.circle_outlined, activeIcon: Icons.circle_rounded, builder: (_) => const CampusPage(title: 'Jobs')),
  ],
);
