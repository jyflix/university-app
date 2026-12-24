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

/// Something a person can do in the app, so that a search for what they need
/// finds it.
class Deed {
  const Deed(this.title, {required this.icon, required this.go, this.words = ''});

  /// What they would say they want: `Ask for an outpass`.
  final String title;
  final IconData icon;

  /// Other words people use for it, separated by spaces.
  final String words;

  /// Does it. The context is the row that was tapped, so a form can grow out
  /// of it with `row.pushPaper(...)`.
  final void Function(BuildContext row) go;
}

/// Everything one role adds to the app. The shell puts the shared Campus tab
/// after [tabs], so two or three are enough.
class RoleModule {
  const RoleModule({required this.role, required this.tabs, this.pageFor, this.deeds = const []});
  final Role role;
  final List<RoleTab> tabs;

  /// What only this role can do, most wanted first.
  final List<Deed> deeds;

  /// The page this role sees for a link, or null to use the shared one.
  final Widget? Function(BuildContext context, AppLink link)? pageFor;
}
