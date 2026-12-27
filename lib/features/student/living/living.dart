import '../../../core/core.dart';
import 'canteen/menu_page.dart';
import 'canteen/order_page.dart';
import 'money/bills_page.dart';
import 'money/wallet_page.dart';
import 'tab/living_home.dart';

/// The student's room, food and money.
class LivingTab extends StatelessWidget {
  const LivingTab({super.key});

  @override
  Widget build(BuildContext context) => const LivingHome();
}

/// Pages for food and money. A link to something that is gone opens the list
/// it was in.
Widget? livingPage(BuildContext context, AppLink link) {
  final campus = context.campus;
  return switch (link) {
    AppLink(kind: LinkKind.order, :final id?) when campus.canteen.orders.any((o) => o.id == id) =>
      OrderPage(id),
    AppLink(kind: LinkKind.order) => const MenuPage(),
    AppLink(kind: LinkKind.wallet) => const WalletPage(),
    AppLink(kind: LinkKind.invoice, :final id?) when campus.finance.all.any((i) => i.id == id) =>
      BillPage(id),
    AppLink(kind: LinkKind.invoice) => const BillsPage(),
    _ => null,
  };
}
