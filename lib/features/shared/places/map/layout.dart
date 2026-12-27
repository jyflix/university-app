import 'dart:collection';
import 'dart:math' as math;

import '../../../../core/core.dart';
import 'iso.dart';

/// Where everything stands on the plan, and how to walk between it.
abstract final class Layout {
  /// The ground each place covers (left, top, right and bottom, as parts of
  /// [planSize]) and how high it reaches, in plan units.
  static const _plots = <String, (double, double, double, double, double)>{
    'kaveri': (.11, .165, .25, .295, 58),
    'narmada': (.35, .10, .49, .215, 47),
    'ground': (.56, .02, .92, .235, 12),
    'canteen': (.42, .355, .58, .45, 30),
    'clinic': (.765, .245, .875, .315, 24),
    'banyan': (.12, .435, .34, .545, 46),
    'library': (.65, .44, .82, .55, 42),
    'admin': (.43, .605, .57, .71, 98),
    'hall': (.10, .69, .30, .825, 34),
    'gate': (.41, .945, .60, .975, 40),
    'bus': (.67, .765, .95, .93, 16),
  };

  static Rect plot(String id) {
    final (l, t, r, b, _) = _plots[id]!;
    return Rect.fromLTRB(l * planSize, t * planSize, r * planSize, b * planSize);
  }

  static double heightOf(String id) => _plots[id]!.$5;

  /// All places from back to front, the order they are painted in.
  static final order = [for (final id in _plots.keys) University.place(id)];

  /// The silhouette of a place in the drawing, for taps.
  static Path outline(String id) {
    final r = plot(id);
    final h = heightOf(id);
    return Path()..addPolygon([
      iso(r.left, r.bottom),
      iso(r.left, r.bottom, h),
      iso(r.left, r.top, h),
      iso(r.right, r.top, h),
      iso(r.right, r.top),
      iso(r.right, r.bottom),
    ], true);
  }

  /// Where the flag pole of a place stands.
  static Offset top(String id) => switch (id) {
    'admin' => iso(plot(id).center.dx, plot(id).center.dy, 104),
    // On the near corner of the roof, clear of the headline.
    'kaveri' => iso(
      plot(id).center.dx + plot(id).width * .46,
      plot(id).center.dy + plot(id).height * .46,
      heightOf(id),
    ),
    'ground' => iso(plot(id).center.dx, plot(id).center.dy),
    _ => iso(plot(id).center.dx, plot(id).center.dy, heightOf(id)),
  };

  // Corners and doors of the paths, as parts of [planSize].
  static const _nodes = <String, (double, double)>{
    'out': (.5, 1.02),
    'gate': (.5, .925),
    'south': (.5, .86),
    'hall': (.2, .86),
    'bus': (.68, .86),
    'plaza': (.5, .755),
    'sw': (.395, .755),
    'se': (.605, .755),
    'nw': (.395, .577),
    'ne': (.605, .577),
    'admin': (.5, .74),
    'banyan': (.23, .577),
    'library': (.735, .577),
    'kitchenW': (.395, .478),
    'canteen': (.5, .478),
    'kitchenE': (.605, .478),
    'upperW': (.395, .335),
    'upperE': (.605, .335),
    'kaveri': (.18, .335),
    'lane': (.42, .335),
    'narmada': (.42, .235),
    'clinic': (.82, .335),
    'side': (.985, .335),
    'field': (.605, .245),
    'ground': (.64, .245),
  };

  static const paths = [
    ('out', 'gate'), ('gate', 'south'), ('south', 'hall'), ('south', 'bus'), ('south', 'plaza'), //
    ('plaza', 'sw'), ('plaza', 'se'), ('plaza', 'admin'), ('sw', 'nw'), ('se', 'ne'), ('nw', 'ne'),
    ('nw', 'banyan'),
    ('ne', 'library'),
    ('nw', 'kitchenW'),
    ('ne', 'kitchenE'),
    ('kitchenW', 'canteen'),
    ('canteen', 'kitchenE'),
    ('kitchenW', 'upperW'),
    ('kitchenE', 'upperE'),
    ('upperW', 'lane'),
    ('lane', 'upperE'),
    ('upperW', 'kaveri'),
    ('lane', 'narmada'),
    ('upperE', 'clinic'),
    ('clinic', 'side'),
    ('upperE', 'field'),
    ('field', 'ground'),
  ];

  static Offset node(String id) {
    final (x, y) = _nodes[id]!;
    return Offset(x * planSize, y * planSize);
  }

  /// The shortest way along the paths from one place to another, as plan
  /// points from door to door.
  static List<Offset> way(String from, String to) {
    final best = <String, double>{from: 0};
    final via = <String, String>{};
    final open = SplayTreeSet<(double, String)>(
      (a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : a.$2.compareTo(b.$2),
    )..add((0, from));
    while (open.isNotEmpty) {
      final (d, at) = open.first;
      open.remove(open.first);
      if (at == to) break;
      for (final (a, b) in paths) {
        final next = a == at ? b : (b == at ? a : null);
        if (next == null) continue;
        final far = d + (node(a) - node(b)).distance;
        if (far >= (best[next] ?? double.infinity)) continue;
        open
          ..remove((best[next] ?? 0, next))
          ..add((far, next));
        best[next] = far;
        via[next] = at;
      }
    }
    final names = [to];
    while (names.last != from && via[names.last] != null) {
      names.add(via[names.last]!);
    }
    return [for (final n in names.reversed) node(n)];
  }

  /// How many minutes [way] takes on foot, at least one. The plan is about 900
  /// metres across, and people stroll at 75 metres a minute.
  static int minutes(List<Offset> way) =>
      math.max(1, (Track(way).length / planSize * 900 / 75).round());
}

/// A line from point to point that something can travel along.
class Track {
  Track(this.points) : _at = [0] {
    for (var i = 1; i < points.length; i++) {
      _at.add(_at.last + (points[i] - points[i - 1]).distance);
    }
  }
  final List<Offset> points;
  final List<double> _at;

  double get length => _at.last;

  /// The point at the distance [d] from the start, and the direction of travel
  /// there.
  (Offset, Offset) at(double d) {
    if (points.length < 2) return (points.first, const Offset(1, 0));
    var i = 1;
    while (i < _at.length - 1 && _at[i] < d) {
      i++;
    }
    final a = points[i - 1], b = points[i];
    final span = _at[i] - _at[i - 1];
    if (span == 0) return (a, const Offset(1, 0));
    return (Offset.lerp(a, b, ((d - _at[i - 1]) / span).clamp(0, 1))!, (b - a) / span);
  }
}
