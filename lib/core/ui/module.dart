import 'package:flutter/widgets.dart';

import '../campus/link.dart';
import '../campus/people.dart';

/// One tab of a role.
class RoleTab {
  const RoleTab({required this.label, required this.icon, required this.activeIcon, required this.builder, this.badge});

  /// One short word.
  final String label;
  final IconData icon;
  final IconData activeIcon;
  final WidgetBuilder builder;

  /// A count on the tab. Use `context.watch` inside, so it stays current.
  final int Function(BuildContext context)? badge;
}

/// Everything one role adds to the app. The shell puts the shared Campus tab
/// after [tabs], so two or three are enough.
class RoleModule {
  const RoleModule({required this.role, required this.tabs, this.pageFor});
  final Role role;
  final List<RoleTab> tabs;

  /// The page this role sees for a link, or null to use the shared one.
  final Widget? Function(BuildContext context, AppLink link)? pageFor;
}
