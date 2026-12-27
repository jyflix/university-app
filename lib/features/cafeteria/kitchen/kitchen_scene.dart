import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';

import '../../../core/core.dart';
import '../orders.dart';
import 'kitchen_layout.dart';
import 'kitchen_life_painter.dart';
import 'kitchen_light.dart';
import 'kitchen_room_painter.dart';
import 'kitchen_world.dart';
import 'leftovers.dart';
import 'ticket.dart';
import 'ticket_art.dart';

/// The canteen kitchen as the cook sees it. Every order is a ticket that hangs
/// on the rail under the hood. Pulled down, it goes on the stove; pulled off the
/// stove, it stands ready on the counter; pulled off the counter, it is handed
/// over.
class KitchenScene extends StatefulWidget {
  const KitchenScene({
    super.key,
    required this.orders,
    this.through,
    required this.clear,
    required this.hour,
    required this.now,
    required this.served,
    required this.onStep,
    this.onOpen,
    this.scroll,
    this.hint = false,
  });

  /// The orders that are not handed over or cancelled yet.
  final List<Order> orders;

  /// An order that has been handed over or cancelled, or null. What is left of
  /// it stands on the counter: an empty plate or a ball of paper.
  final Order? through;

  /// Where the headline ends. The rail hangs below it.
  final double clear;
  final double hour;
  final DateTime now;

  /// How many orders were handed over today. Their stubs pile up on the spike.
  final int served;

  /// Called when a ticket was pulled to its next place. The order itself has to
  /// be moved on by the caller.
  final ValueChanged<Order> onStep;

  /// Called when a ticket was tapped.
  final ValueChanged<Order>? onOpen;

  /// Scrolls the page around the scene, for fingers that land on a ticket but
  /// want to scroll.
  final ScrollController? scroll;

  /// Whether arrows show that tickets can be pulled.
  final bool hint;

  @override
  State<KitchenScene> createState() => _KitchenSceneState();
}

enum _Drag { none, undecided, rail, ticket, page }

class _KitchenSceneState extends State<KitchenScene> with SingleTickerProviderStateMixin, InView {
  late final KitchenWorld _world = KitchenWorld(this, onLand: _landed, onRest: _rested);
  final _ink = TicketInk();
  final _plates = PlateSheet();
  KitchenLayout? _layout;
  bool _begun = false;

