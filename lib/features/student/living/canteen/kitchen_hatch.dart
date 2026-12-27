import 'dart:async';
import 'dart:math' as math;

import '../../../../core/core.dart';
import '../room/room_tag.dart';
import 'kitchen_painter.dart';
import 'send_route.dart';

/// The picture of the kitchen while it works on one order. The bell rings once
/// when the food is ready.
///
/// With a [tray], the order has just been paid for: the tray lands on the ledge
/// and goes over the counter to the cook. Then [onIn] is called.
class KitchenHatch extends StatefulWidget {
  const KitchenHatch(this.order, {super.key, required this.tray, required this.onIn});
  final Order order;

  /// The size of the tray that is flying in from the menu, or null when none is.
  final Size? tray;
  final VoidCallback onIn;

  @override
  State<KitchenHatch> createState() => _KitchenHatchState();
}

class _KitchenHatchState extends State<KitchenHatch> with TickerProviderStateMixin {
  final _motion = KitchenMotion();
  final _moved = ValueNotifier(0);
  final _ink = TagInk();
  late final _arrive = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );
  late final _serve = AnimationController(vsync: this, duration: const Duration(milliseconds: 760));
  late final _ring = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
    value: 1,
  );
  final _beats = <Timer>[];
  bool _begun = false;

  /// Whether the tray has reached the cook, so that it is not drawn any more.
  bool _in = false;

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
    if (widget.tray == null || context.calm) {
      _arrive.value = 1;
      if (widget.tray != null) WidgetsBinding.instance.addPostFrameCallback((_) => widget.onIn());
      return;
    }
    _motion.arrive = 0;
    _after(SendRoute.flight.inMilliseconds, () => Buzz.tap(context));
    _arrive.forward().whenComplete(() {
      if (!mounted) return;
      setState(() => _in = true);
      widget.onIn();
    });
  }

  void _after(int ms, VoidCallback f) =>
      _beats.add(Timer(Duration(milliseconds: ms), () => mounted ? f() : null));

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
    final kitchen = Semantics(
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
            rail: [
              for (final x in canteen.rail)
                if (x.status == OrderStatus.placed ||
                    x.id == o.id && x.status == OrderStatus.cooking)
                  (number: x.token, mine: x.id == o.id),
            ],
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
    final tray = widget.tray;
    if (tray == null || _in) return kitchen;
    return Stack(
      children: [
        kitchen,
        Positioned.fill(
          child: _over(FlyingTray(child: SentTray(o.lines, size: tray)), tray),
        ),
      ],
    );
  }

  /// Moves the [landed] tray off the ledge, over the counter and down to the cook.
  Widget _over(Widget landed, Size tray) => AnimatedBuilder(
    animation: _arrive,
    child: landed,
    builder: (context, landed) {
      final t = ((_arrive.value - .63) / .24).clamp(0.0, 1.0);
      final hop = math.sin(math.min(t, .45) / .45 * math.pi / 2),
          down = Curves.easeInQuad.transform(((t - .45) / .55).clamp(0.0, 1.0));
      return ClipRect(
        clipper: const _AboveCounter(),
        clipBehavior: t > .4 ? Clip.hardEdge : Clip.none,
        child: Padding(
          padding: const EdgeInsets.only(bottom: KitchenPainter.ledge),
          child: Align(
            alignment: Alignment.bottomCenter,
            child: FractionallySizedBox(
              widthFactor: .6,
              child: Transform.translate(
                offset: Offset(0, -34 * hop + 120 * down),
                child: Transform.scale(
                  scale: 1 - .16 * hop,
                  alignment: Alignment.bottomCenter,
                  child: AspectRatio(aspectRatio: tray.aspectRatio, child: landed),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

/// Hides the part of the tray that is behind the counter already.
class _AboveCounter extends CustomClipper<Rect> {
  const _AboveCounter();

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(0, 0, size.width, size.height - KitchenPainter.ledge - 14);

  @override
  bool shouldReclip(_AboveCounter old) => false;
}
