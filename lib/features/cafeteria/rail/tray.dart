import 'dart:math' as math;

import '../../../core/core.dart';
import '../kitchen/kitchen_light.dart';
import '../orders.dart';

/// The steel tray with what the customer has asked for so far: one plate for each
/// dish, with the number on it. Touch a plate to take one off.
class Tray extends StatefulWidget {
  const Tray({super.key, required this.lines, required this.flying, required this.onLess});

  /// How many of each dish they want, in the order they asked.
  final Map<String, int> lines;

  /// How many of these are still in the air.
  final Map<String, int> flying;
  final ValueChanged<Dish> onLess;

  static const plate = 44.0;

  @override
  State<Tray> createState() => TrayState();
}

/// Public, so that the menu can ask for the [spot] a plate flies to.
class TrayState extends State<Tray> {
  double _wide = 0;

  /// The height of the tray, less on a short screen, where the menu needs the
  /// room.
  double get _tall => MediaQuery.sizeOf(context).height < 720 ? 50 : 58;

  /// Dishes that were just taken off, by id, and how far from the left they
  /// stood.
  final _gone = <String, double>{};

  /// The middle of the plate at [i] when there are [n] of them. Many of them
  /// overlap a little.
  Offset _spot(int i, int n) => Offset(
    8 +
        Tray.plate / 2 +
        i * math.min(Tray.plate + 8, (_wide - 20 - Tray.plate) / math.max(1, n - 1)),
    _tall / 2,
  );

  /// The middle of the plate at [i] of [n], on the whole screen.
  Offset spot(int i, int n) =>
      (context.findRenderObject()! as RenderBox).localToGlobal(_spot(i, n));

  @override
  void didUpdateWidget(Tray oldWidget) {
    super.didUpdateWidget(oldWidget);
    final before = oldWidget.lines.keys.toList();
    for (final (i, id) in before.indexed) {
      final lay = oldWidget.lines[id]! > (oldWidget.flying[id] ?? 0);
      if (lay && !widget.lines.containsKey(id) && !context.calm) {
        _gone[id] = _spot(i, before.length).dx;
      }
    }
    widget.lines.keys.forEach(_gone.remove);
  }

