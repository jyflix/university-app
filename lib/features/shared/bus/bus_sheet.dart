import '../../../core/core.dart';
import 'bus_page.dart';
import 'bus_seats.dart';

/// Everything about one bus, over the lower part of the road. It can be pulled
/// up for the rest.
class BusSheet extends StatelessWidget {
  const BusSheet({
    super.key,
    required this.route,
    required this.stop,
    required this.share,
    required this.onStop,
    required this.onRoute,
  });
  final BusRoute route;
  final int stop;

  /// Part of the screen it covers at first.
  final double share;
  final ValueChanged<int> onStop;
  final ValueChanged<String> onRoute;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    return DraggableScrollableSheet(
      initialChildSize: share,
      minChildSize: .2,
      maxChildSize: .86,
      snap: true,
      snapSizes: [share],
      builder: (context, scroll) => AnnotatedRegion(
        value: overlayFor(onDark: h.dark),
        child: Material(
          color: h.ground,
          shape: const RoundedSuperellipseBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(Corners.sheet)),
          ),
          clipBehavior: Clip.antiAlias,
          child: ListView(
            controller: scroll,
            padding: EdgeInsets.fromLTRB(
              Gap.page,
              10,
              Gap.page,
              MediaQuery.paddingOf(context).bottom + 28,
            ),
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4.5,
                  decoration: BoxDecoration(
                    color: h.inkFaint.withValues(alpha: .5),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              ChoiceBar(
                options: {for (final r in TransitStore.routes) r.id: r.name},
                value: route.id,
                onChanged: onRoute,
              ),
              const SizedBox(height: 16),
              _Wait(route, stop),
              _Boarding(route),
              SectionHead(
                context.me.wardId == null ? 'Your stop' : '${riderOf(context).first}’s stop',
              ),
              Text('Pick it here or tap a sign on the road.', style: T.small.tint(h.inkSoft)),
              const SizedBox(height: 10),
              ChoiceWrap<int>(
                options: {for (final (i, s) in route.stops.indexed) i: s.name},
                isOn: (i) => i == stop,
                onTap: onStop,
              ),
              const SectionHead('On board'),
              BusSeats(route),
              const SizedBox(height: 14),
              _Driver(route),
              SectionHead('Leaves the ${route.stops.first.name}'),
              _Departures(route, stop),
            ],
          ),
        ),
      ),
    );
  }
}

