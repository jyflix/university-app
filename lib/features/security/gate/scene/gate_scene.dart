import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:flutter/scheduler.dart';

import '../../../../core/core.dart';
import '../callers.dart';
import '../queue.dart';
import 'banyan.dart';
import 'boom.dart';
import 'crowd.dart';
import 'gate_back.dart';
import 'gate_layout.dart';
import 'traffic.dart';

/// Banyan Gate from the side of the booth, at the hour it is. Whoever is first
/// in [callers] stands at the bar, the others behind.
///
/// Hand it somebody in [passing] and the bar goes up, they walk through, and
/// the bar comes down behind them.
class GateScene extends StatefulWidget {
  const GateScene({
    super.key,
    required this.clear,
    required this.callers,
    this.passing,
    this.sentAway,
    this.alarm = false,
    this.entry,
    this.more = 0,
    this.onThrough,
    this.onPick,
    this.onMore,
    this.onRattle,
  });

  /// Where the headline ends.
  final double clear;
  final List<Caller> callers;
  final Caller? passing;

  /// Somebody who is not let in. They walk back down the road.
  final Caller? sentAway;

  /// Whether the red lamp is on and turns.
  final bool alarm;

  /// The newest line in the gate book. A new one sends that person through the
  /// wicket.
  final GateEntry? entry;

  /// How many wait besides [callers]. A note on the tree says so.
  final int more;
  final ValueChanged<Caller>? onThrough;

  /// Called with whoever was touched in the queue.
  final ValueChanged<Caller>? onPick;
  final VoidCallback? onMore;

  /// Called when somebody tries to pull the locked bar up.
  final VoidCallback? onRattle;

  @override
  State<GateScene> createState() => _GateSceneState();
}

