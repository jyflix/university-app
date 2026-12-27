import 'dart:math' as math;
import 'dart:ui' as ui;

import '../../../core/core.dart';

/// The campus on paper: where every place lies in a picture of this size, and
/// the way the round takes from one checkpoint to the next.
class PlanLayout {
  PlanLayout(this.size, this.clear, this.stops);
  final Size size;

  /// Where the headline ends.
  final double clear;

  /// Ids of the checkpoints in the order of the round.
  final List<String> stops;

  late final Rect map = Rect.fromLTRB(30, clear + 40, size.width - 30, size.height - 62);

  /// How large a building is drawn.
  late final double unit = (map.height / 5.4).clamp(26, 46);

  Offset spot(double x, double y) =>
      Offset(map.left + map.width * ((x - .12) / .76), map.top + map.height * ((y - .10) / .83));

  /// The door of a place, where the path ends.
  Offset at(String id) {
    final p = University.place(id);
    return spot(p.x, p.y);
  }

  /// One smooth loop through all checkpoints.
  late final Path loop = () {
    final points = [for (final id in stops) at(id)];
    final n = points.length;
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 0; i < n; i++) {
      final a = points[(i - 1 + n) % n],
          b = points[i],
          c = points[(i + 1) % n],
          d = points[(i + 2) % n];
      final p = b + (c - a) / 6, q = c - (d - b) / 6;
      path.cubicTo(p.dx, p.dy, q.dx, q.dy, c.dx, c.dy);
    }
    return path;
  }();

  late final ui.PathMetric _metric = loop.computeMetrics().first;
  double get length => _metric.length;

  /// How far along the loop each checkpoint lies.
  late final List<double> marks = () {
    final found = <double>[0];
    var from = 0.0;
    for (final id in stops.skip(1)) {
      final goal = at(id);
      var best = from, near = double.infinity;
      for (var s = from + 4; s < length; s += 2) {
        final far = (_metric.getTangentForOffset(s)!.position - goal).distance;
        if (far < near) {
          near = far;
          best = s;
        }
        if (near < 3 && far > near + 12) break;
      }
      found.add(best);
      from = best;
    }
    return found;
  }();

  ui.Tangent along(double s) => _metric.getTangentForOffset(s % length)!;

  /// The number of the checkpoint under a finger, counted from 0 in the order of
  /// [stops]. Null when none is within [reach].
  int? stopNear(Offset p, [double reach = 34]) {
    int? best;
    var near = reach;
    for (final (i, id) in stops.indexed) {
      final far = (at(id) - const Offset(0, 9) - p).distance;
      if (far < near) {
        near = far;
        best = i;
      }
    }
    return best;
  }

  /// The outline of what a torch at [from] lights when it points at [to]: a cone
  /// and the round pool of light at its end, [reach] in radius.
  Path beam(Offset from, Offset to, double reach) {
    final way = to - from, pool = Rect.fromCircle(center: to, radius: reach);
    if (way.distance <= reach * 1.05) return Path()..addOval(pool);
    // The edges of the cone touch the pool, the rest of the pool is one arc.
    final tilt = math.acos(reach / way.distance), back = way.direction + math.pi;
    return Path()
      ..moveTo(from.dx, from.dy)
      ..arcTo(pool, back + tilt, math.pi * 2 - tilt * 2, false)
      ..close();
  }

  @override
  bool operator ==(Object other) =>
      other is PlanLayout &&
      other.size == size &&
      other.clear == clear &&
      other.stops.join() == stops.join();

  @override
  int get hashCode => Object.hash(size, clear, stops.length);
}
