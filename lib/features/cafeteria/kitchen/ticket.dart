import '../../../core/core.dart';

/// One order as a thing in the kitchen: a ticket on a clip, then a stub on the
/// stove, then a stub beside a plate.
class Ticket {
  Ticket(this.order) : at = order.status;
  Order order;

  /// Where the picture has it. It follows the order.
  OrderStatus at;

  /// The point it hangs from, and how fast that moves.
  Offset p = Offset.zero;
  Offset v = Offset.zero;

  /// How far it swings, clockwise in radians.
  double angle = 0;
  double spin = 0;

  /// 1 is a whole ticket, 0 the stub that is left of it on the stove.
  double whole = 1;

  /// Pulled out of its clip.
  bool loose = false;

  /// Has come to rest in the pan or on the counter.
  bool landed = true;

  /// Which burner and which place on the counter it has.
  int burner = 0;
  int place = 0;

  /// How much of each is there, 0 to 1.
  double pan = 0;
  double heat = 0;
  double plate = 0;

  /// Runs down from 1 after it drops into the pan or onto the counter.
  double knock = 0;

  /// 0 to 1 while it is torn off and carried away, or swept off the rail.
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
