import 'dart:math' as math;

import '../../../../core/core.dart';

/// Guesses about time, the way the person at the counter would make them.
extension OrderTime on CanteenStore {
  int _slowest(Iterable<String> dishes) =>
      dishes.fold(0, (most, id) => math.max(most, dish(id).minutes));

  /// Minutes until [lines] would be ready if they were ordered now.
  int waitFor(Map<String, int> lines) =>
      math.max(waitMinutes, waitMinutes - 4 + _slowest(lines.keys));

  /// Tokens the kitchen will start before [o].
  int aheadOf(Order o) => o.status == OrderStatus.placed
      ? withStatus(OrderStatus.placed).where((x) => x.placedAt.isBefore(o.placedAt)).length
      : 0;

  /// About how many minutes are left. At least one, until it is ready.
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
