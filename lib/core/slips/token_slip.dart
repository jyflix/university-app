import 'package:material_ui/material_ui.dart';

import '../campus/canteen.dart';
import '../design/hues.dart';
import '../design/theme.dart';
import '../design/type.dart';
import '../fmt.dart';
import 'bill_slips.dart';
import 'codes.dart';
import 'slip.dart';

/// The pink canteen token for an order, with its number in large type.
class TokenSlip extends StatelessWidget {
  const TokenSlip(
    this.order, {
    super.key,
    this.lift = 1,
    this.showName = false,
    this.compact = false,
  });
  final Order order;
  final double lift;

  /// Shows whose order it is. For the kitchen.
  final bool showName;

  /// Number and dishes only.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final canteen = context.campus.canteen;
    final now = context.watchNow();
    final who = context.campus.people.find(order.personId);
    return Slip(
      paper: Paper.pink,
      lift: lift,
      top: SlipEdge.cut,
      bottom: SlipEdge.zigzag,
      padding: EdgeInsets.fromLTRB(16, compact ? 12 : 16, 16, compact ? 16 : 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${order.token}', style: T.figureLarge.size(compact ? 46 : 68)),
              const SizedBox(width: 14),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(top: compact ? 4 : 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        showName ? who?.name ?? 'Walk-in' : 'Canteen token',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: T.lead.weight(700),
                      ),
                      Text(
                        tokenLine(order, now),
                        style: T.small.weight(560).tint(Hues.slipInkSoft),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (final e in order.lines.entries)
            if (compact)
              Text(
                '${e.value} × ${canteen.dish(e.key).name}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: T.body.weight(560),
              )
            else
              SlipLine(
                '${e.value} × ${canteen.dish(e.key).name}',
                Fmt.rupees(canteen.dish(e.key).price * e.value),
              ),
          if (order.note.isNotEmpty) ...[
            const SizedBox(height: 5),
            Text('“${order.note}”', style: T.small.weight(600).tint(Hues.stampRed)),
          ],
          if (!compact) ...[
            const SizedBox(height: 4),
            SlipLine('Total', Fmt.rupees(order.total), strong: true),
            const SizedBox(height: 12),
            BarStrip('${order.id}-${order.token}'),
          ],
        ],
      ),
    );
  }
}

/// One line on where an order stands.
String tokenLine(Order o, DateTime now) => switch (o.status) {
  OrderStatus.placed => 'On the rail since ${Fmt.time(o.placedAt)}',
  OrderStatus.cooking => 'Cooking now',
  OrderStatus.ready => 'Ready at the counter',
  OrderStatus.collected => 'Collected at ${Fmt.time(o.collectedAt ?? now)}',
  OrderStatus.cancelled => 'Cancelled',
};
