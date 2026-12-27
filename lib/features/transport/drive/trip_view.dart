import '../../../core/core.dart';
import '../big_button.dart';
import '../walk/walk_page.dart';
import 'dash.dart';
import 'delay_sheet.dart';
import 'road_scene.dart';
import 'stop_line.dart';

/// One run of one bus. Whoever drives it gets one large button for the next
/// thing to do; everybody else can only watch, and call the driver.
///
/// It is the first tab of a driver, and a page of its own for the other buses.
class TripView extends StatefulWidget {
  const TripView(this.routeId, {super.key});
  final String routeId;

  @override
  State<TripView> createState() => _TripViewState();
}

class _TripViewState extends State<TripView> {
  final _dash = GlobalKey<DashState>();

  /// The key of the button that calls the driver, so that it stays the same
  /// button when the row around it is built again.
  final _call = GlobalKey();
  TransitStore get _transit => context.campus.transit;

  /// How many were on the bus when it last came to a stop. Null when that
  /// happened while this page was not open.
  int? _riders;

  /// The run that is over, as long as the bus is still on its way back to the
  /// Bus Bay. Null at any other time.
  ({int? riders, int delay, DateTime at})? _over;

  void _walk() => context.push(const WalkPage());

  void _arrive() {
    Buzz.thud(context);
    _riders = _transit.trip(widget.routeId).onBoard.length;
    _transit.arrive(widget.routeId);
  }

  void _park() {
    Buzz.tap(context);
    setState(
      () => _over = (
        riders: _riders,
        delay: _transit.trip(widget.routeId).delay,
        at: context.campus.clock.now,
      ),
    );
    _transit.park(widget.routeId);
  }

  void _home() {
    if (_over == null) return;
    Buzz.thud(context);
    setState(() => _over = null);
  }

  void _board(Person p) {
    Buzz.tap(context);
    _transit.board(widget.routeId, p.id, on: true);
  }

  @override
  Widget build(BuildContext context) {
    final transit = context.watch<TransitStore>();
    context.watch<JobStore>();
    final now = context.watchNow();
    final route = transit.route(widget.routeId);
    final trip = transit.trip(route.id);
    // The scene reports when the bus is back. With reduced motion it does not
    // drive, so the bus counts as back at once; otherwise after a minute at the
    // latest.
    if (_over case final run? when context.calm || now.difference(run.at).inMinutes > 0) {
      _over = null;
    }
    final mine = route.driverId == context.me.id;
    final hour = now.hour + now.minute / 60;
    final tone = SkyTone.at(hour, dim: context.hues.dark ? .22 : 0);
    final says = _say(transit, route, trip, now, mine);
    final headline = SceneTitle(
      says.line,
      above: '${route.name}, ${route.bus}',
      below: says.below,
      ink: tone.ink,
      size: wheelSize,
      oneLine: true,
    );
    // Riders only wait at the Bus Bay on the day the bus leaves.
    final soon = trip.status == TripStatus.parked && sameDay(transit.nextDeparture(route.id), now);
    final queue = soon
        ? [
            for (final p in transit.riders(route.id))
              if (!trip.onBoard.contains(p.id)) p,
          ]
        : const <Person>[];
    final scene = RoadScene(
      route: route,
      trip: lookOf(transit, route.id),
      hour: hour,
      clear: SceneTitle.clearOf(context, headline),
      queue: queue,
      onBoard: mine ? _board : null,
      onHome: _home,
    );
    final over = ModalRoute.canPopOf(context) ?? false;
    final children = [
      const SizedBox(height: 4),
      if (mine) ..._controls(transit, route, trip) else _Driver(route, call: _call),
      const SectionHead('The stops'),
      StopLine(route: route, trip: trip),
      if (!over) const _OtherBuses(),
    ];
    return SceneHome(
      title: over ? '${route.name}, ${route.bus}' : 'Drive',
      height: 470,
      ink: tone.barInk,
      headline: headline,
      scene: scene,
      children: children,
    );
  }

  ({String line, String below}) _say(
    TransitStore transit,
    BusRoute route,
    Trip trip,
    DateTime now,
    bool mine,
  ) {
    if (_over case final run?) {
      return (
        line: 'Back to the bay',
        below: 'The run is done, ${run.delay > 0 ? '${run.delay} min late' : 'on time'}',
      );
    }
    switch (trip.status) {
      case TripStatus.parked:
        final bad = transit.faults(route.id).firstOrNull;
        if (bad != null) {
          final job = context.campus.jobs.all.where((j) => j.id == trip.repairs[bad]).firstOrNull;
          return (
            line: 'Waits for a repair',
            below: job == null ? bad : (job.open ? job.title : '${job.title}. Try it now.'),
          );
        }
        final next = transit.nextDeparture(route.id);
        final below = !mine
            ? 'Waits at the Bus Bay'
            : (transit.checksDone(route.id)
                  ? 'All checked. Turn the key.'
                  : 'Walk round the bus first');
        if (transit.leaves(route.id)) return (line: 'Time to leave', below: below);
        return (
          line: sameDay(next, now)
              ? 'Leaves at ${Fmt.timeShort(next)}'
              : 'Next run at ${Fmt.timeShort(next)} tomorrow',
          below: trip.delay > 0 ? '${trip.delay} min late. ${trip.delayWhy}' : below,
        );
      case TripStatus.finished:
        return (
          line: 'End of the line',
          below: trip.delay > 0
              ? 'At ${route.stops.last.name}, ${trip.delay} min late'
              : 'At ${route.stops.last.name}, on time',
        );
      case TripStatus.running:
        final next = transit.nextStop(route.id)!;
        final min = transit.minutesToStop(route.id, trip.leg + 1);
        final below = trip.delay > 0 ? '${trip.delay} min late. ${trip.delayWhy}' : 'On time';
        if (trip.legProgress >= 1) {
          return (line: 'Pull in at ${next.name.replaceAll(' ', '\u00A0')}', below: below);
        }
        return (
          line: min == 0 ? '${next.name} now' : '${next.name} in\u00A0$min\u00A0min',
          below: below,
        );
    }
  }

