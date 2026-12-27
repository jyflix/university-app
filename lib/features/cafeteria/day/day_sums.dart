import '../../../core/core.dart';

/// Roughly what one plate of thrown-away food weighs, in kilos.
const plateKilos = .3;

/// The most the mess wants to throw away on one day, in kilos.
const wasteGoal = 10.0;

/// The days the bin was weighed, yesterday last.
List<DateTime> wasteDays(CanteenStore canteen, DateTime now) => [
  for (var i = canteen.waste.length; i > 0; i--) DateTime(now.year, now.month, now.day - i),
];

/// The average minutes from paying to being ready, over today's orders. Null
/// until the first of them is ready.
double? averageWait(CanteenStore canteen, DateTime now) {
  final waits = [
    for (final o in canteen.orders)
      if (o.readyAt != null && sameDay(o.placedAt, now))
        o.readyAt!.difference(o.placedAt).inSeconds / 60,
  ];
  return waits.isEmpty ? null : waits.reduce((a, b) => a + b) / waits.length;
}

/// The ratings of today's orders, one to five petals each.
List<int> marksToday(CanteenStore canteen, DateTime now) => [
  for (final o in canteen.orders)
    if (o.rating != null && sameDay(o.placedAt, now)) o.rating!,
];

/// The index of the day on which most was thrown away.
int worstDay(List<double> waste) {
  var worst = 0;
  for (final (i, kg) in waste.indexed) {
    if (kg > waste[worst]) worst = i;
  }
  return worst;
}

/// A weight with one decimal: `12.4 kg`.
String kilos(num kg) => '${kg.toStringAsFixed(1)} kg';

/// A sentence or two on how to waste less: how many plates fewer to cook on the
/// worst weekday, or praise when every day met [wasteGoal]. [waste] is in kilos,
/// one entry for each of [days].
String wasteAdvice(List<double> waste, List<DateTime> days) {
  final i = worstDay(waste), kg = waste[i];
  if (kg <= wasteGoal) return 'Every day stayed under the goal. Keep cooking like this.';
  final fewer = ((kg - wasteGoal) / plateKilos).ceil();
  return 'Cook $fewer plates fewer on ${Fmt.weekday(days[i])} and it meets the goal. ${kilos(kg)} went to waste then, about ${(kg / plateKilos).round()} plates at 300 g each.';
}
