import '../../../core/core.dart';

/// The receipt for a paid bill, as it leaves the printer.
class Receipt extends StatelessWidget {
  const Receipt(this.bill, {super.key});
  final Invoice bill;

  @override
  Widget build(BuildContext context) => Slip(
        paper: Paper.white,
        bottom: SlipEdge.zigzag,
        padding: const EdgeInsets.fromLTRB(18, 20, 18, 26),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SlipHead(title: 'Receipt', number: bill.receiptNo, issuer: University.name),
          const SizedBox(height: 12),
          SlipField('From', context.campus.people.byId(bill.studentId).name),
          const SizedBox(height: 8),
          SlipField('For', bill.title),
          const SizedBox(height: 8),
          SlipLine('Amount', Fmt.rupees(bill.amount), strong: true),
          SlipLine('Paid by', bill.method ?? 'Counter'),
          SlipLine(Fmt.date(bill.paidAt!), Fmt.time(bill.paidAt!)),
          const SizedBox(height: 14),
          BarStrip(bill.receiptNo, height: 40),
        ]),
      );
}
