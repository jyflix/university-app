import 'dart:math' as math;

import '../../../core/core.dart';

/// The bus from above with every seat in it. Heads are people on board; one of
/// them can be you.
class BusSeats extends StatelessWidget {
  const BusSeats(this.route, {super.key});
  final BusRoute route;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final transit = context.watch<TransitStore>();
    final trip = transit.trip(route.id);
    final me = context.me;
    final on = trip.onBoard.contains(me.id);
    final free = route.seats - trip.onBoard.length;
    final line = switch (trip.onBoard.length) {
      0 => 'Nobody yet. All ${route.seats} seats are free.',
      1 when on => 'Only you, with ${route.seats - 1} free seats.',
      _ => '$free of ${route.seats} seats are free.',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(line, style: T.body.size(16.5)),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, box) {
            final plan = _Plan(Size(box.maxWidth, 104), route.seats);
            // Everyone keeps their seat while others get on and off.
            final taken = <int>{};
            for (final id in trip.onBoard.where((id) => id != me.id)) {
              var s = stableHash(id) % route.seats;
              while (s == _mine || !taken.add(s)) {
                s = (s + 5) % route.seats;
              }
            }
            return SizedBox(
              height: 104,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: CustomPaint(painter: _SeatsPainter(plan, taken, h, on ? _mine : null)),
                  ),
                  if (on)
                    Positioned.fromRect(
                      rect: Rect.fromCenter(center: plan.seat(_mine), width: 27, height: 27),
                      child: Appear(
                        from: const Offset(0, -26),
                        scale: .5,
                        curve: Moves.bouncy,
                        child: FaceAvatar.of(me, size: 27),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }

  /// The seat you are drawn in: at a window near the front.
  static const _mine = 4;
}

class _Plan {
  _Plan(this.size, this.seats) : columns = (seats / 4).ceil();
  final Size size;
  final int seats;
  final int columns;

  /// Seat 0 is behind the driver, who sits on the right of the picture.
  Offset seat(int i) {
    final step = (size.width - 74) / columns;
    const rows = [20.0, 40.0, 66.0, 86.0];
    return Offset(size.width - 58 - (i ~/ 4 + .5) * step + 6, rows[i % 4] - 1);
  }

  double get side => math.min(17, (size.width - 74) / columns - 5);
}

class _SeatsPainter extends CustomPainter {
  _SeatsPainter(this.plan, this.taken, this.hues, this.mine);
  final _Plan plan;
  final Set<int> taken;
  final Hues hues;
  final int? mine;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint();
    const yellow = Color(0xFFF2B21E);
    final body = RRect.fromRectAndCorners(
      Offset.zero & size,
      topLeft: const Radius.circular(14),
      bottomLeft: const Radius.circular(14),
      topRight: const Radius.circular(26),
      bottomRight: const Radius.circular(26),
    );
    canvas
      ..drawRRect(
        body,
        p..color = hues.dark ? Color.lerp(yellow, const Color(0xFF16143A), .3)! : yellow,
      )
      ..drawRRect(
        body.deflate(5),
        p..color = hues.dark ? const Color(0xFF2D2639) : const Color(0xFFFFF4E2),
      )
      // Windscreen, wheel and door.
      ..drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTRB(size.width - 17, 13, size.width - 8, size.height - 13),
          topRight: const Radius.circular(16),
          bottomRight: const Radius.circular(16),
        ),
        p..color = const Color(0xFF7CB4D6),
      )
      ..drawCircle(
        Offset(size.width - 31, 27),
        8,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = hues.inkFaint,
      )
      ..drawRect(Rect.fromLTWH(size.width - 50, size.height - 6, 28, 6), p..color = hues.inkFaint);
    final side = plan.side;
    for (var i = 0; i < plan.seats; i++) {
      final c = plan.seat(i);
      final seat = Rect.fromCenter(center: c, width: side, height: side);
      final on = taken.contains(i);
      canvas
        ..drawRRect(
          RRect.fromRectAndRadius(seat, const Radius.circular(4.5)),
          p
            ..color = on
                ? const Color(0xFF6D55D8)
                : (hues.dark ? const Color(0xFF51486A) : const Color(0xFFDDD3E8)),
        )
        ..drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(seat.left - 1.5, seat.top, 4.5, side),
            const Radius.circular(2),
          ),
          p
            ..color = on
                ? const Color(0xFF4E3AA8)
                : (hues.dark ? const Color(0xFF6A6084) : const Color(0xFFBFB2CF)),
        );
      if (on) {
        canvas.drawCircle(c + const Offset(1, 0), side * .34, p..color = const Color(0xFF2A1C20));
      }
    }
  }

  @override
  bool shouldRepaint(_SeatsPainter old) =>
      old.taken.length != taken.length ||
      old.mine != mine ||
      old.hues != hues ||
      old.plan.size != plan.size ||
      old.plan.seats != plan.seats;
}