/// How long until the bus is at the stop, counted down.
class _Wait extends StatelessWidget {
  const _Wait(this.route, this.stop);
  final BusRoute route;
  final int stop;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final transit = context.watch<TransitStore>();
    final now = context.watchNow();
    var stop = this.stop;
    var reach = reachOf(transit, route.id, stop);
    final trip = transit.trip(route.id);
    // On board and past the stop, what counts is where they can get off.
    if (reach == Reach.passed && trip.onBoard.contains(riderOf(context).id)) {
      stop = trip.leg + 1;
      reach = Reach.coming;
    }
    final name = route.stops[stop].name;
    final delay = trip.delay, why = trip.delayWhy;
    final held = transit.faults(route.id).isNotEmpty;
    final next = transit.nextDeparture(route.id);
    final there = next.add(Duration(minutes: route.stops[stop].minute));
    final min = reach == Reach.coming
        ? transit.minutesToStop(route.id, stop)
        : Fmt.minutesTo(next, now);
    final long = reach != Reach.coming && min >= 100;
    final (String title, String sub) = switch (reach) {
      _ when held => (
        'It stays at the ${route.stops.first.name}',
        'You hear it when the bus is repaired',
      ),
      Reach.coming => ('min to $name', 'There at ${Fmt.time(now.add(Duration(minutes: min)))}'),
      Reach.near => ('Almost at $name', 'Stand where the driver sees you'),
      Reach.here => ('At $name now', 'It leaves in a moment'),
      _ => (
        long ? 'is the next one' : 'min to the next one',
        'At $name ${sameDay(there, now) ? 'about' : '${Fmt.dayIn(there, now)},'} ${Fmt.time(there)}',
      ),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            if (held)
              Icon(Icons.build_rounded, size: 36, color: h.warn)
            else if (reach == Reach.here || reach == Reach.near)
              Icon(Icons.directions_bus_rounded, size: 40, color: h.bloomText)
            else if (long)
              Text(Fmt.timeShort(next), style: T.figureLarge.size(40))
            else
              RollingNumber(min, style: T.figureLarge),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: T.lead),
                  const SizedBox(height: 1),
                  Text(sub, style: T.small.tint(h.inkSoft)),
                ],
              ),
            ),
          ],
        ),
        if (delay > 0 &&
            !held &&
            const {Reach.coming, Reach.near, Reach.here, Reach.parked}.contains(reach)) ...[
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Pill('$delay min late', tone: PillTone.warn, icon: Icons.schedule_rounded),
              const SizedBox(width: 10),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 5),
                  child: Text(
                    why.isEmpty ? 'Counted in already.' : '$why. Counted in already.',
                    style: T.small.tint(h.inkSoft),
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// The button a student touches to say that they are on the bus, and later that
/// they got off. It is there from 15 minutes before the bus leaves.
class _Boarding extends StatelessWidget {
  const _Boarding(this.route);
  final BusRoute route;

  @override
  Widget build(BuildContext context) {
    final transit = context.watch<TransitStore>();
    final me = context.me;
    final trip = transit.trip(route.id);
    final on = trip.onBoard.contains(me.id);
    final guardian = context.campus.people.find(me.guardianId);
    final waits =
        trip.status == TripStatus.parked &&
        transit.faults(route.id).isEmpty &&
        Fmt.minutesTo(transit.nextDeparture(route.id), context.watchNow()) <= 15;
    if (me.role != Role.student || !(on || waits || trip.status == TripStatus.running)) {
      return const SizedBox.shrink();
    }
    return Resize(
      child: Padding(
        padding: const EdgeInsets.only(top: 16),
        child: Swap(
          child: on
              ? Column(
                  key: const ValueKey('off'),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (guardian != null) ...[
                      Text('${guardian.first} knows you are on board.', style: T.body),
                      const SizedBox(height: 12),
                    ],
                    CampusButton(
                      'I got off',
                      tone: Tone.quiet,
                      icon: Icons.directions_walk_rounded,
                      onTap: () => transit.board(route.id, me.id, on: false),
                    ),
                  ],
                )
              : CampusButton(
                  'I am on this bus',
                  key: const ValueKey('on'),
                  icon: Icons.directions_bus_rounded,
                  onTap: () {
                    Buzz.thud(context);
                    transit.board(route.id, me.id, on: true);
                  },
                ),
        ),
      ),
    );
  }
}

class _Driver extends StatelessWidget {
  const _Driver(this.route);
  final BusRoute route;

  @override
  Widget build(BuildContext context) {
    final campus = context.campus;
    final driver = campus.people.byId(route.driverId);
    return CampusRow(
      leading: FaceAvatar.of(driver),
      title: driver.name,
      sub: 'Drives ${route.bus}',
      rule: false,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          RoundButton(
            Icons.chat_bubble_rounded,
            label: 'Write to ${driver.first}',
            onTap: () => context.openLink(
              AppLink(LinkKind.thread, campus.chat.between(context.me.id, driver.id).id),
            ),
          ),
          const SizedBox(width: 8),
          RoundButton(
            Icons.call_rounded,
            label: 'Call ${driver.first}',
            onTap: () => context.call(driver),
          ),
        ],
      ),
    );
  }
}

class _Departures extends StatelessWidget {
  const _Departures(this.route, this.stop);
  final BusRoute route;
  final int stop;

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final today = [
      for (final m in route.departs)
        if (dayPlus(now, 0, m) case final at when at.isAfter(now)) at,
    ];
    final list = today.isEmpty
        ? [for (final m in route.departs.take(3)) dayPlus(now, 1, m)]
        : today;
    final way = Duration(minutes: route.stops[stop].minute);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (today.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text('No more buses today. Tomorrow:', style: T.body.tint(context.hues.inkSoft)),
          ),
        for (final at in list)
          Fact(
            Fmt.time(at),
            stop == 0
                ? route.stops.last.name
                : '${route.stops[stop].name} ${Fmt.time(at.add(way))}',
          ),
      ],
    );
  }
}
