import 'dart:async';

import '../../../../core/core.dart';
import '../room/room_tag.dart';
import 'kitchen_painter.dart';

/// The kitchen while it works on one order. When [fresh], the tray slides in
/// first and [onIn] follows. The bell rings once when the food is ready.
class KitchenHatch extends StatefulWidget {
  const KitchenHatch(this.order, {super.key, required this.fresh, required this.onIn});
  final Order order;
  final bool fresh;
  final VoidCallback onIn;

  @override
  State<KitchenHatch> createState() => _KitchenHatchState();
}

class _KitchenHatchState extends State<KitchenHatch> with TickerProviderStateMixin {
  final _motion = KitchenMotion();
  final _moved = ValueNotifier(0);
  final _ink = TagInk();
  late final _arrive = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500));
  late final _serve = AnimationController(vsync: this, duration: const Duration(milliseconds: 760));
  late final _ring = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400), value: 1);
  final _beats = <Timer>[];
  bool _begun = false;

  @override
  void initState() {
    super.initState();
    for (final c in [_arrive, _serve, _ring]) {
      c.addListener(_copy);
    }
    if (widget.order.status == OrderStatus.ready) _serve.value = 1;
  }

  void _copy() {
    _motion
      ..arrive = _arrive.value
      ..serve = Curves.easeOutCubic.transform(_serve.value)
      ..ring = _ring.value;
    _moved.value++;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_begun) return;
    _begun = true;
    if (!widget.fresh || context.calm) {
      _arrive.value = 1;
      if (widget.fresh) WidgetsBinding.instance.addPostFrameCallback((_) => widget.onIn());
      return;
    }
    _motion.arrive = 0;
    _after(1050, () => Buzz.tap(context));
    _arrive.forward().whenComplete(widget.onIn);
  }

  void _after(int ms, VoidCallback f) => _beats.add(Timer(Duration(milliseconds: ms), () => mounted ? f() : null));

  @override
  void didUpdateWidget(KitchenHatch old) {
    super.didUpdateWidget(old);
    final ready = widget.order.status == OrderStatus.ready;
    if (ready == (_serve.value > 0 && !_serve.isDismissed)) return;
    if (context.calm) {
      _serve.value = ready ? 1 : 0;
    } else if (ready) {
      _serve.forward();
      _after(420, () {
        Buzz.thud(context);
        _ring.forward(from: 0);
      });
    } else {
      _serve.reverse();
    }
  }

  @override
  void dispose() {
    for (final b in _beats) {
      b.cancel();
    }
    _arrive.dispose();
    _serve.dispose();
    _ring.dispose();
    _moved.dispose();
    _ink.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final canteen = context.watch<CanteenStore>();
    final o = widget.order;
    final cook = context.campus.people.persona(Role.cafeteria);
    return Semantics(
      image: true,
      label: switch (o.status) {
        OrderStatus.placed => 'The kitchen. Token ${o.token} hangs on the rail.',
        OrderStatus.cooking => 'The kitchen. ${cook.first} is cooking.',
        OrderStatus.ready => 'The kitchen. Your food is on the ledge.',
        _ => 'The kitchen.',
      },
      child: RepaintBoundary(
        child: CustomPaint(
          size: const Size(double.infinity, KitchenPainter.height),
          painter: KitchenPainter(
            status: o.status,
            dishes: o.lines.keys.toList(),
            rail: [for (final x in canteen.rail) if (x.status != OrderStatus.ready) (number: x.token, mine: x.id == o.id, cooking: x.status == OrderStatus.cooking)],
            cook: cook.face,
            dark: context.hues.dark,
            motion: _motion,
            time: Ambient.of(context),
            ink: _ink,
            moved: _moved,
          ),
        ),
      ),
    );
  }
}
