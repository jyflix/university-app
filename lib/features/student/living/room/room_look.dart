import 'dart:math' as math;

import '../../../../core/core.dart';

/// The things in the room that open a page when they are touched.
enum RoomThing { fan, gullak, tiffin, books, bill, parcel, roommate }

/// What the painters need to know about the student's room at one moment. It is
/// put together from the stores.
@immutable
class RoomLook {
  const RoomLook({
    required this.hour,
    required this.dark,
    required this.fanAiling,
    this.power = true,
    required this.fill,
    required this.order,
    required this.books,
    required this.bills,
    required this.parcels,
    required this.roommate,
    required this.roommateIn,
    required this.tags,
  });

  final double hour;
  final bool dark;

  /// Whether a repair in this room is still open. The fan then turns unevenly.
  final bool fanAiling;

  /// Whether there is electricity. Without it the fan stands still and the lamp
  /// stays dark.
  final bool power;

  /// How full the gullak is, 0 to 1.
  final double fill;

  /// How far the open canteen order is, or null when there is none.
  final OrderStatus? order;

  /// The borrowed books on the shelf: colour index, height, thickness, and whether
  /// the book is due within three days.
  final List<(int, double, double, bool)> books;
  final int bills;
  final int parcels;
  final Person? roommate;
  final bool roommateIn;

  /// The words on the paper tag of each thing. A thing that is missing here has no
  /// tag.
  final Map<RoomThing, String> tags;

  /// Whether it is so late that the roommate sleeps.
  bool get asleep => hour >= 23 || hour < 6.5;

  /// Everything that the still parts of the room depend on. They are painted again
  /// only when this changes.
  Object get still =>
      (hour, dark, order != null, Object.hashAll(books), bills, parcels, roommateIn);

  @override
  bool operator ==(Object other) =>
      other is RoomLook &&
      other.still == still &&
      other.fanAiling == fanAiling &&
      other.power == power &&
      other.fill == fill &&
      other.order == order &&
      other.roommate == roommate &&
      other.tags.length == tags.length &&
      other.tags.entries.every((e) => tags[e.key] == e.value);

  @override
  int get hashCode => Object.hash(still, fanAiling, power, fill, order, roommate, tags.length);
}

/// How light falls in the room: daylight through the window, and the desk lamp
/// after dark.
@immutable
class RoomLight {
  RoomLight(double hour, {required this.dark, required this.lamp})
    : sky = SkyTone.at(hour, dim: dark ? .2 : 0);

  final SkyTone sky;
  final bool dark;

  /// How bright the desk lamp is. 0 is off, 1 is on.
  final double lamp;

  double get night => sky.night;

  /// [color] in this light. [near] is how close it stands to the lamp, 0 to 1.
  Color on(Color color, [double near = 0]) {
    final shade = math.max(night * (.42 + .34 * night), dark ? .3 : 0.0);
    final lit = lamp * night * (.04 + .6 * near);
    // Dusk is rose, night is violet.
    final deep = Color.lerp(const Color(0xFF7A2C4E), const Color(0xFF17113A), night)!;
    final base = Color.lerp(color, deep, (shade - lit).clamp(0.0, 1.0))!;
    final warm = math.max(lamp * night * (.02 + .16 * near), sky.glow * .16);
    return Color.lerp(base, const Color(0xFFFFB152), warm)!;
  }

  Color get wall => on(const Color(0xFFFFDDAE), .05);

  /// Text on the wall, whichever of ink and white reads better.
  Color get ink => wall.computeLuminance() > .2 ? const Color(0xFF241A20) : const Color(0xFFFFF8EC);

  @override
  bool operator ==(Object other) =>
      other is RoomLight && other.sky == sky && other.lamp == lamp && other.dark == dark;

  @override
  int get hashCode => Object.hash(sky, lamp, dark);
}

/// Where everything stands in the room, worked out from the size of the scene.
/// The painters and the touch targets both use it.
@immutable
class RoomPlan {
  RoomPlan(this.size, this.inset, {double? clear}) : clear = clear ?? inset + 162;

  final Size size;

  /// Height of the status bar.
  final double inset;

