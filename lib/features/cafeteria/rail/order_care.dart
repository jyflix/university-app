import '../../../core/core.dart';
import '../orders.dart';
import 'cancel_order.dart';
import 'order_row.dart';

/// Opens a sheet with everything on an order, and its next step as a button for
/// those who would rather not pull the ticket.
Future<void> showOrderSheet(BuildContext context, Order o) => showCampusSheet<void>(
  context,
  title: 'Token ${o.token}',
  lead: o.status.spot,
  builder: (sheet) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      TokenSlip(o, showName: true),
      const SizedBox(height: 10),
      DangerLines(o),
      const SizedBox(height: 14),
      if (o.live)
        CampusButton(
          o.status.step,
          icon: o.status.stepIcon,
          onTap: () {
            Navigator.pop(sheet);
            context.campus.canteen.advance(o.id);
          },
        ),
      OrderExtras(o, onLeave: () => Navigator.pop(sheet)),
    ],
  ),
);

/// The quieter things to do about an order: cancel it, or write to whoever is
/// waiting for it.
class OrderExtras extends StatelessWidget {
  const OrderExtras(this.o, {super.key, this.onLeave});
  final Order o;

  /// Closes the sheet that the buttons stand in. Null when they are on a page.
  final VoidCallback? onLeave;

  @override
  Widget build(BuildContext context) {
    final who = context.campus.people.find(o.personId);
    // The sheet is gone by the time the next page opens, and its context with
    // it.
    final page = Navigator.of(context).context;
    return Column(
      children: [
        if (who != null && o.live) ...[
          const SizedBox(height: 6),
          CampusButton(
            'Write to ${who.first}',
            icon: Icons.chat_bubble_rounded,
            tone: Tone.ghost,
            onTap: () {
              onLeave?.call();
              page.writeTo(who);
            },
          ),
        ],
        if (o.status == OrderStatus.placed)
          CampusButton(
            'Cancel token ${o.token}',
            tone: Tone.ghost,
            onTap: () {
              onLeave?.call();
              cancelOrder(page, o);
            },
          ),
      ],
    );
  }
}
