import 'dart:math' as math;

import '../../../core/core.dart';

/// A building seen from above, cut open the way an architect draws it. All
/// paths are around the middle of the building, in the units of the sheet.
class Building {
  Building._(this.place, this.size, this.walls, this.inside, {this.solid, this.columns = 0});
  final Place place;
  final Size size;

  /// The walls, drawn with a thick line.
  final Path walls;

  /// Doors, stairs, furniture and the like, drawn with a thin line.
  final Path inside;

  /// The part that is filled with hatching, if any.
  final Path? solid;

  /// How many rooms a hostel has along one side of its corridor. 0 for all
  /// other buildings.
  final int columns;

  Rect get box => Rect.fromCenter(center: Offset.zero, width: size.width, height: size.height);

  /// Where a room is, read off an address such as `Kaveri 206`. Null when the
  /// address names no room that is on the drawing.
  Rect? room(String address) {
    final number = RegExp(r'\b\d(\d\d)\b').firstMatch(address)?.group(1);
    if (columns == 0 || number == null) return null;
    final i = int.parse(number) - 1;
    if (i < 0 || i >= columns * 2) return null;
    final w = size.width / columns, h = size.height * .4;
    return Rect.fromLTWH(
      box.left + (i % columns) * w,
      i < columns ? box.top : box.bottom - h,
      w,
      h,
    );
  }

  static Building of(Place p) => switch (p.kind) {
    PlaceKind.hostel => _hostel(p, p.id == 'narmada' ? 6 : 4),
    PlaceKind.academic => _block(p),
    PlaceKind.library => _library(p),
    PlaceKind.office => _tower(p),
    PlaceKind.food => _canteen(p),
    PlaceKind.clinic => _clinic(p),
    PlaceKind.sport => _ground(p),
    PlaceKind.bus => _bays(p),
    PlaceKind.hall => _hall(p),
    PlaceKind.gate => _gate(p),
  };

  static Rect _box(double w, double h) => Rect.fromCenter(center: Offset.zero, width: w, height: h);

  static void _line(Path p, double x, double y, double x2, double y2) => p
    ..moveTo(x, y)
    ..lineTo(x2, y2);

  /// The quarter circle that shows which way a door opens.
  static void _door(Path p, Offset hinge, double r, double from) => p
    ..moveTo(hinge.dx, hinge.dy)
    ..lineTo(hinge.dx + math.cos(from) * r, hinge.dy + math.sin(from) * r)
    ..arcTo(Rect.fromCircle(center: hinge, radius: r), from, math.pi / 2, false);

  static Building _hostel(Place p, int columns) {
    const size = Size(62, 30);
    final b = _box(size.width, size.height);
    final inside = Path();
    final w = b.width / columns, h = b.height * .4;
    _line(inside, b.left, b.top + h, b.right, b.top + h);
    _line(inside, b.left, b.bottom - h, b.right, b.bottom - h);
    for (var i = 0; i < columns; i++) {
      final x = b.left + i * w;
      if (i > 0) {
        _line(inside, x, b.top, x, b.top + h);
        _line(inside, x, b.bottom - h, x, b.bottom);
      }
      _door(inside, Offset(x + w * .3, b.top + h), 3.4, -math.pi / 2);
      _door(inside, Offset(x + w * .3, b.bottom - h), 3.4, 0);
      // A bed in every room.
      inside
        ..addRect(Rect.fromLTWH(x + w - 5.4, b.top + 1.6, 3.8, 7))
        ..addRect(Rect.fromLTWH(x + w - 5.4, b.bottom - 8.6, 3.8, 7));
    }
    return Building._(p, size, Path()..addRect(b), inside, columns: columns);
  }

