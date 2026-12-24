import '../../core/core.dart';
import 'drive/trip_view.dart';
import 'riders/riders_page.dart';
import 'walk/walk_page.dart';

/// The bus driver: the road, the riders, and the bus itself.
final transportModule = RoleModule(
  role: Role.transport,
  tabs: [
    RoleTab(label: 'Drive', icon: Icons.directions_bus_outlined, activeIcon: Icons.directions_bus_rounded, builder: (context) => TripView(_mine(context).id)),
    RoleTab(label: 'Riders', icon: Icons.groups_outlined, activeIcon: Icons.groups_rounded, builder: (_) => const RidersPage()),
    RoleTab(label: 'Bus', icon: Icons.fact_check_outlined, activeIcon: Icons.fact_check_rounded, builder: (_) => const WalkPage()),
  ],
  pageFor: (context, link) => switch (link) {
    AppLink(kind: LinkKind.trip, id: null) => TripView(_mine(context).id, pushed: true),
    AppLink(kind: LinkKind.trip, :final id?) when TransitStore.routes.any((r) => r.id == id) => TripView(id, pushed: true),
    AppLink(kind: LinkKind.trip) => const GonePage(title: 'No such route', line: 'This bus does not run any more.', action: 'Your own route', link: AppLink(LinkKind.trip)),
    _ => null,
  },
);

BusRoute _mine(BuildContext context) => TransitStore.routes.firstWhere((r) => r.driverId == context.me.id, orElse: () => TransitStore.routes.first);
