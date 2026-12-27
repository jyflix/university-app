import '../../core/core.dart';
import '../shared/requests/visitors/visitor_form.dart';
import 'ira/ira_page.dart';
import 'kite/ward_day.dart';
import 'money/bill_page.dart';
import 'money/money_page.dart';
import 'passes/pass_page.dart';
import 'records/doctor_page.dart';
import 'records/marked_page.dart';
import 'records/missed_page.dart';
import 'records/results_page.dart';
import 'records/studies_page.dart';

/// The guardian, a parent or relative of one student. Three tabs: a kite that
/// shows how the student's day is going, their studies, and the money.
final guardianModule = RoleModule(
  tabs: [
    RoleTab(
      label: 'Ira',
      icon: Icons.near_me_outlined,
      activeIcon: Icons.near_me_rounded,
      builder: (_) => const IraPage(),
      badge: (context) => context
          .watch<OutpassStore>()
          .openOf(context.ward.id)
          .where((p) => p.status == PassStatus.requested)
          .length,
    ),
    RoleTab(
      label: 'Studies',
      icon: Icons.school_outlined,
      activeIcon: Icons.school_rounded,
      builder: (_) => const StudiesPage(),
    ),
    RoleTab(
      label: 'Money',
      icon: Icons.savings_outlined,
      activeIcon: Icons.savings_rounded,
      builder: (_) => const MoneyPage(),
      badge: (context) => context.watch<FinanceStore>().dueFor(context.ward.id).length,
    ),
  ],
  pageFor: (context, link) => switch (link) {
    AppLink(kind: LinkKind.outpass, :final id?) => PassPage(id),
    AppLink(kind: LinkKind.outpass) => const PassList(),
    AppLink(kind: LinkKind.invoice, :final id?) => BillPage(id),
    AppLink(kind: LinkKind.invoice) => const BillList(),
    AppLink(kind: LinkKind.wallet) => WalletPage(limit: link == WalletStore.limit),
    AppLink(kind: LinkKind.register, :final id?) => MissedPage(id),
    AppLink(kind: LinkKind.register) => const AttendancePage(),
    AppLink(kind: LinkKind.visit, :final id?) => DoctorPage(id),
    AppLink(kind: LinkKind.visit) => const DoctorList(),
    AppLink(kind: LinkKind.result, :final id) => ResultsPage(termId: id),
    AppLink(kind: LinkKind.work, :final id?) => MarkedPage(id),
    _ => null,
  },
  deeds: [
    Deed(
      'Sign an outpass',
      icon: Icons.draw_rounded,
      words: 'pass consent allow leave home out permission sign',
      go: (row) => row.openLink(const AppLink(LinkKind.outpass)),
    ),
    Deed(
      'Send pocket money',
      icon: Icons.savings_rounded,
      words: 'money wallet pot coins top up send cash limit spend',
      go: (row) => row.openLink(const AppLink(LinkKind.wallet)),
    ),
    Deed(
      'Pay a bill',
      icon: Icons.receipt_long_rounded,
      words: 'fee fees tuition mess pay payment due receipt',
      go: (row) => row.openLink(const AppLink(LinkKind.invoice)),
    ),
    Deed(
      'Visit Ira',
      icon: Icons.directions_car_rounded,
      words: 'visit visitor visiting see gate car pass drive meet',
      go: (row) => row.pushPaper(const VisitorForm(), paper: Paper.lilac),
    ),
    Deed(
      'See the attendance',
      icon: Icons.event_available_rounded,
      words: 'attendance missed absent class classes late bunk',
      go: (row) => row.openLink(const AppLink(LinkKind.register)),
    ),
    Deed(
      'Look at the results',
      icon: Icons.school_rounded,
      words: 'marks grades exam report result score',
      go: (row) => row.openLink(const AppLink(LinkKind.result)),
    ),
    Deed(
      'Read the doctor’s notes',
      icon: Icons.medical_services_rounded,
      words: 'sick ill health clinic doctor fever medicine rest',
      go: (row) => row.openLink(const AppLink(LinkKind.visit)),
    ),
  ],
);
