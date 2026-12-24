import '../../../core/core.dart';
import '../big_button.dart';
import '../fit_title.dart';
import '../walk/walk_page.dart';
import 'dash.dart';
import 'delay_sheet.dart';
import 'road_scene.dart';
import 'stop_line.dart';

/// One run of one bus. For whoever drives it, everything needed on the road is
/// one large button; for everybody else it is a window to look through.
///
/// It is the first tab of a driver, and with [pushed] a page of its own.
class TripView extends StatefulWidget {
  const TripView(this.routeId, {super.key, this.pushed = false});
  final String routeId;
  final bool pushed;

  @override
  State<TripView> createState() => _TripViewState();
}

class _TripViewState extends State<TripView> {
  final _dash = GlobalKey<DashState>();
  TransitStore get _transit => context.campus.transit;

  void _walk() => context.push(const WalkPage(pushed: true));

  void _arrive() {
    Buzz.thud(context);
    _transit.arrive(widget.routeId);
  }

  void _board(Person p) {
    Buzz.tap(context);
    _transit.board(widget.routeId, p.id, on: true);
  }

  @override
  Widget build(BuildContext context) {
    final transit = context.watch<TransitStore>();
    final now = context.watchNow();
    final route = transit.route(widget.routeId);
    final trip = transit.trip(route.id);
    final mine = route.driverId == context.me.id;
    final hour = now.hour + now.minute / 60;
    final ink = SkyTone.at(hour, dim: context.hues.dark ? .22 : 0).ink;
    final says = _say(transit, route, trip, now, mine);
    final height = SceneHome.heightOf(context, 470);
    final headline = fitTitle(context, height: height, room: 158, of: (size) => SceneTitle(says.line, above: '${route.name}, ${route.bus}', below: says.below, ink: ink, size: size));
    final queue = trip.status == TripStatus.parked ? [for (final p in transit.riders(route.id)) if (!trip.onBoard.contains(p.id)) p] : const <Person>[];
    final scene = RoadScene(route: route, trip: lookOf(transit, route.id), hour: hour, clear: SceneTitle.clearOf(context, headline), queue: queue, onBoard: mine ? _board : null);
    final start = trip.startedAt ?? transit.nextDeparture(route.id);
    final children = [
      const SizedBox(height: 4),
      if (mine) ..._controls(transit, route, trip) else _Driver(route),
      const SectionHead('The stops'),
      StopLine(route: route, trip: trip, start: start),
      if (!widget.pushed) const _OtherBuses(),
    ];
    if (widget.pushed) {
      return ScenePage(title: '${route.name}, ${route.bus}', headline: IgnorePointer(child: headline), ink: ink, height: 470, picture: 0, scene: (_, _) => scene, children: children);
    }
    return SceneHome(title: 'Drive', height: 470, ink: ink, headline: IgnorePointer(child: headline), scene: scene, children: children);
  }

  ({String line, String below}) _say(TransitStore transit, BusRoute route, Trip trip, DateTime now, bool mine) {
    switch (trip.status) {
      case TripStatus.parked:
        final next = transit.nextDeparture(route.id);
        final bad = [for (final c in TransitStore.checklist) if (trip.checks[c] == false) c];
        final below = !mine ? 'Waits at the Bus Bay' : (bad.isNotEmpty ? 'Not before this is fixed: ${bad.first.toLowerCase()}' : (transit.checksDone(route.id) ? 'All checked. Turn the key.' : 'Walk round the bus first'));
        return (line: sameDay(next, now) ? 'Leaves at ${Fmt.timeShort(next)}' : 'Next run at ${Fmt.timeShort(next)} tomorrow', below: below);
      case TripStatus.finished:
        return (line: 'End of the line', below: trip.delay > 0 ? 'At ${route.stops.last.name}, ${trip.delay} min late' : 'At ${route.stops.last.name}, on time');
      case TripStatus.running:
        final next = transit.nextStop(route.id)!;
        final min = transit.minutesToStop(route.id, trip.leg + 1);
        final below = trip.delay > 0 ? '${trip.delay} min late. ${trip.delayWhy}' : 'On time';
        if (trip.legProgress >= 1) return (line: 'Pull in at ${next.name.replaceAll(' ', '\u00A0')}', below: below);
        return (line: min == 0 ? '${next.name} now' : '${next.name} in\u00A0$min\u00A0min', below: below);
    }
  }

  List<Widget> _controls(TransitStore transit, BusRoute route, Trip trip) {
    final ready = transit.checksDone(route.id);
    return switch (trip.status) {
      TripStatus.parked => [
          if (!ready) ...[BigButton('Walk round the bus', icon: Icons.directions_walk_rounded, onTap: _walk), const SizedBox(height: 14)],
          Dash(key: _dash, ready: ready, fuel: (transit.fuel[route.id] ?? 0) / 160, onStart: () => transit.start(route.id), onLocked: () => say(context, 'Locked until you have walked round', icon: Icons.lock_rounded, paper: Paper.canary)),
          if (ready) CampusButton('Turn the key for me', tone: Tone.ghost, onTap: () => _dash.currentState?.turn()),
        ],
      TripStatus.running => [
          BigButton('We are at ${transit.nextStop(route.id)!.name}', icon: Icons.where_to_vote_rounded, onTap: _arrive),
          const SizedBox(height: 10),
          IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(child: CampusButton('Running late', icon: Icons.schedule_rounded, tone: Tone.quiet, onTap: () => reportLate(context, route))),
              const SizedBox(width: 10),
              Expanded(child: CampusButton('Get help', icon: Icons.sos_rounded, tone: Tone.quiet, onTap: () => context.openLink(const AppLink(LinkKind.sos)))),
            ]),
          ),
        ],
      TripStatus.finished => [BigButton('Park the bus', icon: Icons.local_parking_rounded, onTap: () => transit.park(route.id))],
    };
  }
}

/// Who drives it, for a bus that is not yours.
class _Driver extends StatelessWidget {
  const _Driver(this.route);
  final BusRoute route;

  @override
  Widget build(BuildContext context) {
    final p = context.campus.people.byId(route.driverId);
    return CampusRow(
      leading: FaceAvatar.of(p),
      title: p.name,
      sub: p.title,
      rule: false,
      onTap: () => context.showPerson(p),
      trailing: RoundButton(Icons.call_rounded, label: 'Call ${p.first}', onTap: () => context.call(p)),
    );
  }
}

/// Where the colleagues are.
class _OtherBuses extends StatelessWidget {
  const _OtherBuses();

  @override
  Widget build(BuildContext context) {
    final transit = context.watch<TransitStore>();
    final others = [for (final r in TransitStore.routes) if (r.driverId != context.me.id) r];
    return Column(children: [
      const SectionHead('The other buses'),
      for (final (i, r) in others.indexed)
        CampusRow(
          leading: FaceAvatar.of(context.campus.people.byId(r.driverId)),
          title: '${r.name}, ${r.bus}',
          sub: switch (transit.trip(r.id)) {
            Trip(status: TripStatus.running, :final delay) => '${transit.nextStop(r.id)?.name} is next${delay > 0 ? ', $delay min late' : ''}',
            Trip(status: TripStatus.finished) => 'At ${r.stops.last.name}',
            _ => 'At the Bus Bay',
          },
          trailing: Icon(Icons.chevron_right_rounded, color: context.hues.inkFaint),
          onTap: () => context.openLink(AppLink(LinkKind.trip, r.id)),
          rule: i < others.length - 1,
        ),
    ]);
  }
}
