import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/physics.dart';

import '../../../../core/core.dart';
import 'box.dart';

/// The parcel shelf in the booth at Banyan Gate. Boxes can be shaken to guess
/// what is in them. A collected one stands open.
class ParcelScene extends StatelessWidget {
  const ParcelScene({super.key, required this.clear, required this.parcels, required this.onOpen});

  /// Where the headline ends, in pixels from the top.
  final double clear;

  /// The parcels on the shelf. One alone is shown large. Of several, the first
  /// three stand next to each other. With none, a cat sleeps there.
  final List<Parcel> parcels;

  /// Called with the box that was touched. Null when there is no page to open,
  /// and a touch shakes the box instead.
  final ValueChanged<Parcel>? onOpen;

  @override
  Widget build(BuildContext context) {
    final light = IndoorLight.of(context);
    final shown = parcels.take(3).toList();
    return LayoutBuilder(
      builder: (context, box) {
        final size = box.biggest;
        final board = size.height - 40;
        final room = board - clear - 34;
        final each = size.width / math.max(1, shown.length);
        final u = math.min(room / 92, each * (shown.length == 1 ? .5 : .66) / 100);
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: LivePaint(
                of: (light, clear, shown.isEmpty),
                (canvas, size, time) =>
                    _shelf(canvas, size, light, board, time, cat: shown.isEmpty),
              ),
            ),
            for (final (i, p) in shown.indexed)
              Positioned(
                key: ValueKey(p.id),
                left: each * i,
                width: each,
                top: clear,
                height: board - clear + 4,
                child: ShakeBox(
                  parcel: p,
                  unit: u,
                  onTap: onOpen == null ? null : () => onOpen!(p),
                ),
              ),
          ],
        );
      },
    );
  }

  void _shelf(
    Canvas c,
    Size size,
    IndoorLight light,
    double board,
    double time, {
    required bool cat,
  }) {
    final p = Paint();
    c.drawRect(Offset.zero & size, p..color = light.wall(const Color(0xFFE9E0FB)));
    // Planks of the wall, below the headline.
    for (var y = clear + 12; y < board; y += 34) {
      c.drawRect(
        Rect.fromLTWH(0, y, size.width, 1.6),
        p..color = light.wall(const Color(0xFFD3C5F2)),
      );
    }
    c
      ..drawRect(
        Rect.fromLTRB(0, board, size.width, board + 13),
        p..color = light.on(const Color(0xFFC98D58)),
      )
      ..drawRect(
        Rect.fromLTRB(0, board + 13, size.width, board + 17),
        p..color = light.on(const Color(0xFFA06A3C)),
      )
      ..drawRect(
        Rect.fromLTRB(0, board + 17, size.width, size.height),
        p..color = light.wall(const Color(0xFF9A86C9)),
      );
    for (final x in [size.width * .13, size.width * .87]) {
      c.drawPath(
        Path()..addPolygon([
          Offset(x - 5, board + 17),
          Offset(x + 5, board + 17),
          Offset(x + 5, size.height),
          Offset(x - 5, size.height),
        ], true),
        p..color = light.on(const Color(0xFFA06A3C)),
      );
    }
    if (cat) _cat(c, Offset(size.width * .54, board), (board - clear) / 130, light, time);
  }

  /// Nothing to collect, so somebody else sleeps on the shelf.
  void _cat(Canvas c, Offset base, double scale, IndoorLight light, double t) {
    final fur = Paint()..color = light.on(const Color(0xFFE8963A));
    final stripe = Paint()
      ..color = light.on(const Color(0xFFC06F22))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    final breath = math.sin(t * 1.5) * 1.6;
    c
      ..save()
      ..translate(base.dx, base.dy)
      ..scale(scale.clamp(.7, 1.1))
      ..drawPath(
        Path()
          ..moveTo(-66, 0)
          ..cubicTo(-70, -40 - breath, -30, -58 - breath, 14, -52 - breath)
          ..cubicTo(56, -46, 76, -26, 72, 0)
          ..close(),
        fur,
      );
    for (final x in const [-18.0, 2.0, 22.0]) {
      c.drawLine(Offset(x, -51 - breath), Offset(x + 5, -36 - breath * .6), stripe);
    }
    // The tail hangs over the edge and twitches.
    final flick = math.sin(t * 2.2) * (math.sin(t * .5) > .3 ? 9 : 2);
    c.drawPath(
      Path()
        ..moveTo(62, -7)
        ..cubicTo(98, -8, 92, 20, 84 + flick, 40),
      Paint()
        ..color = fur.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 12
        ..strokeCap = StrokeCap.round,
    );
    // Head on its paws.
    c
      ..drawPath(
        Path()..addPolygon(const [Offset(-78, -30), Offset(-76, -52), Offset(-60, -40)], true),
        fur,
      )
      ..drawPath(
        Path()..addPolygon(const [Offset(-52, -42), Offset(-38, -53), Offset(-35, -30)], true),
        fur,
      )
      ..drawOval(const Rect.fromLTRB(-82, -44, -32, -4), fur)
      ..drawOval(
        const Rect.fromLTRB(-84, -9, -48, 1),
        Paint()..color = light.on(const Color(0xFFFFE9C9)),
      )
      ..drawOval(
        const Rect.fromLTRB(-68, -21, -48, -8),
        Paint()..color = light.on(const Color(0xFFFFE9C9)),
      );
    final line = Paint()
      ..color = light.on(const Color(0xFF3A2430))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    c
      ..drawArc(const Rect.fromLTRB(-73, -29, -63, -21), .3, 2.5, false, line)
      ..drawArc(const Rect.fromLTRB(-52, -29, -42, -21), .3, 2.5, false, line)
      ..drawOval(
        const Rect.fromLTRB(-60, -21, -55, -17),
        Paint()..color = light.on(const Color(0xFFB4506A)),
      )
      ..restore();
  }
}

