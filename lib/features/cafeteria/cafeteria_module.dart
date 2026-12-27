import '../../core/core.dart';
import 'day/day_page.dart';
import 'menu/menu_board.dart';
import 'menu/special.dart';
import 'mess/mess_page.dart';
import 'rail/order_page.dart';
import 'rail/pause_sign.dart';
import 'rail/rail_page.dart';
import 'rail/walk_in_page.dart';

/// The cook's part of the app, the canteen kitchen that Joseph runs: the rail
/// with the order tickets, the menu on a slate and the day's takings.
final cafeteriaModule = RoleModule(
  tabs: [
    RoleTab(
      label: 'Rail',
      icon: Icons.receipt_long_outlined,
      activeIcon: Icons.receipt_long_rounded,
      builder: (_) => const RailPage(),
      badge: (context) => context.watch<CanteenStore>().withStatus(OrderStatus.placed).length,
    ),
    RoleTab(
      label: 'Menu',
      icon: Icons.restaurant_menu_outlined,
      activeIcon: Icons.restaurant_menu_rounded,
      builder: (_) => const MenuBoard(),
    ),
    RoleTab(
      label: 'Day',
      icon: Icons.point_of_sale_outlined,
      activeIcon: Icons.point_of_sale_rounded,
      builder: (_) => const DayPage(),
    ),
  ],
  pageFor: (context, link) => switch (link) {
    AppLink(kind: LinkKind.order, id: final id?) => OrderPage(id),
    AppLink(kind: LinkKind.order) => const RailPage(),
    _ => null,
  },
  deeds: [
    Deed(
      'Take an order at the counter',
      icon: Icons.point_of_sale_rounded,
      words: 'walk in cash token print sell someone',
      go: (row) => row.push(const WalkInPage()),
    ),
    Deed(
      'See how much to cook',
      icon: Icons.soup_kitchen_rounded,
      words: 'mess hostel rice dal kilos litres plates headcount pots',
      go: (row) => row.push(const MessPage()),
    ),
    Deed(
      'Change the menu',
      icon: Icons.restaurant_menu_rounded,
      words: 'price sold out stock dish finished left ran',
      go: (row) => row.push(const MenuBoard()),
    ),
    Deed(
      'Pause the orders',
      icon: Icons.pause_circle_rounded,
      words: 'stop busy rush full too many phones sign wait catch up',
      go: (row) =>
          showCampusSheet<void>(row, title: 'Pause the orders', builder: (_) => const PauseSign()),
    ),
    const Deed(
      'Pin today’s special',
      icon: Icons.push_pin_rounded,
      words: 'notice board dish offer',
      go: pickSpecial,
    ),
  ],
);
