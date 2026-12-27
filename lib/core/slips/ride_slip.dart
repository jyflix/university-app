import '../core.dart';

/// A seat on the bus, for whoever sits in it and for the family at home.
class RideSlip extends StatelessWidget {
  const RideSlip(this.trip, {super.key});
  final Trip trip;

  @override
  Widget build(BuildContext context) {
    final transit = context.watch<TransitStore>();
    final now = context.watchNow();
    final route = transit.route(trip.routeId);
    final next = transit.nextStop(route.id);
    return SlipNote(
      paper: Paper.lilac,
      icon: Icons.directions_bus_rounded,
      title: '${route.name} bus',
      line: trip.status == TripStatus.running && next != null
          ? '${next.name} at ${Fmt.time(transit.timeAt(route.id, trip.leg + 1))}'
          : 'Leaves ${Fmt.at(transit.nextDeparture(route.id), now)}',
      figure: route.bus,
    );
  }
}
