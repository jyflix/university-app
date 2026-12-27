import '../../../../core/core.dart';

/// The pink token with a stub that is torn off at the counter.
class CounterToken extends StatelessWidget {
  const CounterToken(this.order, {super.key, required this.torn, this.onTorn});
  final Order order;
  final bool torn;
  final VoidCallback? onTorn;

  @override
  Widget build(BuildContext context) {
    final canteen = context.campus.canteen;
    final now = context.watchNow();
    return DefaultTextStyle.merge(
      style: const TextStyle(color: Hues.slipInk),
      child: TearSlip(
        paper: Paper.pink,
        torn: torn,
        onTorn: onTorn,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text('${order.token}', style: T.figureLarge.size(72)),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Canteen token', style: T.lead.weight(700)),
                      const SizedBox(height: 2),
                      Text(
                        tokenLine(order, now),
                        style: T.small.weight(560).tint(Hues.slipInkSoft),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            for (final e in order.lines.entries)
              SlipLine(
                '${e.value} × ${canteen.dish(e.key).name}',
                Fmt.rupees(canteen.dish(e.key).price * e.value),
              ),
            if (order.note.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 5),
                child: Text('“${order.note}”', style: T.small.weight(600).tint(Hues.stampRed)),
              ),
            const SizedBox(height: 4),
            SlipLine('Total', Fmt.rupees(order.total), strong: true),
            const SizedBox(height: 4),
          ],
        ),
        stub: Row(
          children: [
            Text('${order.token}', style: T.figureLarge.size(34)),
            const SizedBox(width: 14),
            // A cancelled token is of no use at the counter. This part fades to
            // make room for the stamp.
            Expanded(
              child: AnimatedOpacity(
                opacity: order.status == OrderStatus.cancelled ? .14 : 1,
                duration: context.motion(Moves.quick),
                child: BarStrip('${order.id}-${order.token}', height: 30),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
