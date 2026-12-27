import '../../core/core.dart';
import 'alerts/alert_view.dart';
import 'alerts/broadcast_page.dart';
import 'gate/callers.dart';
import 'gate/gate_page.dart';
import 'gate/pass_page.dart';
import 'gate/read_page.dart';
import 'parcels/parcel_page.dart';
import 'parcels/receive_form.dart';
import 'parcels/shelf_page.dart';
import 'rounds/report_form.dart';
import 'rounds/rounds_page.dart';
import 'visitors/ask_host_form.dart';
import 'visitors/guest_page.dart';
import 'visitors/visitors_page.dart';

/// The guard at Banyan Gate: who comes and goes, the visitors and parcels in
/// the booth, and the round across campus.
final securityModule = RoleModule(
  tabs: [
    RoleTab(
      label: 'Gate',
      icon: Icons.sensor_door_outlined,
      activeIcon: Icons.sensor_door_rounded,
      builder: (_) => const GatePage(),
      badge: (context) {
        context
          ..watch<OutpassStore>()
          ..watch<GateStore>()
          ..watchNow();
        return callersNow(context.campus).where((c) => c.link.kind == LinkKind.outpass).length;
      },
    ),
    RoleTab(
      label: 'Visitors',
      icon: Icons.badge_outlined,
      activeIcon: Icons.badge_rounded,
      builder: (_) => const VisitorsPage(),
      badge: (context) {
        final now = context.watchNow();
        return context
            .watch<GateStore>()
            .visitorsWith(VisitorStatus.expected)
            .where((v) => v.expectedAt.difference(now).inMinutes <= 45)
            .length;
      },
    ),
    RoleTab(
      label: 'Rounds',
      icon: Icons.flashlight_on_outlined,
      activeIcon: Icons.flashlight_on_rounded,
      builder: (_) => const RoundsPage(),
      badge: (context) => context.watch<SafetyStore>().openAlerts.length,
    ),
  ],
  deeds: [
    Deed(
      'Type a pass code',
      icon: Icons.dialpad_rounded,
      words: 'outpass number gp vp check',
      go: (row) => row.push(const ReadPage()),
    ),
    Deed(
      'Scan a pass',
      icon: Icons.qr_code_scanner_rounded,
      words: 'camera qr outpass visitor',
      go: (row) => row.push(const ReadPage(scan: true)),
    ),
    Deed(
      'Let in someone not on the list',
      icon: Icons.person_add_alt_1_rounded,
      words: 'visitor guest walk in host',
      go: (row) => row.pushPaper(const AskHostForm(), paper: Paper.lilac),
    ),
    Deed(
      'Take a parcel in',
      icon: Icons.add_box_rounded,
      words: 'courier delivery box receive',
      go: (row) => row.pushPaper(const ReceiveForm(), paper: Paper.lilac),
    ),
    Deed(
      'Report an incident',
      icon: Icons.edit_note_rounded,
      words: 'problem light fence noise',
      go: (row) => row.pushPaper(const ReportForm(), paper: Paper.buff),
    ),
    Deed(
      'Ring the alarm',
      icon: Icons.campaign_rounded,
      words: 'emergency broadcast alert fire evacuate storm danger lockdown',
      go: (row) => row.push(const BroadcastPage()),
    ),
  ],
  pageFor: (context, link) => switch (link) {
    AppLink(kind: LinkKind.outpass, id: null) => const GatePage(),
    AppLink(kind: LinkKind.outpass, :final id?) => PassPage(id),
    AppLink(kind: LinkKind.visitor, id: null) => const VisitorsPage(),
    AppLink(kind: LinkKind.visitor, :final id?) => GuestPage(id),
    AppLink(kind: LinkKind.parcel, id: null) => const ShelfPage(),
    AppLink(kind: LinkKind.parcel, :final id?) => ParcelPage(id),
    AppLink(kind: LinkKind.alert, :final id?) => AlertPage(id),
    // Lost things have one page for everybody. It lets security hand them back.
    _ => null,
  },
);
