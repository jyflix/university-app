import '../../core/core.dart';

final wardenModule = RoleModule(
  role: Role.warden,
  tabs: [
    RoleTab(label: 'House', icon: Icons.circle_outlined, activeIcon: Icons.circle_rounded, builder: (_) => const CampusPage(title: 'House')),
  ],
);
