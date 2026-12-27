import 'dart:math' as math;

import '../../../core/core.dart';

/// Where everything stands in room 1 of Neem House, seen from the doctor's
/// chair, for a scene of one size.
@immutable
class RoomPlan {
  const RoomPlan(this.size, {required this.clear});
  final Size size;

  /// Where the headline ends.
  final double clear;

  bool get small => size.height < 400;

  /// The heartbeat runs along the wall here.
  double get pulse => clear + (small ? 17 : 22);

  /// The opening of the doorway, with nothing in it.
  Rect get opening => Rect.fromLTRB(
    size.width * .13,
    clear + (small ? 48 : 58),
    size.width * .87,
    size.height - (small ? 58 : 80),
  );

  /// The brass rail the doors hang from.
  double get rail => opening.top - 5;
  double get leaf => opening.width / 2;

  /// The far edge of the desk.
  double get desk => size.height - (small ? 44 : 58);

  /// Height of somebody on the veranda.
  double get person => opening.height * .7;

  /// Where feet stand on the veranda.
  double get porch => opening.bottom - opening.height * .1;

  /// The seat of the bench.
  double get bench => porch - person * .267;

  /// The seat of the [i]th person in the queue.
  Offset slot(int i) => Offset(opening.left + opening.width * (.35 + .18 * i), bench);

  /// Where somebody who leaves is lost from sight, as a share of the width.
  double get away => (opening.left - person * .34) / size.width;

  /// How many fit on the bench.
  static const seats = 4;

  /// Height of the patient in front of us, were they standing.
  double get near => math.min(206, (seat.dy - opening.top - 10) / .73);
  Offset get seat => Offset(size.width * .3, desk + 12);

  /// The jar on the desk.
  Rect get jar => Rect.fromLTWH(size.width * .855, desk - 38, 44, 52);

  /// The tumbler with the thermometer.
  Rect get tumbler => Rect.fromLTWH(size.width * .735, desk - 18, 28, 34);
  Rect get pad => Rect.fromLTWH(size.width * .3 - 44, desk + 12, 88, 34);
  Offset get cat => Offset(opening.left + opening.width * .645, opening.bottom - 2);

  @override
  bool operator ==(Object other) => other is RoomPlan && other.size == size && other.clear == clear;

  @override
  int get hashCode => Object.hash(size, clear);
}
