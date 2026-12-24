import '../../core/core.dart';

/// The last tab of every role: things that belong to everybody.
final campusTab = RoleTab(
  label: 'Campus',
  icon: Icons.park_outlined,
  activeIcon: Icons.park_rounded,
  builder: (_) => const CampusPage(title: 'Campus'),
);

/// The page every role sees for [link], unless its module has its own.
Widget? sharedPage(BuildContext context, AppLink link) => null;
