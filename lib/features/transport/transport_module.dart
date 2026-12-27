import '../../core/core.dart';
import 'drive/delay_sheet.dart';
import 'drive/trip_view.dart';
import 'riders/riders_page.dart';
import 'walk/walk_page.dart';

/// The bus driver: the road, the riders, and the bus itself.
final transportModule = RoleModule(
  tabs: [
    RoleTab(
      label: 'Drive',
      icon: Icons.directions_bus_outlined,
      activeIcon: Icons.directions_bus_rounded,
      builder: (context) => TripView(_mine(context).id),
    ),
    RoleTab(
      label: 'Riders',
      icon: Icons.groups_outlined,
      activeIcon: Icons.groups_rounded,
      builder: (_) => const RidersPage(),
    ),
    RoleTab(
      label: 'Bus',
      icon: Icons.fact_check_outlined,
      activeIcon: Icons.fact_check_rounded,
      builder: (_) => const WalkPage(),
    ),
  ],
  pageFor: (context, link) => switch (link) {
    AppLink(kind: LinkKind.trip, id: null) => TripView(_mine(context).id),
    AppLink(kind: LinkKind.trip, :final id?) when TransitStore.routes.any((r) => r.id == id) =>
      TripView(id),
    AppLink(kind: LinkKind.trip) => const GonePage(
      title: 'Bus',
      line: 'This bus does not run any more.',
      action: 'See your own route',
      link: AppLink(LinkKind.trip),
    ),
    _ => null,
  },
  deeds: [
    Deed(
      'Start the bus',
      icon: Icons.key_rounded,
      words: 'drive trip route leave go key engine stops run',
      go: (row) => row.openLink(const AppLink(LinkKind.trip)),
    ),
    Deed(
      'Tell riders I am late',
      icon: Icons.schedule_rounded,
      words: 'delay traffic breakdown flat tyre rain running behind minutes',
      go: (row) => reportLate(row, _mine(row)),
    ),
    Deed(
      'Count the riders',
      icon: Icons.groups_rounded,
      words: 'passengers students seats on board list who hop',
      go: (row) => row.push(const RidersPage()),
    ),
    Deed(
      'Walk round the bus',
      icon: Icons.fact_check_rounded,
      words: 'check inspection tyres lights brakes safety mirrors doors',
      go: (row) => row.push(const WalkPage()),
    ),
    Deed(
      'Fill the tank',
      icon: Icons.local_gas_station_rounded,
      words: 'fuel diesel petrol litres refuel pump',
      go: (row) => row.push(const WalkPage(toFuel: true)),
    ),
  ],
);

BusRoute _mine(BuildContext context) => TransitStore.routes.firstWhere(
  (r) => r.driverId == context.me.id,
  orElse: () => TransitStore.routes.first,
);
