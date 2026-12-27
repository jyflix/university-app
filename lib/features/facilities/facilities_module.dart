import '../../core/core.dart';
import 'jobs/job_page.dart';
import 'jobs/jobs_page.dart';
import 'jobs/order.dart';
import 'mains/mains_page.dart';
import 'store/store_page.dart';

/// The technician: repairs all over campus, and the store of spare parts.
final facilitiesModule = RoleModule(
  tabs: [
    RoleTab(
      label: 'Jobs',
      icon: Icons.architecture_outlined,
      activeIcon: Icons.architecture_rounded,
      badge: (context) =>
          context.watch<JobStore>().assignedTo(context.me.id).where((j) => j.open).length,
      builder: (_) => const JobsPage(),
    ),
    RoleTab(
      label: 'Store',
      icon: Icons.inventory_2_outlined,
      activeIcon: Icons.inventory_2_rounded,
      builder: (_) => const StorePage(),
    ),
  ],
  pageFor: (context, link) => switch (link) {
    AppLink(kind: LinkKind.job, id: null) => const JobsPage(),
    AppLink(kind: LinkKind.job, :final id?) => JobPage(id),
    _ => null,
  },
  deeds: [
    const Deed(
      'Go on with my next job',
      icon: Icons.handyman_rounded,
      words: 'repair fix work start bolt list round today',
      go: _nextJob,
    ),
    Deed(
      'Pick up a free job',
      icon: Icons.front_hand_rounded,
      words: 'take new repair waiting open request',
      go: (row) => row.openLink(const AppLink(LinkKind.job)),
    ),
    Deed(
      'Switch water or power off',
      icon: Icons.power_settings_new_rounded,
      words: 'outage cut wifi internet electricity current supply mains valve tank cleaning turn on again',
      go: (row) => row.push(const MainsPage()),
    ),
    Deed(
      'Look for a spare part',
      icon: Icons.inventory_2_rounded,
      words: 'store drawer stock washer tube hinge bolt cable count restock',
      go: (row) => row.push(const StorePage()),
    ),
  ],
);

/// Opens the job you have begun, or else the first one on your list. With an
/// empty list it opens the page of all jobs.
void _nextJob(BuildContext row) {
  final campus = row.campus;
  final mine = campus.jobs.assignedTo(row.me.id).where((j) => j.open);
  final job =
      mine.where((j) => j.status == JobStatus.started).firstOrNull ??
      inOrder(mine, whereabouts(campus.jobs, row.me.id, campus.clock.now)).firstOrNull;
  row.openLink(AppLink(LinkKind.job, job?.id));
}
