import '../../../../core/core.dart';
import '../canteen/order_time.dart';
import '../mess/mess_time.dart';
import '../room/room_look.dart';

/// The person in the other bed.
Person? roommateOf(BuildContext context) {
  final me = context.me;
  return me.room == null
      ? null
      : context.campus.people.inRoom(me.room!).where((p) => p.id != me.id).firstOrNull;
}

/// Opens the conversation with [other].
AppLink chatWith(BuildContext context, Person other) =>
    AppLink(LinkKind.thread, context.campus.chat.between(context.me.id, other.id).id);

/// Reads the stores into the picture of the room.
RoomLook lookAtRoom(BuildContext context, DateTime now) {
  final me = context.me;
  final wallet = context.watch<WalletStore>(),
      canteen = context.watch<CanteenStore>(),
      library = context.watch<LibraryStore>();
  final bills = context.watch<FinanceStore>().dueFor(me.id);
  // Only what is broken in this room. Somebody who moved left the rest behind.
  final repair = switch (openRepair(context.watch<JobStore>(), me)) {
    final j? when j.place.endsWith(' ${me.room}') => j,
    _ => null,
  };
  final parcels = context.watch<GateStore>().parcelsFor(me.id).where((p) => p.waiting).length;
  final hostel = context.watch<HostelStore>();
  final mate = roommateOf(context);
  final balance = wallet.balance(me.id);
  final loans = library.openLoansOf(me.id);
  final soon = loans.where((l) => daysBetween(now, l.dueAt) <= 3).length;
  final order = canteen.liveOrderOf(me.id);
  final hour = MessTime.hourOf(now);
  return RoomLook(
    // A quarter of an hour is as fine as light gets.
    hour: (hour * 4).floor() / 4,
    dark: context.hues.dark,
    fanAiling: repair != null,
    power: context.watch<OutageStore>().off(Supply.power, 'kaveri') == null,
    fill: (balance / 1200).clamp(0.0, 1.0),
    order: order?.status,
    books: [
      for (final l in loans.take(6))
        if (library.book(l.bookId) case final b)
          (b.tone, b.height, b.thick, daysBetween(now, l.dueAt) <= 3),
    ],
    bills: bills.length,
    parcels: parcels,
    roommate: mate,
    roommateIn: mate != null && hostel.presenceOf(mate.id) == Presence.room,
    tags: {
      RoomThing.gullak: Fmt.rupees(balance),
      if (repair != null)
        RoomThing.fan: switch (repair.status) {
          JobStatus.raised => 'Repair asked',
          JobStatus.assigned => 'Repair booked',
          _ => 'Being fixed',
        },
      if (order != null)
        RoomThing.tiffin: order.status == OrderStatus.ready
            ? 'Ready'
            : '${canteen.minutesLeft(order, now)} min',
      if (loans.any((l) => l.daysLate(now) > 0))
        RoomThing.books: 'Late'
      else if (soon > 0)
        RoomThing.books: '$soon due',
      if (bills.isNotEmpty) RoomThing.bill: _dueTag(bills.first, now),
      if (parcels > 0) RoomThing.parcel: parcels == 1 ? 'For you' : '$parcels for you',
      if (mate != null) RoomThing.roommate: mate.first,
    },
  );
}

/// The student's repair that is still open.
Job? openRepair(JobStore jobs, Person me) => jobs.raisedBy(me.id).where((j) => j.open).lastOrNull;

String _dueTag(Invoice bill, DateTime now) => switch (daysBetween(now, bill.due)) {
  < 0 => 'Late',
  0 => 'Due today',
  1 => 'Tomorrow',
  final d => '$d days left',
};

/// The one thing that matters most right now. The line has to fit on one row
/// above the window.
({String line, String below}) newsOf(BuildContext context, DateTime now) {
  final me = context.me;
  if (context.watch<OutageStore>().offAt('kaveri').firstOrNull case final o?) {
    return (line: '${o.supply.gone} until ${Fmt.timeShort(o.until)}', below: '${o.why}.');
  }
  final canteen = context.watch<CanteenStore>(), wallet = context.watch<WalletStore>();
  final order = canteen.liveOrderOf(me.id);
  if (order != null) {
    final left = canteen.minutesLeft(order, now);
    return switch (order.status) {
      OrderStatus.ready => (
        line: 'Token ${order.token} is ready',
        below: '${canteen.nameOf(order)}, at counter 2',
      ),
      OrderStatus.cooking => (
        line: 'Food in $left min',
        below: '${canteen.nameOf(order)}, on the fire now',
      ),
      _ => (line: 'Food in $left min', below: 'Token ${order.token} is on the rail'),
    };
  }
  final bill = context.watch<FinanceStore>().dueFor(me.id).firstOrNull;
  if (bill != null && daysBetween(now, bill.due) <= 1) {
    return (
      line: switch (daysBetween(now, bill.due)) {
        < 0 => 'A bill is overdue',
        0 => 'Bill due today',
        _ => 'Bill due tomorrow',
      },
      below: '${bill.title}, ${Fmt.rupees(bill.amount)}',
    );
  }
  final limit = wallet.dailyLimit(me.id), spent = wallet.spentToday(me.id);
  if (limit > 0 && spent >= limit) {
    return (line: 'Limit reached', below: '${Fmt.rupees(spent)} spent. The mess still feeds you.');
  }
  final next = nextMeal(now);
  final food = listFood(next.meal.on(next.day).take(2).toList());
  if (next.now) {
    return (line: '${next.meal.label} is on', below: '$food, until ${next.meal.closes}');
  }
  if (!next.today || MessTime.hourOf(now) < 6) {
    return (line: 'A quiet night', below: 'Breakfast from ${next.meal.opens}');
  }
  return (line: '${next.meal.label} at ${next.meal.opens.split(' ').first}', below: food);
}
