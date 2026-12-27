import 'dart:math' as math;

import '../../../core/core.dart';
import '../bus/bus_art.dart';

/// The stops of a run as beads on a thread, with the time the bus gets there.
/// The bus slides down the thread as it drives.
class StopLine extends StatelessWidget {
  const StopLine({super.key, required this.route, required this.trip});
  final BusRoute route;
  final Trip trip;

  static const _row = 62.0;

  @override
  Widget build(BuildContext context) {
    final h = context.hues, transit = context.campus.transit;
    final running = trip.status == TripStatus.running;
    final here = switch (trip.status) {
      TripStatus.parked => 0.0,
      TripStatus.finished => route.stops.length - 1.0,
      TripStatus.running => trip.leg + math.min(trip.legProgress, 1),
    };
    final row = _row * MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3).scale(1);
    return TweenAnimationBuilder<double>(
      tween: Tween(end: here.toDouble()),
      duration: context.motion(const Duration(milliseconds: 900)),
      curve: Moves.ease,
      builder: (context, at, child) =>
          CustomPaint(painter: _ThreadPainter(at, route.stops.length, row, h), child: child),
      child: Column(
        children: [
          for (final (i, s) in route.stops.indexed)
            _Stop(
              s,
              height: row,
              at: transit.timeAt(route.id, i),
              late: trip.delay > 0,
              over: i < trip.passed.length,
              next: running && i == trip.leg + 1,
            ),
        ],
      ),
    );
  }
}

class _Stop extends StatelessWidget {
  const _Stop(
    this.stop, {
    required this.height,
    required this.at,
    required this.late,
    required this.over,
    required this.next,
  });
  final BusStop stop;
  final double height;
  final DateTime at;
  final bool late;
  final bool over;
  final bool next;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final ink = over ? h.inkFaint : h.ink;
    return MergeSemantics(
      child: SizedBox(
        height: height,
        child: Row(
          children: [
            const SizedBox(width: 58),
            Expanded(
              child: Text(
                stop.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: T.title
                    .size(next ? 24 : 21)
                    .weight(next ? 760 : 600)
                    .copyWith(height: 1.1)
                    .tint(ink),
              ),
            ),
            const SizedBox(width: 10),
            MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.2,
              child: Text(
                Fmt.timeShort(at),
                style: T.figure
                    .size(next ? 28 : 24)
                    .tint(over ? h.inkFaint : (late ? h.warn : h.ink)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ThreadPainter extends CustomPainter {
  _ThreadPainter(this.at, this.count, this.row, this.hues);
  final double at;
  final int count;
  final double row;
  final Hues hues;

  static final icon = TextPainter(
    text: TextSpan(
      text: String.fromCharCode(Icons.directions_bus_rounded.codePoint),
      style: TextStyle(
        fontFamily: Icons.directions_bus_rounded.fontFamily,
        package: Icons.directions_bus_rounded.fontPackage,
        fontSize: 24,
        height: 1,
        color: Hues.slipInk,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();

  @override
  void paint(Canvas canvas, Size size) {
    const x = 27.0;
    double y(double i) => row * (i + .5);
    final line = Paint()
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawLine(Offset(x, y(0)), Offset(x, y(count - 1)), line..color = hues.well)
      ..drawLine(Offset(x, y(0)), Offset(x, y(at)), line..color = hues.bloom);
    for (var i = 0; i < count; i++) {
      final past = i <= at + .001;
      canvas
        ..drawCircle(
          Offset(x, y(i.toDouble())),
          11,
          Paint()..color = past ? hues.bloom : hues.inkFaint,
        )
        ..drawCircle(Offset(x, y(i.toDouble())), 6, Paint()..color = hues.ground);
    }
    canvas
      ..save()
      ..translate(x, y(at));
    canvas.drawCircle(Offset.zero, 23, Paint()..color = hues.ground);
    canvas.drawCircle(Offset.zero, 19, Paint()..color = busYellow);
    icon.paint(canvas, Offset(-icon.width / 2, -icon.height / 2));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ThreadPainter old) =>
      old.at != at || old.row != row || old.hues != hues || old.count != count;
}
