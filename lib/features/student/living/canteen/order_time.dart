import 'dart:math' as math;

import '../../../../core/core.dart';

/// Estimates of how long an order takes, and a short name for it.
extension OrderTime on CanteenStore {
  int _slowest(Iterable<String> dishes) =>
      dishes.fold(0, (most, id) => math.max(most, dish(id).minutes));

  /// Minutes until [lines] would be ready if they were ordered now.
  int waitFor(Map<String, int> lines) =>
      math.max(waitMinutes, waitMinutes - 4 + _slowest(lines.keys));

  /// How many orders the kitchen will start before [o].
  int aheadOf(Order o) => o.status == OrderStatus.placed
      ? withStatus(OrderStatus.placed).where((x) => x.placedAt.isBefore(o.placedAt)).length
      : 0;

  /// About how many minutes are left until [o] is ready: at least 1 while it
  /// waits or cooks, and 0 afterwards.
  int minutesLeft(Order o, DateTime now) {
    final cooking = _slowest(o.lines.keys);
    return switch (o.status) {
      OrderStatus.placed => math.max(
        1,
        cooking + aheadOf(o) * 2 + withStatus(OrderStatus.cooking).length,
      ),
      OrderStatus.cooking => math.max(1, cooking - now.difference(o.startedAt ?? now).inMinutes),
      _ => 0,
    };
  }

  /// `Masala dosa and 2 more`, for a line where the whole list would not fit.
  String nameOf(Order o) {
    final first = dish(o.lines.keys.first).name;
    return o.items == 1 ? first : '$first and ${o.items - 1} more';
  }
}