  /// Where the headline ends, in pixels from the top. The furniture stands below.
  final double clear;

  /// The unit in which the furniture is drawn, in pixels. It grows with the height
  /// of the wall.
  late final double u = ((floor - clear - 10) / 192).clamp(.58, 1.2);

  double get w => size.width;

  /// Where the wall meets the floor.
  double get floor => size.height - (size.height * .1).clamp(34, 44);

  Rect _box(double left, double bottom, double width, double height) =>
      Rect.fromLTWH(left, floor - (bottom + height) * u, width, height * u);

  Offset get fan => Offset(w / 2, inset + 27);

  /// Half the width of the turning fan. It hangs between the portrait and the
  /// inbox button.
  double get fanReach => math.min(w / 2 - 74, 112);

  Rect get window => _box(w * .4, 98, w * .275, 84);

  /// Front edge of the desk top.
  Rect get desk => _box(w * .375, 58, w * .455, 6);
  double get deskTop => desk.top;

  Rect get shelf => _box(w * .725, 122, w * .195, 5);

  /// The pin in the wall beside the student's bed, from which the bills hang.
  Offset get pin => Offset(w * .155, lowerBed - 53 * u);
  Rect get door => _box(w * .915, 0, w * .2, 178);

  /// The outer right post of the bunk bed.
  double get post => w * .32;
  double get upperBed => floor - 104 * u;
  double get lowerBed => floor - 30 * u;

  /// A point on the string of lights, which runs from the bunk (0) to the
  /// curtain rail (1).
  Offset wire(double k) =>
      Offset.lerp(
        Offset(-8, upperBed - 62 * u),
        Offset(window.left - 15 * u, window.top - 7 * u),
        k,
      )! +
      Offset(0, math.sin(k * math.pi * 2).abs() * 13 * u);

  /// Foot of the desk lamp, and its shade.
  Offset get lampFoot => Offset(w * .425, deskTop);
  Offset get lampHead => lampFoot + Offset(16 * u, -47 * u);
  Offset get cord => lampHead + Offset(-7 * u, 5 * u);

  /// Where the gullak stands: the middle of its foot. [tiffin] and [parcel] are
  /// meant in the same way.
  Offset get gullak => Offset(w * .592, deskTop);

  /// The height of the gullak in pixels. The fuller it is, the bigger.
  double pot(double fill) => (31 + 9 * fill) * u;
  Offset get tiffin => Offset(w * .736, deskTop);
  Offset get parcel => Offset(w * .895, floor + 12);

  /// The area that reacts to a touch on [t], at least 44 pixels wide and high.
  Rect target(RoomThing t) {
    final r = switch (t) {
      RoomThing.fan => Rect.fromCenter(
        center: fan + const Offset(0, 14),
        width: fanReach * 2,
        height: 68,
      ),
      RoomThing.gullak => Rect.fromCenter(
        center: gullak - Offset(0, 24 * u),
        width: 50 * u,
        height: 62 * u,
      ),
      RoomThing.tiffin => Rect.fromCenter(
        center: tiffin - Offset(0, 20 * u),
        width: 42 * u,
        height: 54 * u,
      ),
      RoomThing.books => Rect.fromLTRB(shelf.left, shelf.top - 46 * u, shelf.right, shelf.bottom),
      RoomThing.bill => Rect.fromCenter(center: pin + Offset(0, 20 * u), width: 82, height: 46 * u),
      RoomThing.parcel => Rect.fromCenter(
        center: parcel - const Offset(0, 18),
        width: 70,
        height: 48,
      ),
      RoomThing.roommate => Rect.fromLTRB(0, upperBed - 62 * u, post, upperBed + 14 * u),
    };
    return Rect.fromCenter(
      center: r.center,
      width: math.max(44, r.width),
      height: math.max(44, r.height),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is RoomPlan && other.size == size && other.inset == inset && other.clear == clear;

  @override
  int get hashCode => Object.hash(size, inset, clear);
}

/// The four greys of steel: light, middle, dark, and the shine on an edge.
const steelTones = (Color(0xFFDDE3EA), Color(0xFFB4BEC9), Color(0xFF8792A0), Color(0xFFF8FBFD));