  /// Classrooms around three sides of a court.
  static Building _block(Place p) {
    const size = Size(52, 40);
    final b = _box(size.width, size.height);
    final walls = Path()
      ..moveTo(b.left, b.top)
      ..lineTo(b.right, b.top)
      ..lineTo(b.right, b.bottom)
      ..lineTo(b.right - 13, b.bottom)
      ..lineTo(b.right - 13, b.top + 13)
      ..lineTo(b.left + 13, b.top + 13)
      ..lineTo(b.left + 13, b.bottom)
      ..lineTo(b.left, b.bottom)
      ..close();
    final inside = Path()..addOval(Rect.fromCircle(center: const Offset(0, 8), radius: 7));
    for (final x in [b.left + 13, 0.0, b.right - 13]) {
      _line(inside, x, b.top, x, b.top + 13);
    }
    for (final y in [b.top + 13, b.top + 26]) {
      _line(inside, b.left, y, b.left + 13, y);
      _line(inside, b.right - 13, y, b.right, y);
    }
    // The stairs.
    for (var i = 1; i < 6; i++) {
      _line(inside, b.left + 13 + i * 2, b.top, b.left + 13 + i * 2, b.top + 8);
    }
    return Building._(
      p,
      size,
      walls,
      inside,
      solid: Path()..addRect(Rect.fromLTRB(b.right - 13, b.bottom - 14, b.right, b.bottom)),
    );
  }

  /// A round reading room with the stacks beside it.
  static Building _library(Place p) {
    const size = Size(54, 32);
    const middle = Offset(-11, 0);
    final walls = Path()
      ..addOval(Rect.fromCircle(center: middle, radius: 16))
      ..addRect(const Rect.fromLTRB(5, -13, 27, 13));
    final inside = Path()
      ..addOval(Rect.fromCircle(center: middle, radius: 5))
      ..addOval(Rect.fromCircle(center: middle, radius: 11));
    for (var i = 0; i < 8; i++) {
      final a = i * math.pi / 4;
      _line(
        inside,
        middle.dx + math.cos(a) * 11,
        math.sin(a) * 11,
        middle.dx + math.cos(a) * 16,
        math.sin(a) * 16,
      );
    }
    for (var x = 9.0; x < 26; x += 4) {
      inside.addRect(Rect.fromLTRB(x, -10, x + 1.8, 10));
    }
    return Building._(p, size, walls, inside);
  }

