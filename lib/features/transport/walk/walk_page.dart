import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/physics.dart';

import '../../../core/core.dart';
import '../big_button.dart';
import '../bus/bus_sides.dart';
import 'box_bus.dart';
import 'check_card.dart';
import 'checks.dart';
import 'fuel_gauge.dart';

/// The walk round the bus before a run. Swipe to walk on; tap a part to say
/// whether it is fine. The key only turns when every part is. The page is the
/// Bus tab of a driver, and also opens from the Drive tab.
class WalkPage extends StatefulWidget {
  const WalkPage({super.key, this.toFuel = false});

  /// Whether the page scrolls down to the fuel pump when it opens.
  final bool toFuel;

  @override
  State<WalkPage> createState() => _WalkPageState();
}

class _WalkPageState extends State<WalkPage> with TickerProviderStateMixin {
  late final BusRoute _route = TransitStore.routes.firstWhere(
    (r) => r.driverId == context.me.id,
    orElse: () => TransitStore.routes.first,
  );
  late final _sides = BusSides(_route.bus, _route.name);
  late Check? _at = _next(null);
  late final _turn = AnimationController.unbounded(vsync: this, value: (_at?.side.turn ?? 0) + .13);
  late final AnimationController _poke = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..addListener(() => _part.value = (part: _part.value.part, t: _poke.value));
  final _part = ValueNotifier<Poke>((part: null, t: 0));
  final _fuel = GlobalKey();
  Timer? _toPump;

  /// The part on the card while it waits for a repair. When the repair has been
  /// tried and the part is fine, the walk goes on.
  Check? _waits;

  /// You always stop a little past the middle of a side, in quarter turns, so
  /// that the bus is seen at an angle and does not look flat.
  static const _slant = .13;

  TransitStore get _transit => context.campus.transit;

  @override
  void initState() {
    super.initState();
    if (!widget.toFuel) return;
    _toPump = Timer(const Duration(milliseconds: 550), () {
      if (_fuel.currentContext case final fuel?) {
        unawaited(
          Scrollable.ensureVisible(
            fuel,
            alignment: .4,
            duration: context.motion(Moves.settle),
            curve: Moves.ease,
          ),
        );
      }
    });
  }

  @override
  void dispose() {
    _toPump?.cancel();
    _turn.dispose();
    _poke.dispose();
    _part.dispose();
    _sides.dispose();
    super.dispose();
  }

  /// The next part that is not ticked as fine, going on from [after] and round
  /// to the start. Null when all of them are.
  Check? _next(Check? after) {
    final all = Check.all;
    final checks = context.campus.transit.trip(_route.id).checks;
    final from = after == null ? 0 : all.indexOf(after) + 1;
    return [...all.skip(from), ...all.take(from)].where((c) => checks[c.name] != true).firstOrNull;
  }

  void _walkTo(double turn, {double speed = 0}) {
    if (context.calm) {
      _turn.value = turn;
    } else {
      _turn.animateWith(
        SpringSimulation(
          const SpringDescription(mass: 1, stiffness: 60, damping: 14),
          _turn.value,
          turn,
          speed,
        ),
      );
    }
  }

  /// The turn to walk to for [side], on the shorter way round.
  double _to(Side side) {
    final target = side.turn + _slant;
    return target + ((_turn.value - target) / 4).round() * 4;
  }

  void _look(Check c, {bool walk = true}) {
    setState(() => _at = c);
    if (walk) _walkTo(_to(c.side));
    _part.value = (part: c, t: 0);
    if (!context.calm) _poke.forward(from: 0);
  }

  void _drag(DragUpdateDetails d) => _turn.value -= d.delta.dx / 230;

  void _release(DragEndDetails d) {
    final speed = -(d.primaryVelocity ?? 0) / 230;
    final quarter = (_turn.value - _slant + speed * .22).round();
    _walkTo(quarter + _slant, speed: speed.clamp(-6, 6));
    final side = Side.values[quarter % 4];
    final checks = _transit.trip(_route.id).checks;
    final here = [
      for (final c in Check.all)
        if (c.side == side) c,
    ];
    if (_at != null && here.isNotEmpty && !here.contains(_at)) {
      Buzz.tick(context);
      setState(() => _at = here.where((c) => checks[c.name] != true).firstOrNull ?? here.first);
    }
  }

  void _fine(Check c) {
    Buzz.thud(context);
    final all = Check.all, again = _transit.checksDone(_route.id);
    _transit.check(_route.id, c.name, ok: true);
    // When everything was fine already, this is a second round just to look: it
    // goes through the parts in order and ends at the last one.
    final next = again && c != all.last ? all[all.indexOf(c) + 1] : _next(c);
    setState(() => _at = next);
    if (next != null) return _look(next);
    PetalBurst.fire(context, Flowers.morningGlory);
    _walkTo(_to(Side.door));
  }

  void _wrong(Check c, String fault) {
    Buzz.thud(context);
    _transit.fault(_route.id, c.name, fault, by: context.me.id);
    say(
      context,
      'Asked for a repair. The riders know.',
      icon: Icons.build_rounded,
      paper: Paper.buff,
    );
  }

