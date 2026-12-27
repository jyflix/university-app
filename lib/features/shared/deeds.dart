import '../../core/core.dart';
import 'me/roles/switch_page.dart';
import 'places/events/door_page.dart';
import 'places/events/events_page.dart';
import 'places/found/found_form.dart';
import 'places/notices/notice_form.dart';
import 'places/notices/notice_sheet.dart';
import 'requests/clinic/visit_form.dart';
import 'requests/leave/leave_form.dart';
import 'requests/repairs/job_form.dart';
import 'requests/visitors/visitor_form.dart';

/// The deeds that do not belong to one role. Those that make no sense for
/// [role] are left out.
List<Deed> sharedDeeds(Role role) {
  final works = role != Role.student && role != Role.guardian;
  Deed link(String title, IconData icon, String kind, String words) =>
      Deed(title, icon: icon, words: words, go: (row) => row.openLink(AppLink(kind)));
  Deed form(String title, IconData icon, Widget page, Paper paper, String words) => Deed(
    title,
    icon: icon,
    words: words,
    go: (row) => row.pushPaper(page, paper: paper),
  );

  return [
    form(
      'Ask for a repair',
      Icons.handyman_rounded,
      const JobForm(),
      Paper.buff,
      'broken fix fan light bulb switch tap leak leaking water wifi internet network plug socket chair table door lock dirty clean cleaning noise noisy work',
    ),
    if (role != Role.health && role != Role.guardian)
      // Whoever already has a token sees it instead of a new form.
      Deed(
        'See the doctor',
        icon: Icons.medical_services_rounded,
        words: 'sick ill unwell fever headache head stomach throat cold cough pain hurt hurts injured clinic health medicine nurse',
        go: (row) => row.campus.health.of(row.me.id).any((v) => v.open)
            ? row.openLink(const AppLink(LinkKind.visit))
            : row.pushPaper(const VisitForm(), paper: Paper.mint),
      ),
    if (role != Role.guardian)
      form(
        'Expect a visitor',
        Icons.person_add_rounded,
        const VisitorForm(),
        Paper.lilac,
        'guest invite parents mother father family friend coming gate visit',
      ),
    if (works)
      form(
        'Ask for leave',
        Icons.edit_calendar_rounded,
        const LeaveForm(),
        Paper.buff,
        'holiday vacation absent day off travel conference',
      ),
    if (mayPin.contains(role))
      const Deed(
        'Pin a notice',
        icon: Icons.push_pin_rounded,
        words: 'announce announcement board tell everyone post news warn circular',
        go: pinNotice,
      ),
    if (mayPin.contains(role))
      const Deed(
        'Put up a poster',
        icon: Icons.local_activity_rounded,
        words: 'event announce concert match film talk workshop invite people tickets',
        go: putUpPoster,
      ),
    if (role == Role.security)
      Deed(
        'Check the tickets',
        icon: Icons.content_cut_rounded,
        words: 'event door ticket stub concert hall entry',
        go: (row) {
          final next = row.campus.board.upcoming.firstOrNull;
          next == null ? row.openLink(const AppLink(LinkKind.event)) : row.push(DoorPage(next.id));
        },
      ),
    if (role != Role.guardian)
      link(
        'Pick up a parcel',
        Icons.inventory_2_rounded,
        LinkKind.parcel,
        'package delivery courier post box code collect gate',
      ),
    link(
      'Show my card',
      Icons.badge_rounded,
      LinkKind.card,
      'id identity qr code scan gate blood group number',
    ),
    link(
      'Write to someone',
      Icons.forum_rounded,
      LinkKind.thread,
      'message messages chat talk ask text reply',
    ),
    if (role != Role.student && role != Role.transport)
      link(
        'Follow a bus',
        Icons.directions_bus_rounded,
        LinkKind.trip,
        'bus shuttle ride town station route driver late stop',
      ),
    link(
      'Find my way',
      Icons.map_rounded,
      LinkKind.map,
      'map where walk building place directions lost room hall',
    ),
    link(
      'See what is on',
      Icons.local_activity_rounded,
      LinkKind.event,
      'event events concert match ticket music dance festival tonight weekend',
    ),
    link(
      'Read the notices',
      Icons.push_pin_outlined,
      LinkKind.notice,
      'notice board news announcements',
    ),
    link(
      'Look for something I lost',
      Icons.umbrella_rounded,
      LinkKind.found,
      'lost missing found forgot umbrella keys bottle phone wallet earphones',
    ),
    Deed(
      'Hand in something I found',
      icon: Icons.volunteer_activism_rounded,
      words: 'found lost property return somebody',
      go: (row) async {
        final id = await row.pushPaper<String>(const FoundForm(), paper: Paper.lilac);
        if (id != null && row.mounted) row.openLink(AppLink(LinkKind.found, id));
      },
    ),
    link(
      'Get help now',
      Icons.sos_rounded,
      LinkKind.sos,
      'sos emergency help danger unsafe afraid scared followed fire accident ambulance police security',
    ),
    link(
      'Change how the app looks',
      Icons.palette_rounded,
      LinkKind.settings,
      'settings dark light theme night motion animation vibration haptics time clock',
    ),
    Deed(
      'Switch role',
      icon: Icons.switch_account_rounded,
      words: 'change roles become be someone somebody else other person user account student teacher log login',
      go: (row) => row.push(const SwitchPage()),
    ),
    Deed(
      'Sign out',
      icon: Icons.logout_rounded,
      words: 'log out logout signout leave exit end quit',
      go: (row) => row.signOut(),
    ),
  ];
}
