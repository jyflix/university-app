import '../../core/core.dart';
import 'house/house_lists.dart';
import 'house/house_page.dart';
import 'repairs/give_page.dart';
import 'repairs/repairs_page.dart';
import 'rooms/residents_page.dart';
import 'slips/pass_page.dart';
import 'slips/slips_page.dart';

/// The warden: a house whose windows show who is in, a stamp, and a crew.
final wardenModule = RoleModule(
  role: Role.warden,
  tabs: [
    RoleTab(
      label: 'House',
      icon: Icons.apartment_outlined,
      activeIcon: Icons.apartment_rounded,
      builder: (_) => const _Front(HousePage()),
      badge: (context) => context.watch<OutpassStore>().late.length,
    ),
    RoleTab(
      label: 'Slips',
      icon: Icons.approval_outlined,
      activeIcon: Icons.approval_rounded,
      builder: (_) => const _Front(SlipsPage()),
      badge: (context) => context.watch<OutpassStore>().withStatus(PassStatus.consented).length,
    ),
    RoleTab(
      label: 'Repairs',
      icon: Icons.handyman_outlined,
      activeIcon: Icons.handyman_rounded,
      builder: (_) => const RepairsPage(),
      badge: (context) => context.watch<JobStore>().withStatus(JobStatus.raised).length,
    ),
  ],
  pageFor: (context, link) => switch (link) {
    AppLink(kind: LinkKind.outpass, :final id?) => PassPage(id),
    AppLink(kind: LinkKind.outpass) => const SlipsPage(),
    AppLink(kind: LinkKind.job, :final id?) when _toGive(context, id) => GivePage(id),
    AppLink(kind: LinkKind.job, id: null) => const RepairsPage(),
    _ => null,
  },
  deeds: [
    Deed('Stamp an outpass', icon: Icons.approval_rounded, words: 'pass approve sign slip leave home out permission decline', go: (row) => row.openLink(const AppLink(LinkKind.outpass))),
    Deed('Find somebody in the house', icon: Icons.meeting_room_rounded, words: 'resident room roommate who lives guardian phone hostel floor', go: (row) => row.push(const ResidentsPage())),
    Deed('A word to the house', icon: Icons.campaign_rounded, words: 'notice announce tell everyone message hostel water quiet meeting', go: openWord),
    Deed('Give out a repair', icon: Icons.handyman_rounded, words: 'job card assign technician fix broken crew plumber electrician', go: (row) => row.openLink(const AppLink(LinkKind.job))),
  ],
);

/// Only the tab in front lends its slips for the flight into a page. House and
/// Slips show the same ones, and both stay alive behind each other.
class _Front extends StatefulWidget {
  const _Front(this.page);
  final Widget page;

  @override
  State<_Front> createState() => _FrontState();
}

class _FrontState extends State<_Front> {
  bool _on = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Under another page every tab stands still. The one in front has to stay
    // ready for the way back.
    final front = TickerMode.valuesOf(context).enabled;
    if (ModalRoute.isCurrentOf(context) ?? true) _on = front;
  }

  @override
  Widget build(BuildContext context) => HeroMode(enabled: _on, child: widget.page);
}

/// Cards nobody has started on are for the warden to give out. From then on
/// the shared page follows the repair.
bool _toGive(BuildContext context, String id) => context.campus.jobs.all.any((j) => j.id == id && (j.status == JobStatus.raised || j.status == JobStatus.assigned));
