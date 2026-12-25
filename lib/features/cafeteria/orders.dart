import '../../core/core.dart';

/// Id on an order that was paid at the counter by somebody without a card.
const walkInId = 'walk-in';

/// What on this order the person is allergic to: `Indori poha has peanuts`.
List<(Dish, String)> dangersIn(Campus campus, Iterable<String> dishIds, String personId) {
  final not = campus.people.find(personId)?.allergies ?? const [];
  return [
    for (final id in dishIds)
      for (final a in campus.canteen.dish(id).allergens)
        if (not.contains(a)) (campus.canteen.dish(id), a.toLowerCase()),
  ];
}

/// Whose order it is.
String nameOn(Campus campus, Order o) => campus.people.find(o.personId)?.name ?? 'Walk-in';

/// The name of a dish in the middle of a sentence: `Only 3 vada pav left`. Two
/// are named after somebody or some place and keep their capital.
String dishInside(Dish d) => const {'poha', 'thali'}.contains(d.id) ? d.name : d.name[0].toLowerCase() + d.name.substring(1);

/// How long the slowest dish on it takes, in minutes.
int cookingTime(CanteenStore canteen, Order o) => o.lines.keys.fold(0, (most, id) => canteen.dish(id).minutes > most ? canteen.dish(id).minutes : most);

/// It has been on the stove for as long as its dishes need.
bool shouldBeDone(CanteenStore canteen, Order o, DateTime now) => o.status == OrderStatus.cooking && now.difference(o.startedAt ?? o.placedAt).inMinutes >= cookingTime(canteen, o);

/// The dishes of an order, the slowest first: that one is in the big pan.
List<String> dishesOf(CanteenStore canteen, Order o) => o.lines.keys.toList()..sort((a, b) => canteen.dish(b).minutes.compareTo(canteen.dish(a).minutes));

/// By time, and by number for two that came in the same second.
int oldestFirst(Order a, Order b) => switch (a.placedAt.compareTo(b.placedAt)) { 0 => a.token.compareTo(b.token), final c => c };

/// The order to see to first: whatever has waited longest and is not ready,
/// then what stands on the counter.
Order? nextUp(CanteenStore canteen) {
  final rail = canteen.rail;
  return rail.where((o) => o.status != OrderStatus.ready).firstOrNull ?? rail.firstOrNull;
}

/// What the next hand does to it. One name for each step, everywhere.
extension KitchenStep on OrderStatus {
  String get step => switch (this) {
        OrderStatus.placed => 'Start cooking',
        OrderStatus.cooking => 'Put it on the counter',
        _ => 'Hand it over',
      };

  /// The same with the number in it, for a button that stands alone.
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

  /// Where the ticket is now.
  String get spot => switch (this) {
        OrderStatus.placed => 'On the rail',
        OrderStatus.cooking => 'On the stove',
        OrderStatus.ready => 'On the counter',
        OrderStatus.collected => 'Handed over',
        OrderStatus.cancelled => 'Cancelled',
      };
}
