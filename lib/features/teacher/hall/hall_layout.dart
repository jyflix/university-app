import 'dart:math' as math;
import 'dart:ui';

/// One bench: how high its desk is and how large the people behind it are.
class HallRow {
  const HallRow({
    required this.first,
    required this.count,
    required this.desk,
    required this.face,
    required this.pitch,
    required this.left,
    required this.tall,
  });

  /// Index of the first seat.
  final int first;
  final int count;

  /// Height of the desk top in the middle of the room.
  final double desk;

  /// Side of the box a person is painted in.
  final double face;

  /// Distance between two seats.
  final double pitch;

  /// Middle of the first seat.
  final double left;

  /// Height of the zone that belongs to this row, above its desk.
  final double tall;
}

/// Where everyone sits. Rows run from the back of the hall to the front, get
/// larger on the way, and bend around whoever stands at the desk.
class HallLayout {
  HallLayout({
    required this.size,
    required this.people,
    required this.top,
    required double bottom,
    int rows = 4,
    this.plates = false,
  }) {
    final counts = _spread(people, rows);
    double weight(int i) => 1 + .1 * i;
    var sum = plates ? .64 : .5;
    for (var i = 0; i < rows; i++) {
      sum += weight(i);
    }
    final p = (bottom - top) / sum;
    var y = top;
    var first = 0;
    for (var i = 0; i < rows; i++) {
      final tall = p * weight(i);
      y += tall;
      final n = math.max(1, counts[i]);
      final inset = size.width * (.045 - .035 * (rows == 1 ? 1 : i / (rows - 1)));
      final pitch = (size.width - inset * 2) / n;
      this.rows.add(
        HallRow(
          first: first,
          count: counts[i],
          desk: y,
          face: math.min(pitch * 1.34, tall * (plates ? .78 : 1.24)),
          pitch: pitch,
          left: inset + pitch / 2,
          tall: tall,
        ),
      );
      first += counts[i];
    }
  }

  final Size size;
  final int people;

  /// Where the benches begin.
  final double top;

  /// Whether names are written on the benches. Then no head may cover the bench
  /// of the row behind.
  final bool plates;
  final List<HallRow> rows = [];

  /// More people at the back, where the benches are longer.
  static List<int> _spread(int n, int rows) {
    final even = n / rows;
    final out = [
      for (var i = 0; i < rows; i++) (even + ((rows - 1) / 2 - i) * (rows > 4 ? .3 : .7)).round(),
    ];
    var i = 0;
    while (out.fold(0, (a, b) => a + b) != n) {
      out[i % rows] += out.fold(0, (a, b) => a + b) < n ? 1 : -1;
      i++;
    }
    return out;
  }

  /// How far the bench is from its height in the middle at [x]. It rises towards
  /// the walls, so this is never above zero.
  double bend(HallRow r, double x) {
    final u = x / size.width * 2 - 1;
    return -r.tall * .17 * u * u;
  }

  HallRow rowOf(int seat) => rows.lastWhere((r) => r.first <= seat && r.count > 0);

  /// The point on the desk in front of [seat].
  Offset deskAt(int seat) {
    final r = rowOf(seat);
    final x = r.left + (seat - r.first) * r.pitch;
    return Offset(x, r.desk + bend(r, x));
  }

  /// Middle of the face at [seat].
  Offset faceAt(int seat) => deskAt(seat) - Offset(0, rowOf(seat).face * .42);

  /// The seat under a finger, or null between the benches.
  int? seatAt(Offset at) {
    for (final r in rows.reversed) {
      if (r.count == 0) continue;
      final y = at.dy - bend(r, at.dx);
      if (y > r.desk + r.tall * .34 || y < r.desk - r.tall * .8) continue;
      final i = ((at.dx - r.left) / r.pitch).round();
      if (i < 0 || i >= r.count) return null;
      return r.first + i;
    }
    return null;
  }
}
