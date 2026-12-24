import '../../core/core.dart';

final accountsModule = RoleModule(
  role: Role.accounts,
  tabs: [
    RoleTab(label: 'Today', icon: Icons.circle_outlined, activeIcon: Icons.circle_rounded, builder: (_) => const CampusPage(title: 'Today')),
  ],
);