  _Drag _drag = _Drag.none;
  Offset _from = Offset.zero;
  Offset _finger = Offset.zero;
  Ticket? _under;
  Drag? _page;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _world.sync(widget.orders, calm: context.calm);
    if (!_begun && !context.calm) afterFrame(this, _world.stir);
    _begun = true;
  }

  @override
  void didUpdateWidget(KitchenScene old) {
    super.didUpdateWidget(old);
    final known = {for (final t in _world.tickets) t.order.id};
    if (widget.orders.any((o) => !known.contains(o.id))) Buzz.tap(context);
    _world.sync(widget.orders, calm: context.calm);
  }

  @override
  void dispose() {
    _world.dispose();
    _ink.dispose();
    _plates.dispose();
    super.dispose();
  }

  @override
  void inView(bool on) => _world.waits = !on;

  void _landed(Ticket t) {
    if (!mounted) return;
    if (t.at == OrderStatus.ready) {
      _world.ring();
      Buzz.thud(context);
    } else {
      Buzz.tap(context);
    }
  }

  /// Builds again once the tickets are still, so that screen readers find them
  /// in their new places.
  void _rested() => setState(() {});

  bool _catches(Offset at) {
    final l = _layout;
    if (l == null) return false;
    final band =
        at.dy > l.rail - 14 &&
        at.dy < l.rail + l.ticket.height &&
        widget.orders.any((o) => o.status == OrderStatus.placed);
    return band || _onBell(at) || _onSign(at) != null || _world.ticketAt(at) != null;
  }

  bool _onBell(Offset at) => (at - _layout!.bell + const Offset(0, 12)).distance < 30;

  /// True for a touch on the right sign, false for the left one, null for
  /// neither.
  bool? _onSign(Offset at) {
    final beyond = _world.beyond, l = _layout!;
    if (beyond.right > 0 && l.sign(right: true).inflate(11).contains(at)) return true;
    if (beyond.left > 0 && l.sign(right: false).inflate(11).contains(at)) return false;
    return null;
  }

  void _turn(bool right) {
    Buzz.tick(context);
    _world.turn(right: right);
    // Without motion everything is there at once.
    if (context.calm) setState(() {});
  }

  void _start(Offset at) {
    _from = _finger = at;
    _under = _world.ticketAt(at);
    _drag = _Drag.undecided;
  }

  void _move(DragUpdateDetails d) {
    _finger = d.localPosition;
    final by = _finger - _from;
    if (_drag == _Drag.undecided) {
      if (by.distance < 7) return;
      final hangs = _under?.hangs ?? true;
      if (hangs && by.dx.abs() > by.dy.abs()) {
        _drag = _Drag.rail;
        _world.pushing = true;
      } else if (by.dy < 0 || _under == null) {
        _drag = _Drag.page;
        _page = widget.scroll?.position.drag(
          DragStartDetails(globalPosition: d.globalPosition),
          () => _page = null,
        );
      } else {
        _drag = _Drag.ticket;
      }
    }
    switch (_drag) {
      case _Drag.rail:
        _world.slide(d.delta.dx, _finger);
      case _Drag.page:
        _page?.update(
          DragUpdateDetails(
            globalPosition: d.globalPosition,
            delta: Offset(0, d.delta.dy),
            primaryDelta: d.delta.dy,
          ),
        );
      case _Drag.ticket:
        final t = _under;
        if (t == null || t.goes) return;
        final was = t.loose;
        if (_world.pull(t, by) && !was) Buzz.tick(context);
      case _Drag.none || _Drag.undecided:
    }
  }

  void _end(Offset speed) {
    final drag = _drag, t = _under;
    _drag = _Drag.none;
    _under = null;
    switch (drag) {
      case _Drag.undecided:
        if (_onSign(_from) case final right?) {
          _turn(right);
        } else if (_onBell(_from)) {
          _world.ring();
          Buzz.thud(context);
        } else if (t != null) {
          widget.onOpen?.call(t.order);
        }
      case _Drag.rail:
        _world.fling(speed.dx);
        if (context.calm) setState(() {});
      case _Drag.page:
        _page?.end(
          DragEndDetails(
            velocity: Velocity(pixelsPerSecond: Offset(0, speed.dy)),
            primaryVelocity: speed.dy,
          ),
        );
        _page = null;
      case _Drag.ticket:
        if (t == null || t.goes) return;
        // A ticket that is carried back up, or flung up, stays where it was.
        final far = (_finger - _from).dy > (t.hangs ? _layout!.ticket.height * .55 : 20);
        final through = t.loose && (far || speed.dy > 500) && speed.dy > -500;
        _world.drop(speed, through: through);
        if (through) widget.onStep(t.order);
      case _Drag.none:
    }
  }

  @override
  Widget build(BuildContext context) {
    final light = KitchenLight(widget.hour, dark: context.hues.dark);
    final campus = context.campus;
    // Orders that just left are still on their way out of the picture.
    final look = <String, TicketLook>{
      for (final o in {...widget.orders, for (final t in _world.tickets) t.order})
        o.id: (
          words: TicketWords(
            o,
            widget.now,
            allergy: dangersIn(campus, o.lines.keys, o.personId).isNotEmpty,
          ),
          dishes: dishesOf(campus.canteen, o),
          done: shouldBeDone(campus.canteen, o, widget.now),
          of: campus.people.find(o.personId)?.face ?? Face(skin: o.token % 5, wear: o.token % 7),
        ),
    };
    return LayoutBuilder(
      builder: (context, box) {
        final layout = _layout = KitchenLayout(box.biggest, widget.clear);
        _world.fit(layout);
        return Stack(
          fit: StackFit.expand,
          children: [
            RepaintBoundary(child: CustomPaint(painter: KitchenRoomPainter(layout, light))),
            EagerDrag(
              catches: _catches,
              onStart: _start,
              onMove: _move,
              onEnd: _end,
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: KitchenLifePainter(
                    world: _world,
                    layout: layout,
                    light: light,
                    look: look,
                    ink: _ink,
                    plates: _plates,
                    served: widget.served,
                    hint: widget.hint && !context.calm,
                    time: Ambient.of(context),
                  ),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
            if (widget.through case final o?)
              Leftovers(
                o,
                key: ValueKey(o.id),
                layout: layout,
                light: light,
                ink: _ink,
                late: _world.tickets.isNotEmpty,
              ),
            for (final t in _world.tickets)
              if (t.order.live) _spoken(context, t),
            for (final (right, n) in [(false, _world.beyond.left), (true, _world.beyond.right)])
              if (n > 0)
                Positioned.fromRect(
                  rect: layout.sign(right: right).inflate(11),
                  child: IgnorePointer(
                    child: Semantics(
                      button: true,
                      label: '$n more on the ${right ? 'right' : 'left'}',
                      hint: 'Pushes the rail along',
                      onTap: () => _turn(right),
                      child: const SizedBox.expand(),
                    ),
                  ),
                ),
          ],
        );
      },
    );
  }

  /// The same three actions for screen readers, where each ticket hangs.
  Widget _spoken(BuildContext context, Ticket t) {
    final o = t.order;
    final canteen = context.campus.canteen;
    final what = [for (final e in o.lines.entries) '${e.value} ${canteen.dish(e.key).name}']
        .join(', ');
    return Positioned.fromRect(
      key: ValueKey(o.id),
      rect: _world.spot(t),
      child: IgnorePointer(
        child: Semantics(
          button: true,
          container: true,
          label:
              'Token ${o.token}. $what. ${o.status.spot}, ${widget.now.difference(o.placedAt).inMinutes} minutes old',
          onTap: widget.onOpen == null ? null : () => widget.onOpen!(o),
          customSemanticsActions: {
            CustomSemanticsAction(label: o.status.step): () => widget.onStep(o),
          },
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}
