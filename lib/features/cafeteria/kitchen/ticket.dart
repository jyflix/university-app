import '../../../core/core.dart';

/// One order in the kitchen scene, and how it moves there: a ticket on a clip,
/// then a stub on the stove, then a stub beside a plate.
class Ticket {
  Ticket(this.order) : at = order.status;
  Order order;

  /// The status that the picture shows. It follows that of the [order].
  OrderStatus at;

  /// The point it hangs from, and how fast that moves.
  Offset p = Offset.zero;
  Offset v = Offset.zero;

  /// How far it swings, clockwise in radians.
  double angle = 0;
  double spin = 0;

  /// 1 is a whole ticket, 0 the stub that is left of it on the stove.
  double whole = 1;

  /// Whether a finger has pulled it out of its clip, or off its place.
  bool loose = false;

  /// Whether it has arrived in its place. False while it drops into the pan or
  /// flies to the counter.
  bool landed = true;

  /// Which burner and which place on the counter it has.
  int burner = 0;
  int place = 0;

  /// How far the pan, the flames under it and the plate have appeared, 0 to 1.
  double pan = 0;
  double heat = 0;
  double plate = 0;

  /// Runs down from 1 after it drops into the pan or onto the counter.
  double knock = 0;

  /// Runs from 0 to 1 while a finished order is carried away or a cancelled one
  /// drops out of the picture.
  double leaving = 0;

  bool get hangs => at == OrderStatus.placed;
  bool get goes => at == OrderStatus.collected || at == OrderStatus.cancelled;
}

/// The sign at one end of the rail. It slides out while something hangs beyond
/// that end and says how much.
class RailSign {
  int count = 0;

  /// 0 is out of sight, 1 all there.
  double out = 0;
}
