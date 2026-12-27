import 'dart:async';

import '../../core/core.dart';
import 'alarm/alarm_page.dart';
import 'applicants/applicant_page.dart';
import 'applicants/files_page.dart';
import 'classes/classes_page.dart';
import 'desk/desk_page.dart';
import 'leave/leave_desk_page.dart';
import 'leave/leaves_page.dart';
import 'papers/offer_seal_page.dart';
import 'papers/papers_page.dart';
import 'papers/seal_page.dart';
import 'people/people_page.dart';
import 'pulse/parts.dart';
import 'pulse/pulse_page.dart';
import 'pulse/roll_page.dart';

/// The office of the registrar, Vikram Nayar, behind the great clock: how the
/// campus is doing, what waits for a decision, and everyone at the university.
final adminModule = RoleModule(
  tabs: [
    RoleTab(
      label: 'Pulse',
      icon: Icons.settings_outlined,
      activeIcon: Icons.settings_rounded,
      builder: (_) => const PulsePage(),
    ),
    RoleTab(
      label: 'Desk',
      icon: Icons.inbox_outlined,
      activeIcon: Icons.inbox_rounded,
      builder: (_) => const DeskPage(),
      badge: (context) => decisions(context).length,
    ),
    RoleTab(
      label: 'People',
      icon: Icons.groups_outlined,
      activeIcon: Icons.groups_rounded,
      builder: (_) => const PeoplePage(),
    ),
  ],
  pageFor: (context, link) => switch (link) {
    AppLink(kind: LinkKind.leave, :final id?) => LeaveDeskPage(id),
    AppLink(kind: LinkKind.leave) => const LeavesPage(),
    AppLink(kind: LinkKind.paper, :final id?) => SealPage(id),
    AppLink(kind: LinkKind.paper) => const PapersPage(),
    AppLink(kind: LinkKind.applicant, :final id?) =>
      context.campus.admissions.toSeal.any((a) => a.id == id)
          ? OfferSealPage(id)
          : ApplicantPage(id),
    AppLink(kind: LinkKind.applicant) => const FilesPage(),
    AppLink(kind: LinkKind.invoice, id: null) => const RollPage(),
    _ => null,
  },
  deeds: [
    Deed(
      'Seal papers',
      icon: Icons.workspace_premium_rounded,
      words: 'certificate bonafide transcript seal sign stamp document approve refuse',
      go: (row) => row.openLink(const AppLink(LinkKind.paper)),
    ),
    Deed(
      'Decide leave',
      icon: Icons.event_busy_rounded,
      words: 'leave absent away holiday substitute cover approve decline teacher staff',
      go: (row) => row.openLink(const AppLink(LinkKind.leave)),
    ),
    Deed(
      'Ring the alarm',
      icon: Icons.notifications_active_rounded,
      words: 'emergency broadcast alert fire evacuate drill danger lockdown',
      go: (row) => unawaited(row.pushPaper(const AlarmPage(), paper: Paper.pink)),
    ),
    Deed(
      'Move or cancel a class',
      icon: Icons.meeting_room_rounded,
      words: 'room timetable schedule lecture change section free',
      go: (row) => unawaited(row.push(const ClassesPage())),
    ),
    Deed(
      'Look at the applicants',
      icon: Icons.local_florist_rounded,
      words: 'admissions application files offer enrol',
      go: (row) => row.openLink(const AppLink(LinkKind.applicant)),
    ),
  ],
);
