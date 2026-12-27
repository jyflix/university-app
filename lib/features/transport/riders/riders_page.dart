import '../../../core/core.dart';
import '../big_button.dart';
import 'cabin.dart';
import 'hop.dart';

/// Who is on the bus. The people who usually ride wait on the pavement; tap
/// one and they hop in and sit down.
class RidersPage extends StatefulWidget {
  const RidersPage({super.key});

  @override
  State<RidersPage> createState() => _RidersPageState();
}

class _RidersPageState extends State<RidersPage> {
  final _cabin = GlobalKey();
  final _spots = <String, GlobalKey>{};

  /// The ids of those who are in the air. Until they land they are drawn neither
  /// on the pavement nor in a seat.
  final _flying = <String>{};
  late CabinLayout _layout;
  static const _standing = 84.0;

  late final BusRoute _route = TransitStore.routes.firstWhere(
    (r) => r.driverId == context.me.id,
    orElse: () => TransitStore.routes.first,
  );

  void _move(Person p, int seat, {required bool on, Duration wait = Duration.zero}) {
    if (_flying.contains(p.id)) return;
    // Taken now, because the page may be closed before the rider lands.
    final transit = context.campus.transit;
    void write() => transit.board(_route.id, p.id, on: on);
    final spot = _spots[p.id]?.currentContext?.findRenderObject() as RenderBox?;
    final cabin = _cabin.currentContext?.findRenderObject() as RenderBox?;
    if (context.calm || spot == null || cabin == null) return write();
    final ground = spot.localToGlobal(Offset(spot.size.width / 2, spot.size.height - 4));
    final chair = cabin.localToGlobal(_layout.seat(seat));
    setState(() => _flying.add(p.id));
    if (!on) write();
    Hop.run(
      context,
      face: p.face,
      from: on ? ground : chair,
      to: on ? chair : ground,
      tallFrom: on ? _standing : _layout.tall,
      tallTo: on ? _layout.tall : _standing,
      wait: wait,
      onLand: () {
        if (on) write();
        if (!mounted) return;
        Buzz.tap(context);
        setState(() => _flying.remove(p.id));
      },
    );
  }

