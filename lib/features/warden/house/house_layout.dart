import 'dart:math' as math;
import 'dart:ui';

import '../../../core/core.dart';

/// Where everything on the front of Kaveri House is. The house runs off the
/// left edge of the screen; the tree and the sky have the strip on the right.
class HouseLayout {
  HouseLayout(this.size, {required this.top, required this.ground});

  final Size size;

  /// Where the wall begins, under the parapet, and where it stands.
  final double top;
  final double ground;

  static const _left = 3.0, _right = 31.0;
  static const _bays = HostelStore.roomsPerFloor;

  /// Room for the water tank and the washing on the roof.
  static const roof = 27.0;

  double get pitch => (size.width - _left - _right) / (_bays + 1);
  double get right => size.width - _right;
  double get storey => (ground - top) / (HostelStore.floors + .14);

  /// The floor somebody on [floor] stands on.
  double slab(int floor) => top + (HostelStore.floors + 1 - floor) * storey;

  /// Middle of a column of windows. The stairs stand between the fourth and
  /// the fifth.
  double bay(int index) => _left + pitch * (index + (index >= _bays ~/ 2 ? 1 : 0) + .5);

  Rect get stairs => Rect.fromLTRB(
    _left + pitch * (_bays ~/ 2) + 1,
    top - 16,
    _left + pitch * (_bays ~/ 2 + 1) - 1,
    ground,
  );

  double get windowWide => pitch * .57;
  double get windowTall => math.min(storey * .66, windowWide * 2.7);

  Rect window(int floor, int index) => Rect.fromLTWH(
    bay(index) - windowWide / 2,
    slab(floor) - storey * .1 - windowTall,
    windowWide,
    windowTall,
  );

  /// How tall people are here. Low windows show only their faces.
  double get person => math.max(windowTall * .95, math.min(50, windowTall * 2.05));

  /// The room under a finger, or null on the stairs and in the garden.
  (int floor, int index)? roomAt(Offset at) {
    if (at.dy < top - 4 || at.dy > ground + 6 || at.dx > right) return null;
    final floor = (HostelStore.floors - ((at.dy - top) / storey).floor()).clamp(
      1,
      HostelStore.floors,
    );
    final column = ((at.dx - _left) / pitch).floor();
    if (column < 0 || column > _bays || column == _bays ~/ 2) return null;
    return (floor, column > _bays ~/ 2 ? column - 1 : column);
  }

  static HouseLayout lerp(HouseLayout a, HouseLayout b, double t) => HouseLayout(
    Size.lerp(a.size, b.size, t)!,
    top: lerpDouble(a.top, b.top, t)!,
    ground: lerpDouble(a.ground, b.ground, t)!,
  );

  @override
  bool operator ==(Object other) =>
      other is HouseLayout && other.size == size && other.top == top && other.ground == ground;

  @override
  int get hashCode => Object.hash(size, top, ground);
}
