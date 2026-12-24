import '../../core/core.dart';
import 'errands/errands.dart';
import 'living/living.dart';
import 'outpass/outpass_form.dart';
import 'outpass/outpass_page.dart';
import 'study/study.dart';
import 'today/today_page.dart';

final studentModule = RoleModule(
  role: Role.student,
  tabs: [
    RoleTab(label: 'Today', icon: Icons.wb_sunny_outlined, activeIcon: Icons.wb_sunny_rounded, builder: (_) => const TodayPage()),
    RoleTab(label: 'Study', icon: Icons.menu_book_outlined, activeIcon: Icons.menu_book_rounded, builder: (_) => const StudyTab()),
    RoleTab(label: 'Living', icon: Icons.bed_outlined, activeIcon: Icons.bed_rounded, builder: (_) => const LivingTab()),
  ],
  pageFor: (context, link) => switch (link) {
    AppLink(kind: LinkKind.outpass, :final id?) => OutpassPage(id),
    AppLink(kind: LinkKind.outpass) => const OutpassForm(),
    _ => studyPage(context, link) ?? livingPage(context, link) ?? errandsPage(context, link),
  },
);
