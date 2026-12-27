import 'package:material_ui/material_ui.dart';

import '../campus/finance.dart';
import '../campus/people.dart';
import '../campus/university.dart';
import '../design/hues.dart';
import '../design/theme.dart';
import '../design/type.dart';
import '../fmt.dart';
import '../motion/resize.dart';
import 'codes.dart';
import 'signature.dart';
import 'slip.dart';
import 'stamps.dart';

/// A line on a bill: name, a run of dots, an amount.
class SlipLine extends StatelessWidget {
  const SlipLine(this.label, this.value, {super.key, this.strong = false});
  final String label;
  final String value;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final style = (strong ? T.lead.weight(740) : T.body).tint(Hues.slipInk);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      // A table, because it lets a long name wrap and still gives the dots
      // whatever width is left over.
      child: Table(
        columnWidths: const {
          0: IntrinsicColumnWidth(),
          1: FlexColumnWidth(),
          2: IntrinsicColumnWidth(),
        },
        defaultVerticalAlignment: TableCellVerticalAlignment.bottom,
        children: [
          TableRow(
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Text(label, style: style),
              ),
              const Padding(padding: EdgeInsets.only(bottom: 6), child: DottedRule()),
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 0, 0, 2),
                child: Text(
                  value,
                  maxLines: 1,
                  style: (strong ? T.figure.size(19) : T.figureSmall).tint(Hues.slipInk),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The sky-blue fee bill. Paying stamps it.
class InvoiceSlip extends StatelessWidget {
  const InvoiceSlip(
    this.invoice, {
    super.key,
    this.compact = false,
    this.lift = 1,
    this.showName = false,
  });
  final Invoice invoice;
  final bool compact;
  final double lift;
  final bool showName;

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final i = invoice;
    final paid = i.status == InvoiceStatus.paid;
    final who = context.campus.people.byId(i.studentId);
    final when = switch (i.status) {
      InvoiceStatus.paid => 'Paid ${Fmt.dayIn(i.paidAt!, now)}${i.how}',
      InvoiceStatus.waived => 'Waived',
      InvoiceStatus.due =>
        i.overdue(now) ? 'Was due ${Fmt.dayMonth(i.due)}' : 'Due ${Fmt.dayMonth(i.due)}',
    };
    final overdue = i.overdue(now);
    if (compact) {
      return Slip(
        paper: Paper.sky,
        lift: lift,
        padding: Slip.small,
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    showName ? who.name : i.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: T.lead.weight(680),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    showName ? '${i.title}. $when' : when,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: T.small.weight(560).tint(overdue ? Hues.stampRed : Hues.slipInkSoft),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(Fmt.rupees(i.amount), style: T.figure),
                if (i.status != InvoiceStatus.due) ...[
                  const SizedBox(height: 4),
                  RubberStamp(
                    paid ? 'PAID' : 'WAIVED',
                    color: Hues.stampRed,
                    size: 15,
                    angle: -.08,
                  ),
                ],
              ],
            ),
          ],
        ),
      );
    }
    final open = i.status == InvoiceStatus.due;
    final slip = Stamped(
      down: !open,
      corner: const Offset(20, 26),
      stamp: RubberStamp(
        paid ? 'PAID' : 'WAIVED',
        sub: paid ? '${Fmt.dayMonth(i.paidAt!)}  ${Fmt.time(i.paidAt!)}'.toUpperCase() : null,
        color: Hues.stampRed,
        size: 34,
        angle: -.16,
      ),
      child: Slip(
        paper: Paper.sky,
        lift: lift,
        bottom: SlipEdge.zigzag,
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SlipHead(
              title: i.title,
              number: paid ? i.receiptNo : null,
              issuer: 'Accounts office, ${University.short}',
            ),
            const SizedBox(height: 12),
            SlipField('Student', '${who.name}, ${who.title}'),
            const SizedBox(height: 12),
            for (final l in i.lines) SlipLine(l.what, Fmt.rupees(l.amount)),
            if (i.concession > 0)
              SlipLine(i.concessionReason ?? 'Concession', Fmt.rupees(-i.concession)),
            const SizedBox(height: 4),
            SlipLine(paid ? 'Total' : 'To pay', Fmt.rupees(i.amount), strong: true),
            const SizedBox(height: 6),
            // The stamp says when it was paid.
            Text(
              paid ? 'Paid${i.how}' : when,
              style: T.small.weight(600).tint(overdue ? Hues.stampRed : Hues.slipInkSoft),
            ),
            Resize(
              child: SizedBox(height: open ? 0 : 84, width: double.infinity),
            ),
          ],
        ),
      ),
    );
    // When something is taken off a bill, the accounts office signs for it.
    return Stack(
      children: [
        slip,
        Positioned(
          right: open ? 18 : null,
          left: open ? null : 18,
          bottom: open ? 11 : 24,
          child: IgnorePointer(
            child: ExcludeSemantics(
              excluding: i.concession == 0,
              child: Signature(
                context.campus.people.persona(Role.accounts).name,
                signed: i.concession > 0,
                size: const Size(94, 29),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The receipt for a paid [bill]. It looks the same in every role.
class ReceiptSlip extends StatelessWidget {
  const ReceiptSlip(this.bill, {super.key});
  final Invoice bill;

  @override
  Widget build(BuildContext context) => Slip(
    paper: Paper.white,
    bottom: SlipEdge.zigzag,
    padding: const EdgeInsets.fromLTRB(18, 19, 18, 26),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SlipHead(title: 'Receipt', number: bill.receiptNo, issuer: University.name),
        const SizedBox(height: 12),
        SlipField('Student', context.campus.people.byId(bill.studentId).name),
        const SizedBox(height: 8),
        SlipField('For', bill.title),
        const SizedBox(height: 8),
        SlipLine('Amount', Fmt.rupees(bill.amount), strong: true),
        SlipLine('Paid', bill.how.isEmpty ? 'at the counter' : bill.how.trim()),
        SlipLine(Fmt.date(bill.paidAt!), Fmt.time(bill.paidAt!)),
        const SizedBox(height: 14),
        BarStrip(bill.receiptNo, height: 40),
      ],
    ),
  );
}
