import 'dart:math' as math;

import '../../../core/core.dart';

/// Where everything stands around the issue desk, in units. The room below the
/// headline is always [tall] units high; a wider screen shows more of the hall.
@immutable
class DeskPlan {
  DeskPlan(this.size, double clear) : u = math.max(110.0, size.height - clear - _air) / tall;

  /// The whole scene in pixels, headline included.
  final Size size;

  /// Pixels in one unit.
  final double u;

  /// Height of the room below the headline, in units.
  static const tall = 256.0;

  /// Pixels between the headline and the first shelf.
  static const _air = 13.0;

  /// The far edge of the counter. Whoever stands behind it is cut off here.
  static const counter = 134.0;

  /// The boards of the two shelves that carry the real books.
  static const boards = [46.0, 93.0];

  /// Clear height between two boards.
  static const row = 41.0;

  /// Where the slit in the side of the returns box is, from the left. Books
  /// disappear here.
  static const slit = 112.0;

  /// How tall a reader is.
  static const reader = 178.0;

  /// Width of the scene, in units.
  double get w => size.width / u;

  /// Height of the wall behind the headline, in pixels. The units start below
  /// it.
  double get top => size.height - tall * u;

  /// The same height in units.
  double get above => top / u;

  Rect get mat {
    final spare = math.max(0.0, w - 122 - 234 - 97);
    return Rect.fromLTRB(122 + spare * .4, 147, w - 97 - spare * .6, 247);
  }

  Offset get book => Offset(mat.center.dx - 42, 197);
  Offset get slip => Offset(mat.center.dx + 40, 200);
  Offset get pad => Offset(mat.right + 48, 233);
  Offset get bell => Offset(book.dx + 70, 141);
  Offset get cat => const Offset(50, 181);

  Rect get window => Rect.fromCenter(center: Offset(book.dx - 6, 55), width: 142, height: 108);

  /// The left edge of the bookcase with the real books. The other one, on the
  /// left of the window, only fills the wall.
  double get caseFrom => window.right + 16;

  /// Where the shoes of number [place] in the queue are. 0 stands at the desk,
  /// 1 waits behind, and the rest are out of the picture on the left.
  Offset stand(int place) => switch (place) {
    0 => Offset(book.dx, 12 + reader),
    1 => Offset(book.dx - 116, 15 + reader),
    _ => const Offset(-70, 15 + reader),
  };

  /// Where people go when they leave, out of the picture on the right.
  Offset get out => Offset(w + 74, 12 + reader);

  /// A point given in units, in pixels of the scene.
  Offset px(Offset unit) => Offset(unit.dx * u, top + unit.dy * u);

  /// A rectangle given in units, in pixels of the scene.
  Rect pxRect(Rect r) => px(r.topLeft) & (r.size * u);

  /// A point given in pixels of the scene, in units.
  Offset unit(Offset px) => Offset(px.dx / u, (px.dy - top) / u);

  @override
  bool operator ==(Object other) => other is DeskPlan && other.size == size && other.u == u;

  @override
  int get hashCode => Object.hash(size, u);
}