  List<Widget> _controls(TransitStore transit, BusRoute route, Trip trip) {
    if (_over case final run?) return [_Done(run.riders, transit.nextDeparture(route.id))];
    final ready = transit.checksDone(route.id);
    return switch (trip.status) {
      TripStatus.parked => [
        if (!ready) ...[
          BigButton('Walk round the bus', icon: Icons.directions_walk_rounded, onTap: _walk),
          const SizedBox(height: 14),
        ],
        Dash(
          key: _dash,
          ready: ready,
          fuel: (transit.fuel[route.id] ?? 0) / 160,
          onStart: () => transit.start(route.id),
          onLocked: () => say(
            context,
            'Locked until you have walked round',
            icon: Icons.lock_rounded,
            paper: Paper.canary,
          ),
        ),
        if (ready)
          CampusButton(
            'Turn the key for me',
            tone: Tone.ghost,
            onTap: () => _dash.currentState?.turn(),
          ),
      ],
      TripStatus.running => [
        BigButton(
          'We are at ${transit.nextStop(route.id)!.name}',
          icon: Icons.where_to_vote_rounded,
          onTap: _arrive,
        ),
        const SizedBox(height: 10),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: CampusButton(
                  'Running late',
                  icon: Icons.schedule_rounded,
                  tone: Tone.quiet,
                  onTap: () => reportLate(context, route),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: CampusButton(
                  'Get help',
                  icon: Icons.sos_rounded,
                  tone: Tone.quiet,
                  onTap: () => context.openLink(const AppLink(LinkKind.sos)),
                ),
              ),
            ],
          ),
        ),
      ],
      TripStatus.finished => [
        BigButton('Park the bus', icon: Icons.local_parking_rounded, onTap: _park),
      ],
    };
  }
}

/// How many people rode along and when the next run begins. It stands in place
/// of the buttons while the bus drives back.
class _Done extends StatelessWidget {
  const _Done(this.riders, this.next);
  final int? riders;
  final DateTime next;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 92),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(switch (riders) {
          null => 'Everyone is off',
          0 => 'Nobody rode along',
          final n => '${Fmt.plural(n, 'person', 'people')} rode with you',
        }, style: T.title),
        const SizedBox(height: 4),
        Text(
          'The next run leaves ${Fmt.at(next, context.watchNow())}.',
          style: T.lead.tint(context.hues.inkSoft),
        ),
      ],
    ),
  );
}

/// Who drives it, for a bus that is not yours.
class _Driver extends StatelessWidget {
  const _Driver(this.route, {required this.call});
  final BusRoute route;
  final Key call;

  @override
  Widget build(BuildContext context) {
    final p = context.campus.people.byId(route.driverId);
    return CampusRow(
      leading: FaceAvatar.of(p),
      title: p.name,
      sub: p.title,
      rule: false,
      onTap: () => context.showPerson(p),
      trailing: RoundButton(
        Icons.call_rounded,
        key: call,
        label: 'Call ${p.first}',
        onTap: () => context.call(p),
      ),
    );
  }
}

/// The buses of the other drivers, and where each of them is.
class _OtherBuses extends StatelessWidget {
  const _OtherBuses();

  @override
  Widget build(BuildContext context) {
    final transit = context.watch<TransitStore>();
    final others = [
      for (final r in TransitStore.routes)
        if (r.driverId != context.me.id) r,
    ];
    return Column(
      children: [
        const SectionHead('The other buses'),
        for (final (i, r) in others.indexed)
          CampusRow(
            leading: FaceAvatar.of(context.campus.people.byId(r.driverId)),
            title: '${r.name}, ${r.bus}',
            sub: switch (transit.trip(r.id)) {
              Trip(status: TripStatus.running, :final delay) =>
                '${transit.nextStop(r.id)?.name} is next${delay > 0 ? ', $delay min late' : ''}',
              Trip(status: TripStatus.finished) => 'At ${r.stops.last.name}',
              _ => 'At the Bus Bay',
            },
            trailing: Icon(Icons.chevron_right_rounded, color: context.hues.inkFaint),
            onTap: () => context.openLink(AppLink(LinkKind.trip, r.id)),
            rule: i < others.length - 1,
          ),
      ],
    );
  }
}