class _GateSceneState extends State<GateScene> with TickerProviderStateMixin {
  late final _lift = AnimationController.unbounded(vsync: this)..addListener(_knock);
  late final _alarm = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
    value: widget.alarm ? 1 : 0,
  );
  late final Ticker _ticker = createTicker(_tick);
  final _crowd = Crowd();
  final _brushed = ValueNotifier<double?>(null);
  Duration _last = Duration.zero;
  GateLayout? _gate;
  bool _falling = false, _touched = false;
  double _pull = 0;
  int _lane = 0;

  @override
  void didUpdateWidget(GateScene old) {
    super.didUpdateWidget(old);
    if (old.alarm != widget.alarm) {
      context.calm ? _alarm.value = widget.alarm ? 1 : 0 : _alarm.animateTo(widget.alarm ? 1 : 0);
    }
    if (_gate == null) return;
    if (widget.sentAway case final caller? when old.sentAway?.key != caller.key) {
      _crowd[caller.key]?.leaves = true;
    }
    if (widget.passing case final caller? when old.passing?.key != caller.key) _open(caller);
    if (widget.entry case final e? when old.entry?.id != e.id) _wicket(e);
    _place();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _lift.dispose();
    _alarm.dispose();
    _crowd.dispose();
    _brushed.dispose();
    super.dispose();
  }

  void _tick(Duration now) {
    final dt = math.min(.05, (now - _last).inMicroseconds / 1e6);
    _last = now;
    _crowd.step(dt);
    if (!_crowd.walking) _ticker.stop();
  }

  void _walk() {
    if (_ticker.isActive || !_crowd.walking) return;
    _last = Duration.zero;
    _ticker.start();
  }

  /// Gives everybody in the queue their place. The first one gets the bar.
  void _place({bool jump = false}) {
    final gate = _gate!;
    final still = jump || context.calm;
    final seen = <String>{};
    var inside = 0, outside = 0;
    for (final (i, c) in widget.callers.indexed) {
      if (c.key == widget.passing?.key || c.key == widget.sentAway?.key) continue;
      seen.add(c.key);
      // Nobody steps up before the one ahead is through.
      final to = i == 0 && widget.passing == null
          ? gate.bar(inside: c.out)
          : gate.behind(c.out ? inside++ : outside++, inside: c.out);
      final w = _crowd[c.key];
      if (w == null) {
        final fresh = Walker(
          face: c.face,
          seed: c.seed,
          at: still ? to : gate.from(inside: c.out),
          paper: c.paper.day,
          bag: c.seed % 3 == 0 ? const Color(0xFF8D5A3A) : null,
        );
        _crowd.add(c.key, fresh);
        if (!still) fresh.go([to]);
      } else if (still) {
        w.jump(to);
      } else if ((w.goal.at - to.at).distance > .5) {
        w.go([to]);
      }
    }
    for (final id in _crowd.ids.toList()) {
      final w = _crowd[id]!;
      if (seen.contains(id) || w.leaves || id.startsWith('ge-')) continue;
      if (id == widget.passing?.key) continue;
      // Whoever has left the queue walks back to where they came from.
      if (still) {
        _crowd.remove(id);
      } else {
        w
          ..leaves = true
          ..go([gate.from(inside: w.spot.inside)]);
      }
    }
    if (widget.sentAway case final gone?) {
      final w = _crowd[gone.key];
      if (w != null && still) {
        _crowd.remove(gone.key);
      } else if (w != null && !w.walking) {
        w.go(gate.back);
      }
    }
    _crowd.changed();
    _walk();
  }

  Future<void> _open(Caller caller) async {
    final gate = _gate!;
    if (context.calm) {
      _crowd.remove(caller.key);
      afterFrame(this, () => widget.onThrough?.call(caller));
      return;
    }
    _falling = false;
    _touched = false;
    // Heavy at first, then the weight on the short end does the work.
    _lift.animateWith(
      SpringSimulation(
        const SpringDescription(mass: 1, stiffness: 46, damping: 6.6),
        _lift.value,
        1,
        0,
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 520));
    if (!mounted) return;
    final w = _crowd[caller.key];
    if (w == null) {
      _close();
      widget.onThrough?.call(caller);
      return;
    }
    w
      ..leaves = true
      ..go(gate.through(out: caller.out))
      ..onArrive = () {
        if (mounted) widget.onThrough?.call(caller);
      };
    _walk();
    await Future<void>.delayed(Duration(milliseconds: caller.out ? 1500 : 1800));
    if (mounted) _close();
  }

  void _close() {
    _falling = true;
    _lift.animateWith(
      SpringSimulation(
        const SpringDescription(mass: 1, stiffness: 52, damping: 7),
        _lift.value,
        0,
        -.2,
      ),
    );
  }

  /// Runs while the bar moves. It brushes the leaves on its way up and lands in
  /// the fork with a thud on its way down.
  void _knock() {
    if (!_falling && !_touched && _lift.value > .93) {
      _touched = true;
      _brushed.value = Ambient.of(context).value;
    }
    if (_falling && _lift.value <= 0) {
      _falling = false;
      Buzz.thud(context);
    }
  }

  void _wicket(GateEntry e) {
    if (context.calm || e.gate != University.mainGate || e.personId == null || e.note.isNotEmpty) {
      return;
    }
    if (_crowd.ids.where((id) => id.startsWith('ge-')).length > 2) return;
    final who = context.campus.people.byId(e.personId!);
    final way = _gate!.passer(into: e.into, lane: _lane++ % 3);
    _crowd.add(
      e.id,
      Walker(
          face: who.face,
          seed: stableHash(who.id),
          at: way.first,
          bag: stableHash(who.id).isEven ? const Color(0xFF3B3350) : null,
        )
        ..leaves = true
        ..go(way.sublist(1)),
    );
    _walk();
  }

  bool _onBar(Offset at) {
    final g = _gate!;
    return widget.onRattle != null &&
        widget.passing == null &&
        at.dx > g.pivot.dx - g.boom &&
        at.dx < g.pivot.dx + 20 &&
        (at.dy - g.pivot.dy).abs() < 22;
  }

  void _drag(DragUpdateDetails d) {
    _pull += -d.delta.dy;
    _lift.value = .1 * (1 - math.exp(-math.max(0, _pull) / 60));
  }

  void _letGo(Offset _) {
    final pulled = _pull;
    _pull = 0;
    if (pulled > 6) widget.onRattle?.call();
    if (context.calm) {
      _lift.value = 0;
    } else {
      _close();
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final hour = now.hour + now.minute / 60;
    final dim = context.hues.dark ? .22 : 0.0;
    final tone = SkyTone.at(hour, dim: dim);
    final lit = GateLayout.lamplit(tone);
    final time = Ambient.of(context);
    final guard = context.campus.people.persona(Role.security).face;
    return LayoutBuilder(
      builder: (context, box) {
        final gate = GateLayout(box.biggest, widget.clear);
        if (_gate != gate) {
          final before = _gate;
          _gate = gate;
          // When only the height changed, those who walk go on walking. Otherwise
          // everybody is put in their place at once.
          if (before != null && before.w == gate.w && _crowd.walking) {
            _crowd.stretch(1, gate.floor - before.floor);
          } else {
            _place(jump: true);
          }
        }
        Widget layer(CustomPainter painter) => Positioned.fill(
          child: RepaintBoundary(child: CustomPaint(painter: painter)),
        );
        return EagerDrag(
          catches: _onBar,
          onMove: _drag,
          onEnd: _letGo,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: Sky(hour: hour, dim: dim, clouds: 3, horizon: .72, peak: .2),
              ),
              layer(CampusBeyond(gate, tone, hour)),
              layer(CrowdPainter(_crowd, lit, time, inside: true)),
              layer(GateFront(gate, tone, guard)),
              layer(BoomPainter(gate, lit, _lift, _alarm, time)),
              layer(CrowdPainter(_crowd, lit, time, inside: false)),
              layer(TrafficPainter(gate, tone, time)),
              layer(BanyanRoots(gate, tone, time, _brushed)),
              layer(BanyanCrown(gate, tone)),
              ..._names(gate),
              Positioned(
                left: gate.trunk.dx,
                top: gate.trunk.dy,
                child: Swap(
                  child: SizedBox.fromSize(
                    key: ValueKey(widget.more > 0),
                    size: MoreNote.size,
                    child: widget.more > 0
                        ? MoreNote(widget.more, tone: lit, onTap: () => widget.onMore?.call())
                        : null,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  /// A badge on everyone who waits. Whoever stands at the bar is named above.
  List<Widget> _names(GateLayout gate) {
    var inside = 0, outside = 0;
    final free = widget.passing == null;
    return [
      for (final (i, c) in widget.callers.indexed)
        if (c.key != widget.passing?.key && c.key != widget.sentAway?.key)
          if (i == 0 && free
                  ? gate.bar(inside: c.out)
                  : gate.behind(c.out ? inside++ : outside++, inside: c.out)
              case final s)
            Positioned(
              key: ValueKey(c.key),
              left: s.at.dx - 50,
              top: s.at.dy - s.tall,
              width: 100,
              height: s.tall,
              child: Center(
                child: Press(
                  onTap: () => i == 0 && free ? context.openLink(c.link) : widget.onPick?.call(c),
                  label: '${c.name}, ${c.out ? 'going out' : 'coming in'}, ${Fmt.time(c.due)}',
                  hint: i == 0 && free ? 'Opens the pass' : 'Calls them to the bar',
                  child: SizedBox(
                    width: math.max(44, s.tall * .5),
                    height: s.tall,
                    // Worn on the chest: a name must not hide the face.
                    child: i == 0 && free
                        ? null
                        : Padding(
                            padding: EdgeInsets.only(top: s.tall * .43),
                            child: OverflowBox(
                              minWidth: 0,
                              minHeight: 0,
                              maxWidth: 110,
                              maxHeight: 60,
                              alignment: Alignment.topCenter,
                              child: ExcludeSemantics(child: _Tag(c, timed: s.tall > 112)),
                            ),
                          ),
                  ),
                ),
              ),
            ),
    ];
  }
}

class _Tag extends StatelessWidget {
  const _Tag(this.caller, {required this.timed});
  final Caller caller;

  /// Whether there is room for the time below the name.
  final bool timed;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: caller.paper.of(context),
      borderRadius: BorderRadius.circular(4),
    ),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(7, 3, 7, 3),
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 74),
              child: Text(
                caller.short,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: T.tiny.weight(700).copyWith(height: 1.1).tint(Hues.slipInk),
              ),
            ),
            if (timed)
              Text(
                Fmt.time(caller.due),
                maxLines: 1,
                style: T.tiny.size(11.5).copyWith(height: 1.1).tint(Hues.slipInkSoft),
              ),
          ],
        ),
      ),
    ),
  );
}
