import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../campus/finance.dart';
import '../campus/people.dart';
import '../campus/store.dart';
import '../campus/university.dart';
import '../design/hues.dart';
import '../design/theme.dart';
import '../design/type.dart';
import '../fmt.dart';
import 'bill_slips.dart';
import 'signature.dart';
import 'slip.dart';
import 'stamps.dart';

/// Everything that came in on one day, as the till prints it. The accounts
/// office signs the roll to close the day, and the registrar gets a copy.
class DayRoll extends StatelessWidget {
  const DayRoll({super.key, this.closed, this.signed = true, this.onSigned});

  /// When the day was closed. Null while the roll is still open.
  final DateTime? closed;
  final bool signed;
  final VoidCallback? onSigned;

  @override
  Widget build(BuildContext context) {
    final finance = context.watch<FinanceStore>();
    final people = context.campus.people;
    final at = closed ?? context.watchNow();
    final paid = [
      for (final i in finance.paid.reversed)
        if (sameDay(i.paidAt!, at) && !i.paidAt!.isAfter(at)) i,
    ];
    final late = finance.overdue;
    final ways = <String, int>{};
    for (final i in paid) {
      ways.update(i.method ?? 'Other', (s) => s + i.amount, ifAbsent: () => i.amount);
    }
    final priya = people.persona(Role.accounts).name;
    return Stamped(
      down: closed != null,
      corner: const Offset(16, 30),
      stamp: RubberStamp(
        'CLOSED',
        sub: '${Fmt.dayMonth(at)}  ${Fmt.time(at)}'.toUpperCase(),
        size: 27,
        angle: -.14,
      ),
      child: Slip(
        paper: Paper.white,
        bottom: SlipEdge.zigzag,
        padding: const EdgeInsets.fromLTRB(18, 24, 18, 26),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SlipHead(
              title: 'Day roll',
              number: Fmt.dayMonth(at),
              issuer: 'Accounts office, ${University.short}',
            ),
            const SizedBox(height: 14),
            if (paid.isEmpty) Text('No payments today.', style: T.body.tint(Hues.slipInk)),
            for (final i in paid)
              SlipLine(
                '${Fmt.timeShort(i.paidAt!)}  ${people.byId(i.studentId).name}',
                Fmt.rupees(i.amount),
              ),
            if (ways.isNotEmpty) ...[
              const SizedBox(height: 10),
              const DottedRule(),
              const SizedBox(height: 8),
            ],
            for (final MapEntry(key: way, value: amount) in ways.entries)
              SlipLine(way, Fmt.rupees(amount)),
            const SizedBox(height: 6),
            SlipLine('Total', Fmt.rupees(paid.fold(0, (s, i) => s + i.amount)), strong: true),
            const SizedBox(height: 8),
            Text(
              late.isEmpty
                  ? 'Nobody is late.'
                  : '${Fmt.plural(late.length, 'bill')} late, ${Fmt.rupees(late.fold(0, (s, i) => s + i.amount))} still out.',
              style: T.small.tint(Hues.slipInkSoft),
            ),
            const SizedBox(height: 32),
            Align(
              alignment: Alignment.bottomLeft,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Signature(priya, signed: signed, size: const Size(116, 40), onDone: onSigned),
                  Text(priya, style: T.tiny.tint(Hues.slipInkSoft)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