  static Building _tower(Place p) {
    const size = Size(44, 30);
    final b = _box(size.width, size.height);
    final inside = Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: 6.4));
    _line(inside, 0, 0, 0, -4.6);
    _line(inside, 0, 0, 3.4, 1.4);
    for (final x in [b.left + 11, b.right - 11]) {
      _line(inside, x, b.top, x, b.bottom);
      _line(inside, x < 0 ? b.left : x, 0, x < 0 ? x : b.right, 0);
    }
    for (var x = -9.0; x <= 9; x += 4.5) {
      inside.addOval(Rect.fromCircle(center: Offset(x, b.bottom + 3), radius: 1));
    }
    return Building._(
      p,
      size,
      Path()
        ..addRect(b)
        ..addRect(_box(17, 17)),
      inside,
      solid: Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(_box(17, 17))
        ..addOval(Rect.fromCircle(center: Offset.zero, radius: 6.4)),
    );
  }

  static Building _canteen(Place p) {
    const size = Size(48, 32);
    final b = _box(size.width, size.height);
    final inside = Path()
      ..addRect(Rect.fromLTRB(b.left + 3, b.top + 9, b.right - 12, b.top + 11.5));
    for (var r = 0; r < 2; r++) {
      for (var i = 0; i < 4; i++) {
        final c = Offset(b.left + 7 + i * 11.3, 3.0 + r * 8);
        inside.addOval(Rect.fromCircle(center: c, radius: 2.1));
        for (var s = 0; s < 4; s++) {
          inside.addOval(
            Rect.fromCircle(
              center: c + Offset.fromDirection(s * math.pi / 2 + .78, 3.5),
              radius: .7,
            ),
          );
        }
      }
    }
    return Building._(
      p,
      size,
      Path()..addRect(b),
      inside,
      solid: Path()..addRect(Rect.fromLTRB(b.left, b.top, b.right, b.top + 6)),
    );
  }

  static Building _clinic(Place p) {
    const size = Size(42, 34);
    final walls = Path()
      ..addPolygon(const [
        Offset(-7, -17),
        Offset(7, -17),
        Offset(7, -8),
        Offset(21, -8),
        Offset(21, 8),
        Offset(7, 8),
        Offset(7, 17),
        Offset(-7, 17),
        Offset(-7, 8),
        Offset(-21, 8),
        Offset(-21, -8),
        Offset(-7, -8),
      ], true);
    final inside = Path();
    _line(inside, -7, -8, 7, -8);
    _line(inside, -7, 8, 7, 8);
    _line(inside, -7, -8, -7, 8);
    _line(inside, 7, -8, 7, 8);
    for (var i = 0; i < 3; i++) {
      inside
        ..addRect(Rect.fromLTWH(9.0 + i * 4, -7, 2.6, 5))
        ..addRect(Rect.fromLTWH(-19.6 + i * 4, 2, 2.6, 5));
    }
    return Building._(
      p,
      size,
      walls,
      inside,
      solid: Path()
        ..addPolygon(const [
          Offset(-1.8, -5),
          Offset(1.8, -5),
          Offset(1.8, -1.8),
          Offset(5, -1.8),
          Offset(5, 1.8),
          Offset(1.8, 1.8),
          Offset(1.8, 5),
          Offset(-1.8, 5),
          Offset(-1.8, 1.8),
          Offset(-5, 1.8),
          Offset(-5, -1.8),
          Offset(-1.8, -1.8),
        ], true),
    );
  }

  static Building _ground(Place p) {
    const size = Size(78, 38);
    final b = _box(size.width, size.height);
    RRect track(double by) => RRect.fromRectAndRadius(b.deflate(by), Radius.circular(19 - by));
    return Building._(
      p,
      size,
      Path()..addRRect(track(0)),
      Path()
        ..addRRect(track(2.6))
        ..addRRect(track(5.2))
        ..addOval(_box(38, 22))
        ..addRect(_box(3.4, 11)),
    );
  }

  static Building _bays(Place p) {
    const size = Size(54, 26);
    final b = _box(size.width, size.height);
    final inside = Path();
    for (var i = 0; i < 6; i++) {
      final x = b.left + 5 + i * 8.6;
      _line(inside, x, b.top + 8, x + 5, b.bottom - 2);
    }
    for (final i in const [0, 2, 3]) {
      final m = (Matrix4.identity()
        ..translateByDouble(b.left + 11.4 + i * 8.6, 3.8, 0, 1)
        ..rotateZ(-.29));
      inside.addPath(
        Path()..addRRect(RRect.fromRectAndRadius(_box(4.6, 12), const Radius.circular(1.2))),
        Offset.zero,
        matrix4: m.storage,
      );
    }
    return Building._(
      p,
      size,
      Path()..addRect(b),
      inside,
      solid: Path()..addRect(Rect.fromLTRB(b.left, b.top, b.right, b.top + 5)),
    );
  }

  /// Seats in curved rows before a stage.
  static Building _hall(Place p) {
    const size = Size(50, 34);
    const stage = Offset(0, -23);
    final walls = Path()
      ..moveTo(-12, -17)
      ..lineTo(12, -17)
      ..lineTo(25, 8)
      ..quadraticBezierTo(0, 25, -25, 8)
      ..close();
    final inside = Path()
      ..addArc(Rect.fromCircle(center: const Offset(0, -17), radius: 8), 0, math.pi);
    for (var r = 17.0; r < 37; r += 4) {
      final half = .5 + r * .004;
      inside.addArc(Rect.fromCircle(center: stage, radius: r), math.pi / 2 - half, half * .88);
      inside.addArc(
        Rect.fromCircle(center: stage, radius: r),
        math.pi / 2 + half * .12,
        half * .88,
      );
    }
    return Building._(
      p,
      size,
      walls,
      inside,
      solid: Path()..addRect(const Rect.fromLTRB(-9, -17, 9, -14)),
    );
  }

  static Building _gate(Place p) {
    const size = Size(44, 12);
    final pillars = Path()
      ..addRect(const Rect.fromLTRB(-22, -5, -13, 5))
      ..addRect(const Rect.fromLTRB(13, -5, 22, 5));
    final inside = Path();
    _line(inside, -13, 0, 12, -3);
    _line(inside, -13, 0, 13, 0);
    return Building._(p, size, pillars, inside, solid: pillars);
  }
}
