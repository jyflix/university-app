import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';

import '../../../core/core.dart';
import '../orders.dart';
import 'kitchen_layout.dart';
import 'kitchen_life_painter.dart';
import 'kitchen_light.dart';
import 'kitchen_room_painter.dart';
import 'kitchen_world.dart';
import 'ticket_art.dart';

/// The Annapurna kitchen as Joseph sees it. Tickets hang on the rail under the
/// hood and swing. Pull one down and it is cooked, pull it off the stove and it
/// is ready, pull it off the counter and it is gone.
class KitchenScene extends StatefulWidget {
  const KitchenScene({super.key, required this.orders, required this.clear, required this.hour, required this.now, required this.served, required this.onStep, this.onOpen, this.scroll, this.hint = false});

  /// Live orders. More than one may be in any place.
  final List<Order> orders;

  /// Where the headline ends. The rail hangs below it.
  final double clear;
  final double hour;
  final DateTime now;

  /// Handed over today: the pile on the spike.
  final int served;

  /// A ticket was pulled to its next place.
  final ValueChanged<Order> onStep;

  /// A ticket was tapped.
  final ValueChanged<Order>? onOpen;

  /// The page around it, for fingers that land on a ticket but want to scroll.
  final ScrollController? scroll;

  /// Shows that tickets can be pulled.
  final bool hint;

  @override
  State<KitchenScene> createState() => _KitchenSceneState();
}

enum _Drag { none, undecided, rail, ticket, page }

class _KitchenSceneState extends State<KitchenScene> with SingleTickerProviderStateMixin {
  late final KitchenWorld _world = KitchenWorld(this, onLand: _landed);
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

  void _landed(Ticket t) {
    if (!mounted) return;
    if (t.at == OrderStatus.ready) {
      _world.ring();
      Buzz.thud(context);
    } else {
      Buzz.tap(context);
    }
  }

  bool _catches(Offset at) {
    final l = _layout;
    if (l == null) return false;
    final band = at.dy > l.rail - 14 && at.dy < l.rail + l.ticket.height && widget.orders.any((o) => o.status == OrderStatus.placed);
    return band || _onBell(at) || _world.ticketAt(at) != null;
  }

  bool _onBell(Offset at) => (at - _layout!.bell + const Offset(0, 12)).distance < 30;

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
        _page = widget.scroll?.position.drag(DragStartDetails(globalPosition: d.globalPosition), () => _page = null);
      } else {
        _drag = _Drag.ticket;
      }
    }
    switch (_drag) {
      case _Drag.rail:
        _world.slide(d.delta.dx, _finger);
      case _Drag.page:
        _page?.update(DragUpdateDetails(globalPosition: d.globalPosition, delta: Offset(0, d.delta.dy), primaryDelta: d.delta.dy));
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
        if (_onBell(_from)) {
          _world.ring();
          Buzz.thud(context);
        } else if (t != null) {
          widget.onOpen?.call(t.order);
        }
      case _Drag.rail:
        _world.fling(speed.dx);
      case _Drag.page:
        _page?.end(DragEndDetails(velocity: Velocity(pixelsPerSecond: Offset(0, speed.dy)), primaryVelocity: speed.dy));
        _page = null;
      case _Drag.ticket:
        if (t == null || t.goes) return;
        // Changing your mind means carrying it back up.
        final far = (_finger - _from).dy > (t.hangs ? _layout!.ticket.height * .55 : 20);
        final through = t.loose && (far || speed.dy > 500) && speed.dy > -500;
        _world.drop(speed);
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
        o.id: (words: TicketWords(o, widget.now, allergy: dangersIn(campus, o.lines.keys, o.personId).isNotEmpty), dishes: dishesOf(campus.canteen, o), done: shouldBeDone(campus.canteen, o, widget.now)),
    };
    return LayoutBuilder(builder: (context, box) {
      final layout = _layout = KitchenLayout(box.biggest, widget.clear);
      _world.fit(layout);
      return Stack(fit: StackFit.expand, children: [
        RepaintBoundary(child: CustomPaint(painter: KitchenRoomPainter(layout, light))),
        EagerDrag(
          catches: _catches,
          onStart: _start,
          onMove: _move,
          onEnd: _end,
          child: RepaintBoundary(
            child: CustomPaint(
              painter: KitchenLifePainter(world: _world, layout: layout, light: light, look: look, ink: _ink, plates: _plates, served: widget.served, hint: widget.hint && !context.calm, time: Ambient.of(context)),
              child: const SizedBox.expand(),
            ),
          ),
        ),
        for (final (i, o) in widget.orders.indexed) _spoken(context, o, i, layout),
      ]);
    });
  }

  /// The same three actions for screen readers, where each ticket hangs.
  Widget _spoken(BuildContext context, Order o, int i, KitchenLayout l) {
    final same = [for (final x in widget.orders) if (x.status == o.status) x]..sort(oldestFirst);
    final k = same.indexOf(o), n = math.max(3, same.length);
    final at = switch (o.status) {
      OrderStatus.placed => Rect.fromCenter(center: Offset(l.slot(k, same.length), l.rail + l.ticket.height / 2), width: l.ticket.width, height: l.ticket.height),
      OrderStatus.cooking => Rect.fromCenter(center: Offset(l.burner(k, n), l.stove), width: 56, height: 56),
      _ => Rect.fromCenter(center: Offset(l.place(k, n), l.counter + 12), width: 56, height: 48),
    };
    final canteen = context.campus.canteen;
    final what = [for (final e in o.lines.entries) '${e.value} ${canteen.dish(e.key).name}'].join(', ');
    return Positioned.fromRect(
      key: ValueKey(o.id),
      rect: at,
      child: IgnorePointer(
        child: Semantics(
          button: true,
          container: true,
          label: 'Token ${o.token}. $what. ${o.status.spot}, ${widget.now.difference(o.placedAt).inMinutes} minutes old',
          onTap: widget.onOpen == null ? null : () => widget.onOpen!(o),
          customSemanticsActions: {CustomSemanticsAction(label: o.status.step): () => widget.onStep(o)},
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}
