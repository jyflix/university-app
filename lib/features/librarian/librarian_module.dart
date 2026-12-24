import '../../core/core.dart';

final librarianModule = RoleModule(
  role: Role.librarian,
  tabs: [
    RoleTab(label: 'Desk', icon: Icons.circle_outlined, activeIcon: Icons.circle_rounded, builder: (_) => const CampusPage(title: 'Desk')),
  ],
);
