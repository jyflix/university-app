import '../../../core/core.dart';

/// The paths between the buildings: a loop around the middle of the campus,
/// and a short way from every door to it. All in the units of the sheet.
class Walks {
  Walks(this.sheet)
    : _loop = Rect.fromLTRB(
        sheet.width * .36,
        sheet.height * .285,
        sheet.width * .64,
        sheet.height * .785,
      );
  final Size sheet;
  final Rect _loop;

  Offset at(Place p) => Offset(p.x * sheet.width, p.y * sheet.height * .93);

  /// The way from the door of [p] to the loop.
  List<Offset> _way(Place p) {
    final a = at(p), r = _loop;
    if (p.x > .4 && p.x < .6 && (a.dy > r.bottom || a.dy < r.top)) {
      return [a, Offset(a.dx, a.dy > r.center.dy ? r.bottom : r.top)];
    }
    // The canteen opens to the left, the clock tower to the right.
    final x = p.x < .5 || p.kind == PlaceKind.food ? r.left : r.right;
    final y = a.dy.clamp(r.top, r.bottom);
    return [a, Offset(x, a.dy), if (y != a.dy) Offset(x, y)];
  }

  /// How far along the loop [p] is, from its top left corner clockwise.
  double _along(Offset p) {
    final r = _loop;
    if (p.dy <= r.top) return p.dx - r.left;
    if (p.dx >= r.right) return r.width + p.dy - r.top;
    if (p.dy >= r.bottom) return r.width + r.height + r.right - p.dx;
    return r.width * 2 + r.height + r.bottom - p.dy;
  }

  /// The shorter way round from one building to another.
  Path between(Place from, Place to) {
    final a = _way(from), b = _way(to);
    final whole = (_loop.width + _loop.height) * 2;
    final start = _along(a.last), ahead = (_along(b.last) - start) % whole;
    final onward = ahead <= whole / 2;
    final corners = [
      (0.0, _loop.topLeft),
      (_loop.width, _loop.topRight),
      (_loop.width + _loop.height, _loop.bottomRight),
      (_loop.width * 2 + _loop.height, _loop.bottomLeft),
    ];
    final far = onward ? ahead : whole - ahead;
    double off((double, Offset) c) => (onward ? c.$1 - start : start - c.$1) % whole;
    final passed = [
      for (final c in corners)
        if (off(c) > .1 && off(c) < far - .1) c,
    ]..sort((x, y) => off(x).compareTo(off(y)));
    return Path()..addPolygon([...a, for (final c in passed) c.$2, ...b.reversed], false);
  }

  /// All paths together: the loop, and the way to it from every building.
  Path get paved {
    final p = Path()..addRRect(RRect.fromRectAndRadius(_loop, const Radius.circular(10)));
    for (final place in University.places) {
      p.addPolygon(_way(place), false);
    }
    return p;
  }

  /// Places for trees, away from walls and paths, as fractions of the sheet.
  static const trees = [
    Offset(.07, .42),
    Offset(.08, .56),
    Offset(.43, .75),
    Offset(.57, .75),
    Offset(.42, .53),
    Offset(.55, .53),
    Offset(.59, .33),
    Offset(.92, .45),
    Offset(.91, .57),
    Offset(.72, .67),
    Offset(.79, .65),
    Offset(.9, .68),
    Offset(.06, .08),
    Offset(.14, .07),
    Offset(.93, .12),
    Offset(.31, .39),
    Offset(.31, .64),
    Offset(.7, .36),
    Offset(.63, .93),
    Offset(.24, .08),
  ];
}