  @override
  Widget build(BuildContext context) {
    final canteen = context.watch<CanteenStore>();
    final light = KitchenLight(12, dark: context.hues.dark);
    final ids = widget.lines.keys.toList();
    Widget at(double x, {required Key key, required Widget child}) => AnimatedPositioned(
      key: key,
      duration: context.motion(Moves.brisk),
      curve: Moves.ease,
      left: x - Tray.plate / 2 - 3,
      width: Tray.plate + 6,
      top: 0,
      height: _tall,
      child: child,
    );
    return Semantics(
      container: true,
      label: ids.isEmpty ? 'The tray is empty' : 'On the tray',
      child: SizedBox(
        height: _tall,
        child: CustomPaint(
          painter: _TrayPainter(light),
          child: LayoutBuilder(
            builder: (context, box) {
              _wide = box.maxWidth;
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  for (final (i, id) in ids.indexed)
                    at(
                      _spot(i, ids.length).dx,
                      key: ValueKey(id),
                      child: _Plate(
                        canteen.dish(id),
                        widget.lines[id]! - (widget.flying[id] ?? 0),
                        onTap: () => widget.onLess(canteen.dish(id)),
                      ),
                    ),
                  for (final MapEntry(key: id, value: x) in _gone.entries)
                    at(
                      x,
                      key: ValueKey('$id gone'),
                      child: _Leaving(id, onGone: () => setState(() => _gone.remove(id))),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// One plate on the tray. It bounces when another one lands on it.
class _Plate extends StatelessWidget {
  const _Plate(this.dish, this.n, {required this.onTap});
  final Dish dish;
  final int n;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    if (n <= 0) return const SizedBox.expand();
    final h = context.hues;
    return Press(
      onTap: onTap,
      give: .86,
      label: '$n ${dishInside(dish)}',
      hint: 'Takes one off',
      child: TweenAnimationBuilder<double>(
        key: ValueKey(n),
        tween: Tween(begin: 1.24, end: 1),
        duration: context.motion(Moves.settle),
        curve: Moves.bouncy,
        builder: (context, scale, child) => Transform.scale(scale: scale, child: child),
        child: Stack(
          alignment: Alignment.center,
          children: [
            DishPicture(dish.id, size: Tray.plate),
            // The number is on the left, where the next plate does not cover it.
            if (n > 1)
              Positioned(
                left: 0,
                bottom: 4,
                child: Container(
                  constraints: const BoxConstraints(minWidth: 21, minHeight: 21),
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: ShapeDecoration(color: h.bloom, shape: const StadiumBorder()),
                  alignment: Alignment.center,
                  child: ExcludeSemantics(
                    child: Text(
                      '$n',
                      textScaler: TextScaler.noScaling,
                      style: T.figureSmall.size(13).tint(h.onBloom),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A plate that is lifted off the tray.
class _Leaving extends StatelessWidget {
  const _Leaving(this.id, {required this.onGone});
  final String id;
  final VoidCallback onGone;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: IgnorePointer(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: Moves.brisk,
        onEnd: onGone,
        builder: (context, t, child) => Transform.translate(
          offset: Offset(0, -46 * Curves.easeOutCubic.transform(t)),
          child: Opacity(opacity: 1 - t * t, child: child),
        ),
        child: Center(child: DishPicture(id, size: Tray.plate)),
      ),
    ),
  );
}

class _TrayPainter extends CustomPainter {
  _TrayPainter(this.light);
  final KitchenLight light;

  @override
  void paint(Canvas canvas, Size size) {
    final box = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(17));
    final well = box.deflate(5);
    final fill = Paint();
    canvas
      ..drawRRect(box.shift(const Offset(0, 3)), fill..color = const Color(0x24101028))
      ..drawRRect(box, fill..color = light.on(KitchenLight.steelMid))
      ..drawRRect(box.deflate(1.4), fill..color = light.on(KitchenLight.steelShine))
      ..drawRRect(well.inflate(1.2), fill..color = light.on(KitchenLight.steelMid))
      ..drawRRect(well, fill..color = light.on(KitchenLight.steel))
      ..save()
      ..clipRRect(well);
    fill.color = light.on(KitchenLight.steelShine).withValues(alpha: .7);
    for (final (x, wide) in const [(.5, .13), (.67, .03), (.9, .05)]) {
      canvas.drawPath(
        Path()..addPolygon([
          Offset(size.width * x + 16, 0),
          Offset(size.width * (x + wide) + 16, 0),
          Offset(size.width * (x + wide) - 16, size.height),
          Offset(size.width * x - 16, size.height),
        ], true),
        fill,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_TrayPainter old) => old.light != light;
}

/// A layer over the page for the plates that fly from the menu to the tray.
class PlatesInTheAir extends StatefulWidget {
  const PlatesInTheAir({super.key});

  @override
  State<PlatesInTheAir> createState() => PlatesInTheAirState();
}

/// Public, so that the menu can [toss] a plate.
class PlatesInTheAirState extends State<PlatesInTheAir> {
  final _plates = <({int n, String id, Offset from, Offset to, VoidCallback onLand})>[];
  int _count = 0;

  /// Throws a plate from one spot on the screen to another, and calls [onLand]
  /// when it arrives.
  void toss(String id, {required Offset from, required Offset to, required VoidCallback onLand}) {
    final box = context.findRenderObject()! as RenderBox;
    setState(
      () => _plates.add((
        n: _count++,
        id: id,
        from: box.globalToLocal(from),
        to: box.globalToLocal(to),
        onLand: onLand,
      )),
    );
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: Stack(
        fit: StackFit.expand,
        children: [
          for (final p in _plates)
            TweenAnimationBuilder<double>(
              key: ValueKey(p.n),
              tween: Tween(begin: 0, end: 1),
              duration: Duration(milliseconds: 340 + ((p.to - p.from).distance * .32).round()),
              onEnd: () {
                setState(() => _plates.remove(p));
                p.onLand();
              },
              builder: (context, t, child) {
                // A throw: up a little, then down faster and faster.
                final top = Offset(
                  p.from.dx + (p.to.dx - p.from.dx) * .5,
                  math.min(p.from.dy, p.to.dy) - 90,
                );
                final at = p.from * ((1 - t) * (1 - t)) + top * (2 * t * (1 - t)) + p.to * (t * t);
                final high = math.sin(math.pi * t);
                return CustomSingleChildLayout(
                  delegate: _At(at),
                  child: Transform.rotate(
                    angle: high * .5 * (p.to.dx < p.from.dx ? -1 : 1),
                    child: Transform.scale(
                      scale: 1 + (Tray.plate / _big - 1) * t + .12 * high,
                      child: child,
                    ),
                  ),
                );
              },
              child: DishPicture(p.id, size: _big),
            ),
        ],
      ),
    ),
  );

  static const _big = 72.0;
}

/// Puts the middle of its child on a point.
class _At extends SingleChildLayoutDelegate {
  const _At(this.at);
  final Offset at;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) => constraints.loosen();

  @override
  Offset getPositionForChild(Size size, Size childSize) => at - childSize.center(Offset.zero);

  @override
  bool shouldRelayout(_At old) => old.at != at;
}