/// A parcel with its lilac tag. Drag it sideways to shake it. Without an
/// [onTap], a touch shakes it too.
class ShakeBox extends StatefulWidget {
  const ShakeBox({super.key, required this.parcel, required this.unit, required this.onTap});
  final Parcel parcel;
  final double unit;
  final VoidCallback? onTap;

  @override
  State<ShakeBox> createState() => _ShakeBoxState();
}

class _ShakeBoxState extends State<ShakeBox> with SingleTickerProviderStateMixin {
  late final AnimationController _tilt = AnimationController.unbounded(vsync: this);
  Timer? _hint;

  @override
  void initState() {
    super.initState();
    // A box on its own rocks once, so that you try it too.
    if (widget.onTap == null) {
      _hint = Timer(const Duration(milliseconds: 1100), () {
        if (!context.calm) _swing(2.4);
      });
    }
  }

  void _pull(double dx) {
    _hint?.cancel();
    _tilt.stop();
    final was = _tilt.value;
    _tilt.value = (was + dx * .006).clamp(-.42, .42);
    // A tick, as if something slid across inside the box.
    if (was.sign != _tilt.value.sign || (was * 5).truncate() != (_tilt.value * 5).truncate()) {
      Buzz.tick(context);
    }
  }

  void _drop(double velocity) {
    Buzz.thud(context);
    context.calm ? _tilt.value = 0 : _swing(velocity);
  }

  void _swing(double velocity) => _tilt.animateWith(
    SpringSimulation(
      const SpringDescription(mass: 1, stiffness: 260, damping: 7),
      _tilt.value,
      0,
      velocity,
    ),
  );

  @override
  void dispose() {
    _hint?.cancel();
    _tilt.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.parcel;
    final light = IndoorLight.of(context);
    final name = context.campus.people.byId(p.personId).name;
    final u = widget.unit;
    final box = Packing.of(p).size * u;
    return Semantics(
      button: true,
      label:
          '${p.note.isEmpty ? 'Parcel' : p.note} from ${p.carrier}. ${p.waiting ? 'Waiting' : 'Collected'}',
      onTap: widget.onTap ?? () => _drop(4),
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap ?? () => _drop(4),
        onHorizontalDragUpdate: (d) => _pull(d.delta.dx),
        onHorizontalDragEnd: (d) => _drop((d.velocity.pixelsPerSecond.dx * .004).clamp(-6, 6)),
        onHorizontalDragCancel: () => _drop(0),
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: p.waiting ? 0 : 1),
          duration: context.motion(const Duration(milliseconds: 1100)),
          curve: Curves.easeOutBack,
          builder: (context, open, _) => AnimatedBuilder(
            animation: _tilt,
            builder: (context, _) => LivePaint(of: (p.id, light, open, _tilt.value, u), (
              canvas,
              size,
              time,
            ) {
              final a = _tilt.value;
              final mid = size.width / 2 - 5 * u;
              // It rocks over whichever lower corner is down.
              final pivot = Offset(mid + (a > 0 ? box.width / 2 : -box.width / 2), size.height - 4);
              canvas
                ..drawOval(
                  Rect.fromCenter(
                    center: Offset(mid + 4 * u, size.height - 3),
                    width: box.width * 1.16,
                    height: 9,
                  ),
                  Paint()..color = const Color(0x22120C20),
                )
                ..save()
                ..translate(pivot.dx, pivot.dy)
                ..rotate(a)
                ..translate(-pivot.dx, -pivot.dy);
              paintParcel(
                canvas,
                Offset(mid, size.height - 4),
                u,
                p,
                name,
                light,
                open: open.clamp(0, 1.12),
              );
              _tag(
                canvas,
                Offset(mid + box.width * .3, size.height - 4 - box.height * .8),
                u,
                math.sin(time * 1.3) * .05 - a * .9,
              );
              canvas.restore();
            }),
          ),
        ),
      ),
    );
  }

  /// A small tag on a string, so that the box and its slip belong together.
  void _tag(Canvas c, Offset at, double u, double swing) {
    c
      ..save()
      ..translate(at.dx, at.dy)
      ..rotate(swing)
      ..scale(u)
      ..drawLine(
        Offset.zero,
        const Offset(0, 9),
        Paint()
          ..color = const Color(0xFFFFFFFF)
          ..strokeWidth = 1.2,
      )
      ..drawPath(
        Path()..addPolygon(const [
          Offset(-6, 9),
          Offset(6, 9),
          Offset(9.5, 14),
          Offset(9.5, 37),
          Offset(-9.5, 37),
          Offset(-9.5, 14),
        ], true),
        Paint()..color = Paper.lilac.day,
      )
      ..drawCircle(const Offset(0, 13), 1.8, Paint()..color = const Color(0xFF7A62B8));
    final line = Paint()
      ..color = const Color(0xFF6B5B8F)
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;
    for (final (y, w) in const [(20.0, 5.0), (25.0, 5.0), (30.0, 2.0)]) {
      c.drawLine(Offset(-5, y), Offset(w, y), line);
    }
    c.restore();
  }
}
