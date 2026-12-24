import '../../core/core.dart';
import 'jobs/job_page.dart';
import 'jobs/jobs_page.dart';
import 'store/store_page.dart';

/// The technician: repairs all over campus, and the store of spare parts.
final facilitiesModule = RoleModule(
  role: Role.facilities,
  tabs: [
    RoleTab(
      label: 'Jobs',
      icon: Icons.architecture_outlined,
      activeIcon: Icons.architecture_rounded,
      badge: (context) => context.watch<JobStore>().assignedTo(context.me.id).where((j) => j.open).length,
      builder: (_) => const JobsPage(),
    ),
    RoleTab(label: 'Store', icon: Icons.inventory_2_outlined, activeIcon: Icons.inventory_2_rounded, builder: (_) => const StorePage()),
  ],
  pageFor: (context, link) => switch (link) {
    AppLink(kind: LinkKind.job, id: null) => const JobsPage(pushed: true),
    AppLink(kind: LinkKind.job, :final id?) => JobPage(id),
    _ => null,
  },
);
