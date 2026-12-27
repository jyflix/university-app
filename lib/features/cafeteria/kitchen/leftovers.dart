import 'dart:math' as math;

import '../../../core/core.dart';
import 'idle_art.dart';
import 'kitchen_layout.dart';
import 'kitchen_light.dart';
import 'ticket_art.dart';

/// What is left on the counter of an order that is over. One that was handed over
/// leaves an empty plate, and a flower with a petal for every point of its
/// rating. A cancelled one leaves its ticket as a ball of paper.
class Leftovers extends StatefulWidget {
  const Leftovers(
    this.order, {
    super.key,
    required this.layout,
    required this.light,
    required this.ink,
    required this.late,
  });
  final Order order;
  final KitchenLayout layout;
  final KitchenLight light;
  final TicketInk ink;

  /// Whether the order has only just ended. The ticket is still on its way out
  /// then, so the leftovers wait a moment.
  final bool late;

  @override
  State<Leftovers> createState() => _LeftoversState();
}

class _LeftoversState extends State<Leftovers> with SingleTickerProviderStateMixin {
  late final _in = AnimationController(vsync: this, duration: const Duration(milliseconds: 2100));
  bool _begun = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_begun) return;
    _begun = true;
    if (context.calm || (!widget.late && widget.order.status == OrderStatus.cancelled)) {
      _in.value = 1;
    } else if (widget.late) {
      Future<void>.delayed(const Duration(milliseconds: 850), () {
        if (mounted) _in.forward();
      });
    } else {
      // Plate and bottle are there already. Only the flower still opens.
      _in.forward(from: .32);
    }
  }

  @override
  void dispose() {
    _in.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final o = widget.order;
    final giver = context.campus.people.find(o.personId)?.role ?? Role.student;
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _LeftoversPainter(
            o.status,
            o.lines.keys.toList(),
            o.rating,
            '${o.token}',
            widget.layout,
            widget.light,
            widget.ink,
            RoleLook.of(giver).bloom,
            _in,
            Ambient.of(context),
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}

class _LeftoversPainter extends CustomPainter {
  _LeftoversPainter(
    this.status,
    this.dishes,
    this.mark,
    this.number,
    this.layout,
    this.light,
    this.ink,
    this.petal,
    this.come,
    this.time,
  ) : super(repaint: Listenable.merge([come, time]));
  final OrderStatus status;
  final List<String> dishes;
  final int? mark;
  final String number;
  final KitchenLayout layout;
  final KitchenLight light;
  final TicketInk ink;
  final Color petal;
  final Animation<double> come;
  final ValueNotifier<double> time;

  @override
  void paint(Canvas canvas, Size size) {
    if (come.value == 0) return;
    status == OrderStatus.cancelled ? _thrown(canvas, size) : _eaten(canvas, size);
  }

  double _part(double from, double to, [Curve curve = Curves.linear]) =>
      Interval(from, to, curve: curve).transform(come.value);

  void _eaten(Canvas canvas, Size s) {
    final deep = s.height - layout.counter;
    final slide = (1 - _part(0, .34, Moves.spring)) * s.width * .7;
    final food = dishes.where((d) => !isDrink(d)).firstOrNull;
    final drinks = dishes.where(isDrink).take(2).toList();
    final plate = Offset(s.width * .36 - slide, layout.counter + deep * .4);
    final wide = math.min(148.0, s.width * .35);
    if (food != null) paintEmptyPlate(canvas, plate, wide, food, light);
    for (final (i, d) in drinks.indexed) {
      final x = food == null
          ? plate.dx + (i - (drinks.length - 1) / 2) * 42
          : plate.dx - wide * .5 - 16 + i * 24;
      paintEmptyGlass(
        canvas,
        Offset(x, layout.counter + deep * (.42 + i * .16)),
        food == null ? 44 : 36,
        d,
        light,
      );
    }
    final up = _part(.1, .36, Moves.bouncy);
    if (up <= 0) return;
    final foot = Offset(s.width * .64, layout.counter + deep * .46);
    canvas
      ..save()
      ..translate(foot.dx, foot.dy)
      ..scale(up)
      ..translate(-foot.dx, -foot.dy);
    paintThanks(
      canvas,
      foot,
      math.min(132, layout.counter - layout.rail - 4),
      mark: mark,
      open: _part(.32, .7),
      fallen: _part(.68, 1),
      t: time.value,
      petal: petal,
      light: light,
    );
    canvas.restore();
  }

  /// The ball of paper. It bounces twice and rolls a little.
  void _thrown(Canvas canvas, Size s) {
    const r = 25.0;
    final deep = s.height - layout.counter;
    final y = layout.counter + deep * .5 - r * .8,
        fall = _part(0, .5, Curves.bounceOut),
        roll = _part(0, .68, Curves.easeOut);
    paintPaperBall(
      canvas,
      Offset(s.width * (.34 + .12 * roll), layout.rail + (y - layout.rail) * fall),
      r,
      -3.4 * (1 - roll),
      number,
      ink,
      light,
    );
  }

  @override
  bool shouldRepaint(_LeftoversPainter old) =>
      old.status != status || old.mark != mark || old.layout != layout || old.light != light;
}
