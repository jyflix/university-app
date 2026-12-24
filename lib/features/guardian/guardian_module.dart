import '../../core/core.dart';
import 'ira/ira_page.dart';
import 'kite/ward_day.dart';
import 'money/bill_page.dart';
import 'money/money_page.dart';
import 'passes/pass_page.dart';
import 'records/doctor_page.dart';
import 'records/missed_page.dart';
import 'records/results_page.dart';

/// The guardian: a kite that says how the student is, and the family purse.
final guardianModule = RoleModule(
  role: Role.guardian,
  tabs: [
    RoleTab(
      label: 'Ira',
      icon: Icons.near_me_outlined,
      activeIcon: Icons.near_me_rounded,
      builder: (_) => const IraPage(),
      badge: (context) => context.watch<OutpassStore>().of(context.ward.id).where((p) => p.status == PassStatus.requested).length,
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
    AppLink(kind: LinkKind.wallet) => const WalletPage(),
    AppLink(kind: LinkKind.register, :final id?) => MissedPage(id),
    AppLink(kind: LinkKind.register) => const AttendancePage(),
    AppLink(kind: LinkKind.visit, :final id?) => DoctorPage(id),
    AppLink(kind: LinkKind.visit) => const DoctorList(),
    AppLink(kind: LinkKind.result, :final id) => ResultsPage(termId: id),
    _ => null,
  },
);
