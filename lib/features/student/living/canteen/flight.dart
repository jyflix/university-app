import 'dart:math' as math;

import '../../../../core/core.dart';

/// Lets the picture of a dish fly from the menu onto the tray, in an arc. [to]
/// is asked on every frame, because the tray moves when something else lands on
/// it.
void flyDish(
  BuildContext context,
  String dish, {
  required Rect from,
  required Rect Function() to,
  required VoidCallback onLand,
}) {
  if (context.calm) return onLand();
  final overlay = Overlay.of(context, rootOverlay: true);
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _Flight(
      dish: dish,
      from: from,
      to: to,
      onDone: () {
        entry.remove();
        onLand();
      },
    ),
  );
  overlay.insert(entry);
}

class _Flight extends StatefulWidget {
  const _Flight({required this.dish, required this.from, required this.to, required this.onDone});
  final String dish;
  final Rect from;
  final Rect Function() to;
  final VoidCallback onDone;

  @override
  State<_Flight> createState() => _FlightState();
}

class _FlightState extends State<_Flight> with SingleTickerProviderStateMixin {
  // A longer way takes a little more time.
  late final _c = AnimationController(
    vsync: this,
    duration: Duration(
      milliseconds:
          380 + ((widget.from.center - widget.to().center).distance * .28).round().clamp(0, 260),
    ),
  )..forward().whenComplete(widget.onDone);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: AnimatedBuilder(
      animation: _c,
      child: DishPicture(widget.dish, size: widget.from.width),
      builder: (context, picture) {
        final t = _c.value;
        final to = widget.to();
        // Up first, then down with gravity.
        final lift = math.min(150.0, widget.from.top - 40).clamp(20.0, 150.0);
        final x =
            widget.from.center.dx +
            (to.center.dx - widget.from.center.dx) * Curves.easeInOut.transform(t);
        final fall = to.center.dy - widget.from.center.dy;
        final y = widget.from.center.dy + fall * t * t - lift * 4 * t * (1 - t) * (1 - t * .5);
        final size =
            widget.from.width + (to.width - widget.from.width) * Curves.easeIn.transform(t);
        final swell = 1 + .16 * math.sin(math.pi * math.min(1, t * 1.5));
        return Stack(
          children: [
            Positioned(
              left: x - widget.from.width / 2,
              top: y - widget.from.width / 2,
              child: Transform.rotate(
                angle:
                    math.sin(t * math.pi) * .32 * (to.center.dx > widget.from.center.dx ? 1 : -1),
                child: Transform.scale(scale: size / widget.from.width * swell, child: picture),
              ),
            ),
          ],
        );
      },
    ),
  );
}