  void _everyone(List<Person> riders, Trip trip) {
    var n = 0;
    for (final (i, p) in riders.indexed) {
      if (!trip.onBoard.contains(p.id)) {
        _move(p, i, on: true, wait: Duration(milliseconds: 130 * n++));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final transit = context.watch<TransitStore>();
    final now = context.watchNow();
    final trip = transit.trip(_route.id);
    final riders = transit.riders(_route.id);
    final on = trip.onBoard.length;
    final hour = now.hour + now.minute / 60, dim = context.hues.dark ? .22 : 0.0;
    final tone = SkyTone.at(hour, dim: dim);
    final headline = SceneTitle(
      on == 0
          ? 'Nobody is on yet'
          : (on >= riders.length ? 'All $on are on' : '$on of ${riders.length} are on'),
      above: '${_route.name}, ${_route.bus}',
      below: '${_route.seats - on} of ${_route.seats} seats are free',
      ink: tone.ink,
      size: wheelSize,
      oneLine: true,
    );
    final left = [
      for (final p in riders)
        if (!trip.onBoard.contains(p.id)) p,
    ];
    return SceneHome(
      title: 'Riders',
      height: 424,
      ink: tone.barInk,
      edge: SceneEdge.flat,
      headline: headline,
      scene: LayoutBuilder(
        key: _cabin,
        builder: (context, box) {
          final at = _layout = CabinLayout(
            box.biggest,
            SceneTitle.clearOf(context, headline),
            riders.length,
          );
          final time = Ambient.of(context);
          CustomPaint inside({required bool near}) => CustomPaint(
            size: box.biggest,
            painter: CabinPainter(
              at,
              tone,
              time,
              moving: trip.status == TripStatus.running,
              near: near,
            ),
          );
          Widget seated(int i, Person p) => SceneFigure(
            p.face,
            key: ValueKey(p.id),
            at: at.seat(i),
            height: at.tall,
            seed: stableHash(p.id),
            sitting: true,
            onTap: () => _move(p, i, on: false),
            label: '${p.name} is on board. Let them off',
          );
          final here = [
            for (final (i, p) in riders.indexed)
              if (trip.onBoard.contains(p.id) && !_flying.contains(p.id)) (i, p),
          ];
          return Stack(
            fit: StackFit.expand,
            children: [
              Sky(
                hour: hour,
                dim: dim,
                horizon: .85,
                peak: .05,
                seed: 8,
                clouds: 0,
                sun: hour > 9.6 && hour < 15.4,
              ),
              RepaintBoundary(child: inside(near: false)),
              for (final (i, p) in here)
                if (i.isEven) seated(i, p),
              IgnorePointer(child: RepaintBoundary(child: inside(near: true))),
              for (final (i, p) in here)
                if (i.isOdd) seated(i, p),
            ],
          );
        },
      ),
      children: [
        const SizedBox(height: 18),
        Text(
          left.isEmpty
              ? 'Everyone who usually rides is in their seat. Tap a face to let them off.'
              : 'Tap whoever gets on. Hold a face to call them.',
          style: T.body.size(17).tint(context.hues.inkSoft),
        ),
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (context, box) {
            final across = riders.length > 6 ? 4 : 3;
            return Wrap(
              runSpacing: 10,
              children: [
                for (final (i, p) in riders.indexed)
                  SizedBox(
                    width: box.maxWidth / across,
                    child: _Rider(
                      p,
                      spot: _spots.putIfAbsent(p.id, GlobalKey.new),
                      height: _standing,
                      on: trip.onBoard.contains(p.id) || _flying.contains(p.id),
                      onTap: () => _move(p, i, on: !trip.onBoard.contains(p.id)),
                    ),
                  ),
              ],
            );
          },
        ),
        if (left.isNotEmpty) ...[
          const SizedBox(height: 22),
          BigButton(
            on == 0 ? 'Everyone is here' : 'The rest are here too',
            icon: Icons.groups_rounded,
            onTap: () => _everyone(riders, trip),
          ),
        ],
      ],
    );
  }
}

/// Somebody on the pavement. Once they are on the bus, only a faint figure is
/// left in their place.
class _Rider extends StatelessWidget {
  const _Rider(
    this.person, {
    required this.spot,
    required this.height,
    required this.on,
    required this.onTap,
  });
  final Person person;
  final GlobalKey spot;
  final double height;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    return Press(
      onTap: onTap,
      onLongPress: () => context.showPerson(person),
      selected: on,
      label: person.name,
      hint: on ? 'Lets them off' : 'Lets them on. Hold to call them',
      child: Column(
        children: [
          SizedBox(
            key: spot,
            height: height + 12,
            width: 96,
            child: AnimatedOpacity(
              duration: context.motion(Moves.quick),
              opacity: on ? .16 : 1,
              child: LivePaint(of: (person.id, h), (canvas, size, time) {
                final t = time + stableHash(person.id) % 23 * .7;
                // A patch of light, so that dark hair shows at night.
                canvas
                  ..drawCircle(
                    Offset(size.width / 2, size.height * .46),
                    size.height * .43,
                    Paint()..color = h.dark ? const Color(0xFF4A5F74) : h.well,
                  )
                  ..drawOval(
                    Rect.fromCenter(
                      center: Offset(size.width / 2, size.height - 4),
                      width: 58,
                      height: 9,
                    ),
                    Paint()..color = h.line,
                  );
                paintFigure(
                  canvas,
                  Offset(size.width / 2, size.height - 4),
                  height,
                  person.face,
                  step: 0,
                  lids: t % 3.9 < .15 ? 1 : 0,
                  raise: (t % 9 - 8).clamp(0, 1) * .8,
                );
              }),
            ),
          ),
          const SizedBox(height: 7),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (on)
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: Icon(Icons.event_seat_rounded, size: 18, color: h.bloomText),
                ),
              Flexible(
                child: Text(
                  person.first,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: T.lead.size(18).tint(on ? h.bloomText : h.ink),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
