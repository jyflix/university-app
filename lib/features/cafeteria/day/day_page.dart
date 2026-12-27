import 'dart:math' as math;

import '../../../core/core.dart';
import '../kitchen/kitchen_light.dart';
import 'day_sums.dart';
import 'till_scene.dart';

/// How the day went: what sold, what came in, what people thought of it and
/// what ended up in the bin.
class DayPage extends StatefulWidget {
  const DayPage({super.key});

  @override
  State<DayPage> createState() => _DayPageState();
}

class _DayPageState extends State<DayPage> {
  /// The dish being looked at. Kept by id, because the order changes as things
  /// sell.
  String? _dish;

  @override
  Widget build(BuildContext context) {
    final canteen = context.watch<CanteenStore>();
    final now = context.watchNow();
    final h = context.hues;
    final best = canteen.bestSellers.take(4).toList();
    final at = best.indexWhere((b) => b.$1.id == _dish), picked = at < 0 ? 0 : at;
    final wait = averageWait(canteen, now);
    final hour = now.hour + now.minute / 60;
    final headline = SceneTitle(
      canteen.servedToday == 0 ? 'Nobody served yet' : '${canteen.servedToday} served so far',
      above: Fmt.date(now),
      below: switch (canteen.rail.length) {
        _ when canteen.servedToday > 0 && wait != null =>
          'They waited ${wait.round()} min on average',
        _ when canteen.takingsToday == 0 => 'The till is still empty',
        1 => 'The first order is in the kitchen',
        final n => '$n orders are in the kitchen',
      },
      ink: h.dark ? KitchenLight.cream : Hues.slipInk,
      oneLine: true,
    );
    return SceneHome(
      title: 'Day',
      height: 470,
      ink: h.dark ? KitchenLight.cream : Hues.slipInk,
      edge: SceneEdge.flat,
      headline: headline,
      scene: TillScene(
        sold: best,
        takings: canteen.takingsToday,
        clear: SceneTitle.clearOf(context, headline),
        hour: hour,
        picked: picked,
        onPick: (i) => setState(() => _dish = best[i].$1.id),
      ),
      children: [
        const SizedBox(height: 20),
        if (best.isNotEmpty) _Sold(best[picked], first: picked == 0),
        const _Thoughts(),
        const _Waste(),
      ],
    );
  }
}

/// The picked stack of plates in words: how many portions of the dish were
/// sold, what they came to and what is left.
class _Sold extends StatelessWidget {
  const _Sold(this.of, {required this.first});
  final (Dish, int) of;
  final bool first;

  @override
  Widget build(BuildContext context) {
    final (d, n) = of;
    final h = context.hues;
    return Swap(
      child: Column(
        key: ValueKey(d.id),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(first ? '${d.name} sells best' : d.name, style: T.heading.size(21)),
          const SizedBox(height: 4),
          Text(
            '${Fmt.plural(n, 'portion')} at ${Fmt.rupees(d.price)} come to ${Fmt.rupees(d.price * n)}. ${d.soldOut ? 'It is sold out.' : '${d.stock} left.'}',
            style: T.body.tint(h.inkSoft),
          ),
        ],
      ),
    );
  }
}

/// The average of today's ratings, one to five petals, and the lowest of them.
class _Thoughts extends StatelessWidget {
  const _Thoughts();

  @override
  Widget build(BuildContext context) {
    final marks = marksToday(context.watch<CanteenStore>(), context.watchNow());
    if (marks.isEmpty) return const SizedBox.shrink();
    final h = context.hues;
    final mark = marks.reduce((a, b) => a + b) / marks.length, lowest = marks.reduce(math.min);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHead('What people thought'),
        Row(
          children: [
            PetalRating(value: mark.round().clamp(1, 5), size: 112),
            const SizedBox(width: 18),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      RollingNumber(mark, decimals: 1, style: T.figureLarge.size(42)),
                      const SizedBox(width: 7),
                      Flexible(child: Text('of 5 petals', style: T.label.tint(h.inkSoft))),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    '${Fmt.plural(marks.length, 'person', 'people')} rated their food today. ${lowest == 5 ? 'Every one gave all five.' : 'The lowest mark was $lowest.'}',
                    style: T.small.size(14.5).tint(h.inkSoft),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// A week of food in the bin, and what to do about it.
class _Waste extends StatelessWidget {
  const _Waste();

  @override
  Widget build(BuildContext context) {
    final canteen = context.watch<CanteenStore>();
    final waste = canteen.waste, days = wasteDays(canteen, context.watchNow());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHead('Food thrown away'),
        Text(wasteAdvice(waste, days), style: T.body.size(16)),
        const SizedBox(height: 14),
        Columns(
          values: waste,
          labels: [for (final d in days) Fmt.weekdayShort(d)],
          format: kilos,
          goal: wasteGoal,
          goalLabel: 'Goal ${wasteGoal.round()} kg',
          initial: worstDay(waste),
          name: 'Kilos of food thrown away in the last seven days',
        ),
      ],
    );
  }
}
