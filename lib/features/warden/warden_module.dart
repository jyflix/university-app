import '../../core/core.dart';
import 'house/house_lists.dart';
import 'house/house_page.dart';
import 'repairs/give_page.dart';
import 'repairs/repairs_page.dart';
import 'rooms/residents_page.dart';
import 'rooms/room_page.dart';
import 'slips/pass_page.dart';
import 'slips/slips_page.dart';

/// The warden: a house whose windows show who is in, a stamp, and a crew.
final wardenModule = RoleModule(
  tabs: [
    RoleTab(
      label: 'House',
      icon: Icons.apartment_outlined,
      activeIcon: Icons.apartment_rounded,
      builder: (_) => const HousePage(),
      badge: (context) =>
          context.watch<OutpassStore>().late.length + context.watch<HostelStore>().toHouse.length,
    ),
    RoleTab(
      label: 'Slips',
      icon: Icons.approval_outlined,
      activeIcon: Icons.approval_rounded,
      builder: (_) => const SlipsPage(),
      badge: (context) => context.watch<OutpassStore>().toStamp.length,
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
    Deed(
      'Stamp an outpass',
      icon: Icons.approval_rounded,
      words: 'pass approve sign slip leave home out permission decline',
      go: (row) => row.openLink(const AppLink(LinkKind.outpass)),
    ),
    Deed(
      'Find someone in the house',
      icon: Icons.meeting_room_rounded,
      words: 'resident room roommate who lives guardian phone hostel floor',
      go: (row) => row.push(const ResidentsPage()),
    ),
    const Deed(
      'Give someone a bed',
      icon: Icons.bed_rounded,
      words: 'room change move new resident free empty hostel',
      go: _giveBed,
    ),
    const Deed(
      'A word to the house',
      icon: Icons.campaign_rounded,
      words: 'notice announce tell everyone message hostel water quiet meeting',
      go: openWord,
    ),
    Deed(
      'Give out a repair',
      icon: Icons.handyman_rounded,
      words: 'job card assign technician fix broken crew plumber electrician',
      go: (row) => row.openLink(const AppLink(LinkKind.job)),
    ),
  ],
);

/// Whoever has waited longest for a bed, else the room that has one.
void _giveBed(BuildContext row) {
  final hostel = row.campus.hostel;
  if (hostel.toHouse.firstOrNull case final b?) return row.openLink(AppLink(LinkKind.bed, b.id));
  row.push<void>(switch (hostel.freeBeds.firstOrNull) {
    final room? => RoomPage(room),
    _ => const ResidentsPage(),
  });
}

/// Cards nobody has started on are for the warden to give out. From then on
/// the shared page follows the repair.
bool _toGive(BuildContext context, String id) => context.campus.jobs.all.any(
  (j) => j.id == id && (j.status == JobStatus.raised || j.status == JobStatus.assigned),
);
