import '../../../core/core.dart';
import '../orders.dart';

/// After this many minutes, the headline is about the ticket that has waited so
/// long and nothing else.
const _patience = 10;

/// The headline of the kitchen: what it needs now, and what to do about it.
({String line, String below}) kitchenSay(CanteenStore canteen, DateTime now) {
  final placed = canteen.withStatus(OrderStatus.placed).length;
  final cooking = canteen.withStatus(OrderStatus.cooking).length;
  final ready = canteen.withStatus(OrderStatus.ready).length;
  final next = nextUp(canteen);
  if (next == null) return (line: 'The rail is empty', below: 'New tickets clip on by themselves');
  final waited = now.difference(next.placedAt).inMinutes;
  final elsewhere = [
    if (cooking > 0) '$cooking on the stove',
    if (ready > 0) '$ready on the counter',
  ].join(', ');
  if (next.status != OrderStatus.ready && waited >= _patience) {
    return (
      line: 'Token ${next.token} has waited $waited min',
      below: next.status == OrderStatus.placed
          ? 'It is still on the rail'
          : 'On the stove since ${Fmt.timeShort(next.startedAt ?? next.placedAt)}',
    );
  }
  if (placed > 0) {
    return (line: '$placed to cook', below: elsewhere.isEmpty ? 'The stove is free' : elsewhere);
  }
  if (cooking > 0) {
    return (
      line: '$cooking on the stove',
      below: ready > 0
          ? '$ready on the counter, waiting to be collected'
          : 'Nothing else is waiting',
    );
  }
  return (line: '$ready to hand over', below: 'The stove is free');
}