  @override
  Widget build(BuildContext context) {
    final transit = context.watch<TransitStore>();
    final jobs = context.watch<JobStore>();
    final now = context.watchNow();
    final hour = now.hour + now.minute / 60;
    final tone = SkyTone.at(hour, dim: context.hues.dark ? .22 : 0);
    final trip = transit.trip(_route.id);
    final all = Check.all;
    final fine = all.where((c) => trip.checks[c.name] == true).length;
    final bad = all.where((c) => trip.checks[c.name] == false).firstOrNull;
    final done = transit.checksDone(_route.id);
    // A new run starts with nothing looked at.
    final at = _at ?? (done ? null : _next(null));
    if (at != null && at == _waits && trip.checks[at.name] == true) {
      afterFrame(this, () => _fine(at));
    }
    _waits = at != null && trip.checks[at.name] == false ? at : null;
    final over = ModalRoute.canPopOf(context) ?? false;
    final (line, below) = switch (null) {
      _ when done => (
        'Fit to drive',
        trip.status == TripStatus.running
            ? 'Looked at before it left'
            : (over ? 'The key turns now' : 'The key on Drive turns now'),
      ),
      _ when bad != null => ('Not fit to drive', '${bad.name} first'),
      _ when fine == 0 => ('Walk round it', '${all.length} things to look at. Swipe to walk on.'),
      _ => ('${all.length - fine} to go', '$fine looked at. Swipe to walk on.'),
    };
    // On a short phone the line with the route and the bus is left out, so that
    // the answers below stay in sight. The number is painted on the bus anyway.
    final short = MediaQuery.sizeOf(context).height < 680;
    final headline = SceneTitle(
      line,
      above: short ? null : '${_route.name}, ${_route.bus}',
      below: below,
      ink: tone.ink,
      size: wheelSize,
      oneLine: true,
    );
    final clear = SceneTitle.clearOf(context, headline);
    final scene = _scene(tone, hour, clear, trip);
    final children = [
      SizedBox(height: short ? 2 : 14),
      Resize(
        child: Swap(
          child: at == null
              ? _Done(key: const ValueKey('done'), over: over, onAgain: () => _look(all.first))
              : CheckCard(
                  key: ValueKey(at),
                  check: at,
                  state: trip.checks[at.name],
                  repair: jobs.all.where((j) => j.id == trip.repairs[at.name]).firstOrNull,
                  onFine: () => _fine(at),
                  onWrong: (f) => _wrong(at, f),
                ),
        ),
      ),
      SectionHead('Fuel', key: _fuel),
      FuelGauge(litres: transit.fuel[_route.id] ?? 0, onFill: (l) => transit.refuel(_route.id, l)),
      const SizedBox(height: 10),
      Text(
        'The pump is only played here. No fuel moves.',
        textAlign: TextAlign.center,
        style: T.small.tint(context.hues.inkSoft),
      ),
    ];
    return SceneHome(
      title: over ? 'Walk round' : 'Bus',
      height: 440,
      ink: tone.barInk,
      headline: headline,
      scene: scene,
      children: children,
    );
  }

