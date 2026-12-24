import '../../core/core.dart';
import 'outpass/outpass_form.dart';
import 'outpass/outpass_page.dart';
import 'today/today_page.dart';

final studentModule = RoleModule(
  role: Role.student,
  tabs: [
    RoleTab(label: 'Today', icon: Icons.wb_sunny_outlined, activeIcon: Icons.wb_sunny_rounded, builder: (_) => const TodayPage()),
  ],
  pageFor: (context, link) => switch (link) {
    AppLink(kind: LinkKind.outpass, :final id?) => OutpassPage(id),
    AppLink(kind: LinkKind.outpass) => const OutpassForm(),
    _ => null,
  },
);
