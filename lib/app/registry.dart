import '../core/core.dart';
import '../features/student/student_module.dart';

/// Every role and the module that draws it.
RoleModule moduleFor(Role role) => switch (role) {
      Role.student => studentModule,
      _ => _soon(role),
    };

RoleModule _soon(Role role) => RoleModule(role: role, tabs: [
      RoleTab(label: 'Home', icon: Icons.home_outlined, activeIcon: Icons.home_rounded, builder: (_) => CampusPage(title: role.label, children: [EmptyState(title: 'On its way', line: role.line)])),
    ]);