  Widget _scene(SkyTone tone, double hour, double clear, Trip trip) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onHorizontalDragStart: (_) => _turn.stop(),
    onHorizontalDragUpdate: _drag,
    onHorizontalDragEnd: _release,
    onHorizontalDragCancel: () => _walkTo((_turn.value - _slant).round() + _slant),
    child: Semantics(
      container: true,
      onIncrease: () => _walkTo((_turn.value - _slant).round() + 1 + _slant),
      onDecrease: () => _walkTo((_turn.value - _slant).round() - 1 + _slant),
      value: Side.values[(_turn.value - _slant).round() % 4].label,
      increasedValue: 'Walk on',
      decreasedValue: 'Walk back',
      label: 'The bus',
      child: Stack(
        fit: StackFit.expand,
        children: [
          Sky(
            hour: hour,
            dim: context.hues.dark ? .22 : 0,
            horizon: .6,
            peak: .05,
            seed: 3,
            clouds: 2,
            sun: !(hour > sunrise && hour < 9.6 || hour > 15.4 && hour < 17.9),
          ),
          RepaintBoundary(child: CustomPaint(painter: _YardPainter(tone, clear, _turn))),
          LayoutBuilder(
            builder: (context, box) => AnimatedBuilder(
              animation: _turn,
              builder: (context, _) {
                final view = BusView(box.biggest, clear, _turn.value);
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    RepaintBoundary(
                      child: CustomPaint(
                        painter: BoxBusPainter(
                          view: view,
                          art: _sides,
                          tone: tone,
                          time: Ambient.of(context),
                          poke: _part,
                          driver: context.me.face,
                        ),
                      ),
                    ),
                    for (final c in Check.all)
                      if (view.facing(c.side) > .55) _marker(c, view, trip),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    ),
  );

  Widget _marker(Check c, BusView view, Trip trip) {
    final at = view.spot(c.side, c.at);
    return Positioned(
      left: at.dx - 28,
      top: at.dy - 28,
      child: Opacity(
        opacity: ((view.facing(c.side) - .55) / .25).clamp(0, 1),
        child: Press(
          onTap: () {
            Buzz.tap(context);
            _look(c, walk: false);
          },
          give: .85,
          selected: _at == c,
          label:
              '${c.name}, ${switch (trip.checks[c.name]) {
                true => 'fine',
                false => 'something is wrong',
                null => 'not looked at',
              }}',
          child: _Ring(on: _at == c, state: trip.checks[c.name]),
        ),
      ),
    );
  }
}

/// A ring on a part of the bus. It pulses until somebody has looked, then it
/// becomes a green tick or a red exclamation mark.
class _Ring extends StatelessWidget {
  const _Ring({required this.on, required this.state});
  final bool on;
  final bool? state;

  @override
  Widget build(BuildContext context) {
    final color = switch (state) {
      true => const Color(0xFF1B7F4C),
      false => Hues.stampRed,
      null => const Color(0xFF0A79AB),
    };
    return SizedBox(
      width: 56,
      height: 56,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (state == null)
            LivePaint(of: (on, color), size: const Size.square(56), (canvas, size, time) {
              final c = size.center(Offset.zero);
              final wave = (time * .7) % 1;
              final ring = Paint()..style = PaintingStyle.stroke;
              if (on) {
                canvas.drawCircle(
                  c,
                  13 + wave * 14,
                  ring
                    ..strokeWidth = 3
                    ..color = Colors.white.withValues(alpha: 1 - wave),
                );
              }
              canvas
                ..drawCircle(
                  c,
                  on ? 14 : 10,
                  ring
                    ..strokeWidth = 6.5
                    ..color = Colors.white,
                )
                ..drawCircle(
                  c,
                  on ? 14 : 10,
                  ring
                    ..strokeWidth = 3.6
                    ..color = color,
                );
            })
          else
            Appear(
              key: ValueKey(state),
              from: Offset.zero,
              scale: .2,
              curve: Moves.bouncy,
              child: Container(
                width: on ? 36 : 30,
                height: on ? 36 : 30,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 3),
                ),
                child: Icon(
                  state! ? Icons.check_rounded : Icons.priority_high_rounded,
                  size: 19,
                  color: Colors.white,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Shown when everything is ticked. If the page was opened from the Drive tab,
/// its button leads back there; otherwise it starts another round.
class _Done extends StatelessWidget {
  const _Done({super.key, required this.over, required this.onAgain});
  final bool over;
  final VoidCallback onAgain;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('All ${Check.all.length} looked at, all fine.', style: T.title.size(24)),
      const SizedBox(height: 14),
      if (over)
        CampusButton(
          'Back to the wheel',
          icon: Icons.key_rounded,
          onTap: () => Navigator.of(context).maybePop(),
        )
      else
        CampusButton(
          'Walk round once more',
          icon: Icons.directions_walk_rounded,
          tone: Tone.quiet,
          onTap: onAgain,
        ),
    ],
  );
}

/// What stands around the Bus Bay. It moves the other way as you walk.
class _YardPainter extends CustomPainter {
  _YardPainter(this.tone, this.clear, this.turn) : super(repaint: turn);
  final SkyTone tone;
  final double clear;
  final Animation<double> turn;

  @override
  void paint(Canvas canvas, Size size) {
    final ground = size.height - 98;
    paintHills(canvas, size, tone, y: ground - 8, seed: 3, layers: 2);
    canvas.drawRect(
      Rect.fromLTRB(0, ground - 14, size.width, size.height),
      Paint()..color = tone.on(const Color(0xFF6FA85C)),
    );
    final around = size.width * 1.35;
    final tall = math.min(size.height * .28, ground - clear);
    for (var i = 0; i < 8; i++) {
      final x = (i * around / 2 - turn.value * around) % (around * 4) - around * .4;
      if (x > size.width + 150) continue;
      final base = Offset(x, ground);
      switch (i % 4) {
        case 0:
          paintGulmohar(canvas, base, tall * .95, tone, seed: i + 2);
        case 1:
          paintBlock(
            canvas,
            Rect.fromLTWH(x - 80, ground - tall * .62, 160, tall * .62),
            tone,
            const Block(wall: Color(0xFFF1B98C), floors: 2, bays: 6, arches: true, seed: 4),
            far: .08,
          );
        case 2:
          paintTree(canvas, base, tall * .7, tone, far: .1, seed: i);
        default:
          paintBlock(
            canvas,
            Rect.fromLTWH(x - 60, ground - tall * .5, 120, tall * .5),
            tone,
            const Block(wall: Color(0xFF8CC5BC), floors: 2, bays: 4, seed: 6),
            far: .08,
          );
      }
    }
  }

  @override
  bool shouldRepaint(_YardPainter old) => old.tone != tone || old.clear != clear;
}
