import '../../core/core.dart';
import 'places/found/found_form.dart';
import 'places/notices/notice_form.dart';
import 'places/notices/notice_sheet.dart';
import 'requests/clinic/visit_form.dart';
import 'requests/leave/leave_form.dart';
import 'requests/repairs/job_form.dart';
import 'requests/visitors/visitor_form.dart';

/// What anybody on campus can do, whatever their role.
List<Deed> sharedDeeds(Role role) {
  final works = role != Role.student && role != Role.guardian;
  Deed link(String title, IconData icon, String kind, String words) => Deed(title, icon: icon, words: words, go: (row) => row.openLink(AppLink(kind)));
  Deed form(String title, IconData icon, Widget page, Paper paper, String words) => Deed(title, icon: icon, words: words, go: (row) => row.pushPaper(page, paper: paper));

  return [
    form('Ask for a repair', Icons.handyman_rounded, const JobForm(), Paper.buff, 'broken fix fan light bulb switch tap leak leaking water wifi internet network plug socket chair table door lock dirty clean cleaning noise noisy work'),
    if (role != Role.health && role != Role.guardian)
      form('See the doctor', Icons.medical_services_rounded, const VisitForm(), Paper.mint, 'sick ill unwell fever headache head stomach throat cold cough pain hurt hurts injured clinic health medicine nurse'),
    if (role != Role.guardian) form('Expect a visitor', Icons.person_add_rounded, const VisitorForm(), Paper.lilac, 'guest invite parents mother father family friend coming gate visit'),
    if (works) form('Ask for leave', Icons.edit_calendar_rounded, const LeaveForm(), Paper.buff, 'holiday vacation absent day off travel conference'),
    if (mayPin.contains(role))
      Deed('Pin a notice', icon: Icons.push_pin_rounded, words: 'announce announcement board tell everyone post news warn', go: (row) async {
        final id = await row.pushPaper<String>(const NoticeForm(), paper: Paper.white);
        if (id != null && row.mounted) row.openLink(AppLink(LinkKind.notice, id));
      }),
    if (role != Role.guardian) link('Pick up a parcel', Icons.inventory_2_rounded, LinkKind.parcel, 'package delivery courier post box code collect gate'),
    link('Show my card', Icons.badge_rounded, LinkKind.card, 'id identity qr code scan gate blood group number'),
    link('Write to somebody', Icons.forum_rounded, LinkKind.thread, 'message messages chat talk ask text reply'),
    link('Find my way', Icons.map_rounded, LinkKind.map, 'map where walk building place directions lost room hall'),
    link('See what is on', Icons.local_activity_rounded, LinkKind.event, 'event events concert match ticket music dance festival tonight weekend'),
    link('Read the notices', Icons.push_pin_outlined, LinkKind.notice, 'notice board news announcements'),
    link('Look for something I lost', Icons.umbrella_rounded, LinkKind.found, 'lost missing found forgot umbrella keys bottle phone wallet earphones'),
    Deed('Hand in something I found', icon: Icons.volunteer_activism_rounded, words: 'found lost property return somebody', go: (row) async {
      final id = await row.pushPaper<String>(const FoundForm(), paper: Paper.lilac);
      if (id != null && row.mounted) row.openLink(AppLink(LinkKind.found, id));
    }),
    link('Get help now', Icons.sos_rounded, LinkKind.sos, 'sos emergency help danger unsafe afraid scared followed fire accident ambulance police security'),
    link('Change how the app looks', Icons.palette_rounded, LinkKind.settings, 'settings dark light theme night motion animation vibration haptics time clock'),
    Deed('Be someone else', icon: Icons.switch_account_rounded, words: 'role switch sign out log logout account student teacher', go: (row) => row.leaveRole()),
  ];
}
