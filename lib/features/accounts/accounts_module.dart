import '../../core/core.dart';
import 'bills/bill_form.dart';
import 'bills/bill_page.dart';
import 'bills/bills_page.dart';
import 'today/day_close_page.dart';
import 'today/today_page.dart';

/// The accounts office: a jar that fills with the fees of the term, and the
/// ledger of every bill.
final accountsModule = RoleModule(
  tabs: [
    RoleTab(
      label: 'Today',
      icon: Icons.today_outlined,
      activeIcon: Icons.today_rounded,
      builder: (_) => const AccountsToday(),
    ),
    RoleTab(
      label: 'Bills',
      icon: Icons.receipt_long_outlined,
      activeIcon: Icons.receipt_long_rounded,
      builder: (_) => const BillsPage(),
      badge: (context) => context.watch<FinanceStore>().overdue.length,
    ),
  ],
  pageFor: (context, link) => switch (link) {
    AppLink(kind: LinkKind.invoice, :final id?) => BillPage(id),
    AppLink(kind: LinkKind.invoice) => const BillsPage(),
    _ => null,
  },
  deeds: [
    Deed(
      'Write a bill',
      icon: Icons.post_add_rounded,
      words: 'invoice fee charge raise new student',
      go: (row) => row.pushPaper(const BillForm(), paper: Paper.sky),
    ),
    Deed(
      'Take cash for a bill',
      icon: Icons.payments_rounded,
      words: 'pay money notes counter receipt change',
      go: (row) => row.push(const BillsPage()),
    ),
    Deed(
      'See who is late',
      icon: Icons.mail_rounded,
      words: 'overdue remind reminder letter owe',
      go: (row) => row.push(const BillsPage(filter: BillFilter.late)),
    ),
    Deed(
      'Close the day',
      icon: Icons.receipt_long_rounded,
      words: 'till roll sum total sign evening',
      go: (row) => row.push(const DayClosePage()),
    ),
  ],
);
