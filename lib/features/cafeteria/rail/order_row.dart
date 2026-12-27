import '../../../core/core.dart';
import '../orders.dart';
import 'order_care.dart';

/// One order as a large row: its number on pink, what to make, and one big
/// button that takes it a step further.
class OrderRow extends StatelessWidget {
  const OrderRow(this.o, this.now, {super.key, required this.last, required this.onStep});
  final Order o;
  final DateTime now;
  final bool last;
  final VoidCallback onStep;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final canteen = context.campus.canteen;
    final waited = now.difference(o.placedAt).inMinutes;
    final late = waited >= 8 && o.status != OrderStatus.ready;
    final done = shouldBeDone(canteen, o, now);
    final since = switch (o.status) {
      OrderStatus.ready => 'ready for ${Fmt.span(now.difference(o.readyAt ?? now))}',
      OrderStatus.cooking when done => 'should be done',
      OrderStatus.cooking =>
        'cooking ${now.difference(o.startedAt ?? now).inMinutes} of ${cookingTime(canteen, o)} min',
      _ => waited < 1 ? 'just now' : 'waiting $waited min',
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        border: last ? null : Border(bottom: BorderSide(color: h.line)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Press(
              onTap: () => showOrderSheet(context, o),
              give: .985,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 13),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TokenStub(o.token),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final e in o.lines.entries)
                            Text(
                              '${e.value} ${canteen.dish(e.key).name}',
                              style: T.lead.size(17.5),
                            ),
                          const SizedBox(height: 2),
                          Text(
                            '${nameOn(context.campus, o)}, $since',
                            style: T.small
                                .weight(late || done ? 640 : 470)
                                .tint(late ? h.bad : h.inkSoft),
                          ),
                          if (o.note.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 3),
                              child: Text('“${o.note}”', style: T.small.weight(660).tint(h.bad)),
                            ),
                          DangerLines(o),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          RoundButton(
            o.status.stepIcon,
            label: '${o.status.step}, token ${o.token}',
            size: 58,
            onTap: onStep,
            fill: h.bloomWash,
            ink: h.bloomText,
          ),
        ],
      ),
    );
  }
}

/// The number of an order on a scrap of its pink paper.
class TokenStub extends StatelessWidget {
  const TokenStub(this.token, {super.key});
  final int token;

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: 1.1,
    child: Slip(
      paper: Paper.pink,
      lift: .5,
      bottom: SlipEdge.zigzag,
      padding: const EdgeInsets.fromLTRB(0, 9, 0, 11),
      child: SizedBox(
        width: 56,
        child: Text('$token', textAlign: TextAlign.center, style: T.figureLarge.size(33)),
      ),
    ),
  );
}

/// Warnings in red: which dishes on this order the customer is allergic to.
class DangerLines extends StatelessWidget {
  const DangerLines(this.o, {super.key});
  final Order o;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final first = nameOn(context.campus, o).split(' ').first;
    return Column(
      children: [
        for (final (dish, what) in dangersIn(context.campus, o.lines.keys, o.personId))
          Padding(
            padding: const EdgeInsets.only(top: 5),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.warning_rounded, size: 18, color: h.bad),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '$first is allergic to $what. ${dish.name} has them.',
                    style: T.small.weight(660).tint(h.bad),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
