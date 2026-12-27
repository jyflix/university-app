import '../../core/core.dart';

/// The person id on an order of somebody at the counter whom the cook did not
/// look up by name.
const walkInId = 'walk-in';

/// The dishes that the person is allergic to, each with the allergen in it. A
/// dish with two of them comes twice.
List<(Dish, String)> dangersIn(Campus campus, Iterable<String> dishIds, String personId) {
  final not = campus.people.find(personId)?.allergies ?? const [];
  return [
    for (final id in dishIds)
      for (final a in campus.canteen.dish(id).allergens)
        if (not.contains(a)) (campus.canteen.dish(id), a.toLowerCase()),
  ];
}

/// The name of whoever ordered, or `Walk-in` when it is not known.
String nameOn(Campus campus, Order o) => campus.people.find(o.personId)?.name ?? 'Walk-in';

/// The name of a dish for the middle of a sentence: `Only 3 vada pav left`. Two
/// of the names begin with a proper name and keep their capital.
String dishInside(Dish d) =>
    const {'poha', 'thali'}.contains(d.id) ? d.name : d.name[0].toLowerCase() + d.name.substring(1);

/// How long the slowest dish on it takes, in minutes.
int cookingTime(CanteenStore canteen, Order o) => o.lines.keys.fold(
  0,
  (most, id) => canteen.dish(id).minutes > most ? canteen.dish(id).minutes : most,
);

/// Whether the order has been on the stove for as long as its dishes need.
bool shouldBeDone(CanteenStore canteen, Order o, DateTime now) =>
    o.status == OrderStatus.cooking &&
    now.difference(o.startedAt ?? o.placedAt).inMinutes >= cookingTime(canteen, o);

/// The ids of the dishes of an order, the slowest first. That one is in the pan
/// on the stove.
List<String> dishesOf(CanteenStore canteen, Order o) =>
    o.lines.keys.toList()
      ..sort((a, b) => canteen.dish(b).minutes.compareTo(canteen.dish(a).minutes));

/// Sorts orders by time, and by token for two that came at the same moment.
int oldestFirst(Order a, Order b) => switch (a.placedAt.compareTo(b.placedAt)) {
  0 => a.token.compareTo(b.token),
  final c => c,
};

/// The order to see to first: the one that has waited longest and is not ready,
/// or else the first on the counter. Null when there is nothing to do.
Order? nextUp(CanteenStore canteen) {
  final rail = canteen.rail;
  return rail.where((o) => o.status != OrderStatus.ready).firstOrNull ?? rail.firstOrNull;
}

/// The words and icons for the next step of an order, so that every button in
/// the kitchen calls it the same.
extension KitchenStep on OrderStatus {
  String get step => switch (this) {
    OrderStatus.placed => 'Start cooking',
    OrderStatus.cooking => 'Put it on the counter',
    _ => 'Hand it over',
  };

  /// The same as [step] with the token in it, for a button that stands alone.
  String stepFor(int token) => switch (this) {
    OrderStatus.placed => 'Start cooking $token',
    OrderStatus.cooking => 'Put $token on the counter',
    _ => 'Hand over $token',
  };

  IconData get stepIcon => switch (this) {
    OrderStatus.placed => Icons.local_fire_department_rounded,
    OrderStatus.cooking => Icons.notifications_active_rounded,
    _ => Icons.front_hand_rounded,
  };

  /// Where the order is now, in words.
  String get spot => switch (this) {
    OrderStatus.placed => 'On the rail',
    OrderStatus.cooking => 'On the stove',
    OrderStatus.ready => 'On the counter',
    OrderStatus.collected => 'Handed over',
    OrderStatus.cancelled => 'Cancelled',
  };
}
