import 'package:flutter/services.dart';

import '../../../core/core.dart';
import 'bus_sheet.dart';

/// Where a bus is in relation to the stop you wait at.
enum Reach { parked, coming, near, here, passed, over }

/// Where the bus of a route is in relation to the stop with the number [stop].
Reach reachOf(TransitStore transit, String routeId, int stop) {
  final t = transit.trip(routeId);
  return switch (t.status) {
    TripStatus.parked => Reach.parked,
    TripStatus.finished => Reach.over,
    TripStatus.running when t.leg == stop && t.legProgress < .02 => Reach.here,
    TripStatus.running when t.leg >= stop => Reach.passed,
    TripStatus.running when transit.minutesToStop(routeId, stop) == 0 => Reach.near,
    TripStatus.running => Reach.coming,
  };
}

/// Whose way home it is: your own, or that of the student you look after.
Person riderOf(BuildContext context) => context.campus.people.find(context.me.wardId) ?? context.me;

/// The page of one bus: the road with the bus on it, and a sheet over the lower
/// part with everything else.
class BusPage extends StatefulWidget {
  const BusPage({super.key, this.routeId});

  /// Null opens the bus you are on, or the one you usually take.
  final String? routeId;

  @override
  State<BusPage> createState() => _BusPageState();
}

class _BusPageState extends State<BusPage> {
  late String _route = widget.routeId ?? _usual;

  String get _usual {
    final transit = context.campus.transit, id = riderOf(context).id;
    return transit.rideOf(id)?.routeId ?? transit.routeOf(id)?.id ?? TransitStore.routes.first.id;
  }

  /// The stop you picked on each route, kept while the app runs.
  static final _picked = <String, int>{};

  void _pickStop(int i) => setState(() => _picked[_route] = i);

  void _pickRoute(String id) => setState(() => _route = id);

  @override
  Widget build(BuildContext context) {
    final transit = context.watch<TransitStore>();
    final now = context.watchNow();
    final route = transit.route(_route);
    final stop = _picked[_route] ?? route.stops.length ~/ 2;
    final hour = now.hour + now.minute / 60;
    final tone = SkyTone.at(hour, dim: context.hues.dark ? .22 : 0);
    final rider = riderOf(context);
    final share = MediaQuery.textScalerOf(context).scale(1) > 1.15 ? .46 : .4;
    final (line, below) = _say(context, transit, route, stop, now);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayFor(onDark: tone.darkSky),
      child: Scaffold(
        backgroundColor: context.hues.ground,
        body: LayoutBuilder(
          builder: (context, box) => Stack(
            children: [
              Positioned.fill(
                child: RoadView(
                  route: route,
                  progress: transit.progress(_route),
                  hour: hour,
                  stop: stop,
                  onStop: _pickStop,
                  rider: transit.trip(_route).onBoard.contains(rider.id) ? rider : null,
                  inset: EdgeInsets.only(
                    top: SceneTitle.topOf(context) + 118,
                    bottom: box.maxHeight * share - 24,
                  ),
                ),
              ),
              Positioned(
                left: Gap.page,
                right: Gap.page,
                top: SceneTitle.topOf(context) - 2,
                child: IgnorePointer(
                  child: SceneTitle(line, below: below, ink: tone.ink, size: 26),
                ),
              ),
              Positioned(
                left: 14,
                top: MediaQuery.paddingOf(context).top + 8,
                child: RoundButton(
                  Icons.arrow_back_rounded,
                  label: 'Back',
                  onTap: () => Navigator.of(context).maybePop(),
                  fill: tone.barInk.withValues(alpha: .14),
                  ink: tone.barInk,
                ),
              ),
              BusSheet(
                route: route,
                stop: stop,
                share: share,
                onStop: _pickStop,
                onRoute: _pickRoute,
              ),
            ],
          ),
        ),
      ),
    );
  }

  static (String, String?) _say(
    BuildContext context,
    TransitStore transit,
    BusRoute route,
    int stop,
    DateTime now,
  ) {
    final rider = riderOf(context), own = rider.id == context.me.id;
    final bus = transit.routeOf(rider.id)?.id == route.id
        ? (own ? 'Your bus' : '${rider.first}’s bus')
        : route.bus;
    final name = route.stops[stop].name;
    final when = Fmt.at(transit.nextDeparture(route.id), now);
    final leaves = 'The next one leaves $when';
    final to = transit.nextStop(route.id)?.name;
    final trip = transit.trip(route.id);
    if (transit.faults(route.id).firstOrNull case final fault?) {
      final job = context.campus.jobs.all.where((j) => j.id == trip.repairs[fault]).firstOrNull;
      return ('$bus waits for a repair', job?.title ?? fault);
    }
    if (trip.onBoard.contains(rider.id)) {
      return (
        '${own ? 'You are' : '${rider.first} is'} on ${route.bus}',
        trip.status == TripStatus.parked ? 'It leaves $when' : 'Next stop: $to',
      );
    }
    final min = transit.minutesToStop(route.id, stop);
    return switch (reachOf(transit, route.id, stop)) {
      Reach.coming => ('$bus reaches $name in $min min', 'Next stop: $to'),
      Reach.near => ('$bus is almost at $name', 'Next stop: $to'),
      Reach.here => ('$bus is at $name now', 'Next stop: $to'),
      Reach.passed => ('$bus has passed $name', leaves),
      Reach.over => ('$bus is at the last stop', leaves),
      Reach.parked => (
        transit.leaves(route.id) ? '$bus leaves now' : '$bus leaves $when',
        'It waits at the Bus Bay',
      ),
    };
  }
}
