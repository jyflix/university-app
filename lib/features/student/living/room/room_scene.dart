import 'dart:math' as math;

import 'package:flutter/scheduler.dart';

import '../../../../core/core.dart';
import '../money/gullak_art.dart';
import '../money/gullak_spot.dart';
import 'life_painter.dart';
import 'room_look.dart';
import 'room_painter.dart';
import 'room_tag.dart';

/// The painted room of the student, in the light of the present hour. The things
/// in it show what is in the stores, and a touch on one opens its page.
class RoomScene extends StatefulWidget {
  const RoomScene({
    super.key,
    required this.look,
    this.clear,
    required this.lamp,
    required this.onLamp,
    required this.onOpen,
  });
  final RoomLook look;

  /// Where the headline over the room ends, in pixels from the top.
  final double? clear;
  final bool lamp;
  final ValueChanged<bool> onLamp;
  final ValueChanged<RoomThing> onOpen;

  @override
  State<RoomScene> createState() => RoomSceneState();
}

/// Public, so that the page around the scene can [poke] the fan.
class RoomSceneState extends State<RoomScene> with TickerProviderStateMixin {
  final _motion = RoomMotion();
  final _moved = ValueNotifier(0);
  final _tags = TagInk();
  late final _lamp = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
    value: widget.lamp ? 1 : 0,
  );
  late final AnimationController _poke = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..addListener(() => _set(() => _motion.poke = _poke.value));
  late final AnimationController _coin = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1150),
  )..addListener(() => _set(() => _motion.coin = _coin.isAnimating ? _coin.value : null));
  late final AnimationController _lid = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
    value: _open(widget.look) ? 1 : 0,
  )..addListener(() => _set(() => _motion.lid = Moves.bouncy.transform(_lid.value)));
  late final Ticker _cord = createTicker(_swing);
  Offset _speed = Offset.zero;
  Duration _last = Duration.zero;
  bool _held = false;
  bool _clicked = false;

  /// How far the finger has moved on the lamp cord. Hardly at all counts as a tap.
  double _travel = 0;

  static bool _open(RoomLook l) => l.order == OrderStatus.ready;

  void _set(VoidCallback f) {
    f();
    _moved.value++;
  }

  @override
  void initState() {
    super.initState();
    _motion.lid = _lid.value;
  }

  @override
  void didUpdateWidget(RoomScene oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.lamp != oldWidget.lamp) {
      context.calm
          ? _lamp.value = widget.lamp ? 1 : 0
          : (widget.lamp ? _lamp.forward() : _lamp.reverse());
    }
    if (widget.look.fill > oldWidget.look.fill && !context.calm) {
      _coin.forward(from: 0);
      Future.delayed(const Duration(milliseconds: 830), () => mounted ? Buzz.tap(context) : null);
    }
    if (_open(widget.look) != _open(oldWidget.look)) {
      final to = _open(widget.look) ? 1.0 : 0.0;
      context.calm ? _set(() => _motion.lid = _lid.value = to) : _lid.animateTo(to);
    }
  }

  @override
  void dispose() {
    _lamp.dispose();
    _poke.dispose();
    _coin.dispose();
    _lid.dispose();
    _cord.dispose();
    _tags.dispose();
    _moved.dispose();
    super.dispose();
  }

  /// Makes [thing] wobble. The fan is touched from outside the scene, because
  /// it hangs under the top bar.
  void poke(RoomThing thing) {
    if (context.calm) return;
    _motion.poked = thing;
    _poke.forward(from: 0);
  }

  /// Takes the gullak off the desk, or puts it back, and then it wobbles a little.
  /// This is called while the tree is being built, so it must not use the context.
  void _potAway(bool away) {
    _set(() => _motion.potAway = away);
    if (away) return;
    _motion.poked = RoomThing.gullak;
    _poke.forward(from: 0);
  }

  void _tap(RoomThing thing) {
    poke(thing);
    widget.onOpen(thing);
  }

  void _switch() {
    Buzz.tap(context);
    widget.onLamp(!widget.lamp);
  }

  // The lamp cord: it stretches a little under the finger, clicks once at the
  // end of its travel, and swings back when let go.
  void _pull(Offset by) {
    _held = true;
    final to = _motion.cord + by;
    _set(
      () => _motion.cord = Offset(
        to.dx.clamp(-26, 26),
        to.dy < 0 ? to.dy.clamp(-8, 0) : math.min(to.dy, 34),
      ),
    );
    if (!_clicked && _motion.cord.dy > 15) {
      _clicked = true;
      _switch();
    }
  }

  void _letGo(Offset velocity) {
    _held = _clicked = false;
    if (context.calm) return _set(() => _motion.cord = Offset.zero);
    _speed = Offset(velocity.dx.clamp(-700, 700), velocity.dy.clamp(-500, 500));
    _last = Duration.zero;
    if (!_cord.isActive) _cord.start();
  }

  void _swing(Duration at) {
    final dt = ((at - _last).inMicroseconds / 1e6).clamp(0.0, .032);
    _last = at;
    if (_held) return _cord.stop();
    final c = _motion.cord;
    _speed += Offset(-c.dx * 90 - _speed.dx * 2.2, -c.dy * 420 - _speed.dy * 13) * dt;
    _set(() => _motion.cord = c + _speed * dt);
    if (_motion.cord.distance < .25 && _speed.distance < 4) {
      _set(() => _motion.cord = Offset.zero);
      _cord.stop();
    }
  }

  /// A tap on the cord switches the lamp as well, and the cord swings.
  void _tug() {
    _switch();
    if (context.calm) return;
    _motion.cord = const Offset(1, 16);
    _letGo(const Offset(40, 0));
  }

  @override
  Widget build(BuildContext context) {
    final look = widget.look;
    final inset = MediaQuery.paddingOf(context).top;
    final time = Ambient.of(context);
    return LayoutBuilder(
      builder: (context, box) {
        final plan = RoomPlan(box.biggest, inset, clear: widget.clear);
        final bead = plan.cord + Offset(0, 20 * plan.u);
        return Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fromRect(
              rect: plan.window,
              child: RepaintBoundary(
                child: CustomPaint(painter: _OutsidePainter(look.hour, look.dark ? .2 : 0, time)),
              ),
            ),
            AnimatedBuilder(
              animation: _lamp,
              builder: (context, _) {
                final light = RoomLight(look.hour, dark: look.dark, lamp: _lamp.value);
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    RepaintBoundary(child: CustomPaint(painter: RoomPainter(look, light, plan))),
                    RepaintBoundary(
                      child: CustomPaint(
                        painter: RoomLifePainter(
                          look,
                          light,
                          plan,
                          time,
                          _motion,
                          _tags,
                          moved: _moved,
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
            Positioned.fromRect(
              rect: Alignment.bottomCenter.inscribe(
                gullakSize(plan.pot(look.fill)),
                Rect.fromCenter(center: plan.gullak, width: 0, height: 0),
              ),
              child: GullakSpot(
                tone: (c) => RoomLight(look.hour, dark: look.dark, lamp: _lamp.value).on(c, .8),
                onAway: _potAway,
                reach: box.maxHeight * .5,
              ),
            ),
            for (final (thing, label) in _spots(look))
              Positioned.fromRect(
                rect: plan.target(thing),
                child: Press(
                  label: label,
                  onTap: () => _tap(thing),
                  child: const SizedBox.expand(),
                ),
              ),
            Positioned.fromRect(
              rect: Rect.fromCenter(center: bead, width: 48, height: math.max(56, 62 * plan.u)),
              child: Semantics(
                button: true,
                toggled: widget.lamp,
                label: 'Desk lamp',
                onTap: _tug,
                child: RawGestureDetector(
                  behavior: HitTestBehavior.opaque,
                  excludeFromSemantics: true,
                  // Takes the drag at once. Otherwise the page would scroll.
                  gestures: {
                    EagerPan: GestureRecognizerFactoryWithHandlers<EagerPan>(
                      EagerPan.new,
                      (g) => g
                        ..onStart = ((_) => _travel = 0)
                        ..onUpdate = ((d) {
                          _travel += d.delta.distance;
                          _pull(d.delta);
                        })
                        ..onEnd = ((d) => _travel < 8 ? _tug() : _letGo(d.velocity.pixelsPerSecond))
                        ..onCancel = (() => _letGo(Offset.zero)),
                    ),
                  },
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  static List<(RoomThing, String)> _spots(RoomLook look) {
    String say(String what, RoomThing t) => look.tags[t] == null ? what : '$what: ${look.tags[t]}';
    return [
      if (look.roommate != null) (RoomThing.roommate, '${look.roommate!.name}’s bed'),
      if (look.bills > 0) (RoomThing.bill, say('Bill on the wall', RoomThing.bill)),
      (RoomThing.books, look.books.isEmpty ? 'Bookshelf' : say('Library books', RoomThing.books)),
      (RoomThing.gullak, say('Your wallet', RoomThing.gullak)),
      (RoomThing.tiffin, say('Canteen food', RoomThing.tiffin)),
      if (look.parcels > 0) (RoomThing.parcel, say('Parcel by the door', RoomThing.parcel)),
    ];
  }
}

/// Draws the view from the window: the sky, the hills and a gulmohar tree.
class _OutsidePainter extends CustomPainter {
  _OutsidePainter(this.hour, this.dim, this.time) : super(repaint: time);
  final double hour;
  final double dim;
  final ValueNotifier<double> time;

  @override
  void paint(Canvas canvas, Size size) {
    // Always the same view, whatever the size of the window.
    final k = 165 / size.height;
    final wide = size * k;
    final tone = SkyTone.at(hour, dim: dim);
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..scale(1 / k);
    SkyPainter(
      hour: hour,
      time: time,
      dim: dim,
      clouds: 3,
      horizon: .82,
      peak: .3,
    ).paint(canvas, wide);
    paintHills(canvas, wide, tone, y: wide.height * .84, seed: 5);
    paintBlock(
      canvas,
      Rect.fromLTWH(wide.width * .1, wide.height * .7, wide.width * .42, wide.height * .3),
      tone,
      const Block(wall: Color(0xFFF1B98C), floors: 2, bays: 5, arches: true, seed: 3),
      far: .1,
    );
    paintGulmohar(
      canvas,
      Offset(wide.width * .84, wide.height * 1.06),
      wide.height * .72,
      tone,
      time: time.value,
      seed: 7,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_OutsidePainter old) => old.hour != hour || old.dim != dim;
}
