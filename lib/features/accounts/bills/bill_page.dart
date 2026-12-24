import 'dart:async';

import '../../../core/core.dart';
import '../cash/cash_page.dart';
import '../mail/letters.dart';
import '../mail/payer.dart';
import '../today/till.dart';
import 'concession_sheet.dart';
import 'receipt.dart';

/// One bill at the counter: whose it is, who pays, and everything the office
/// can do about it.
class BillPage extends StatefulWidget {
  const BillPage(this.id, {super.key});
  final String id;

  @override
  State<BillPage> createState() => _BillPageState();
}

class _BillPageState extends State<BillPage> {
  final _scroll = ScrollController();
  final _slip = GlobalKey();
  final _face = GlobalKey();

  /// The letter is in the air.
  bool _air = false;

  /// Paid while this page was open: the stamp falls first, then the receipt
  /// prints.
  bool _fresh = false;
  bool _printing = false;
  bool _printed = false;
  Timer? _wait;

  @override
  void dispose() {
    _wait?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  void _remind(Invoice bill) {
    context.campus.finance.remind(bill.id);
    setState(() => _air = true);
    Letters.of(_slip.currentContext!).send(_slip.currentContext!, _face.currentContext!, onDone: () {
      if (!mounted) return;
      Buzz.tap(context);
      setState(() => _air = false);
    });
  }

  Future<void> _takeCash(Invoice bill) async {
    final finance = context.campus.finance;
    if (await context.push<bool>(CashPage(bill.id)) != true) return;
    // The page is still sliding away: the stamp waits until it can be seen.
    // The money is in the till either way, so this does not depend on us.
    if (!mounted || context.calm) {
      finance.pay(bill.id, method: 'Cash');
      if (mounted) setState(() => _fresh = _printing = true);
      return;
    }
    setState(() => _fresh = true);
    await Future<void>.delayed(const Duration(milliseconds: 420));
    finance.pay(bill.id, method: 'Cash');
    _wait = Timer(const Duration(milliseconds: 950), _print);
  }

  void _print() {
    if (!mounted) return;
    setState(() => _printing = true);
    WidgetsBinding.instance.addPostFrameCallback(_follow);
  }

  /// Keeps the paper in sight while it comes out.
  void _follow(Duration _) {
    if (!mounted || _printed || !_scroll.hasClients) return;
    final p = _scroll.position;
    if (p.pixels < p.maxScrollExtent) _scroll.jumpTo(p.pixels + (p.maxScrollExtent - p.pixels) * .14);
    WidgetsBinding.instance.addPostFrameCallback(_follow);
  }

  @override
  Widget build(BuildContext context) {
    final bill = context.watch<FinanceStore>().all.where((i) => i.id == widget.id).firstOrNull;
    if (bill == null) return const GonePage(title: 'That bill is gone', line: 'It was taken out of the ledger.', action: 'See all bills', link: AppLink(LinkKind.invoice));
    final now = context.watchNow();
    final due = bill.status == InvoiceStatus.due;
    final paid = bill.status == InvoiceStatus.paid;
    final payer = payerOf(context.campus, bill);
    final told = remindedToday(bill, now);
    return Letters(
      child: CampusPage(
        title: due ? sentence(dueLine(bill, now)) : (paid ? 'Paid' : 'Waived'),
        controller: _scroll,
        footer: due ? CampusButton('Take ${Fmt.rupees(bill.amount)} in cash', icon: Icons.payments_rounded, onTap: () => _takeCash(bill)) : null,
        children: [
          _Payer(faceKey: _face, bill: bill, payer: payer, told: told && !_air),
          const SizedBox(height: 16),
          _PenSigned(bill: bill, child: SlipHero(key: _slip, id: '${LinkKind.invoice}-${bill.id}', child: InvoiceSlip(bill))),
          if (due) ...[
            const SizedBox(height: 20),
            Row(children: [
              Expanded(child: CampusButton(told ? 'Reminded' : 'Remind ${payer.first}', icon: told ? Icons.mark_email_read_rounded : Icons.send_rounded, tone: Tone.quiet, small: true, onTap: told ? null : () => _remind(bill))),
              const SizedBox(width: 10),
              Expanded(child: CampusButton('Take some off', icon: Icons.edit_rounded, tone: Tone.quiet, small: true, onTap: () => showConcession(context, bill.id))),
            ]),
            if (payer.id == Cast.guardian) ...[const SizedBox(height: 14), Handoff(to: Role.guardian, doing: 'to pay it', link: AppLink(LinkKind.invoice, bill.id))],
          ],
          if (paid && (!_fresh || _printing)) ...[
            const SizedBox(height: 28),
            TillTop(sum: bill.amount, busy: _fresh && !_printed),
            Transform.translate(
              offset: const Offset(0, -20),
              child: PrintOut(
                duration: Duration(milliseconds: _fresh ? 1700 : 700),
                onDone: () => setState(() => _printed = true),
                child: Padding(padding: const EdgeInsets.fromLTRB(26, 0, 26, 14), child: Receipt(bill)),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Who the money comes from, and whether they know.
class _Payer extends StatelessWidget {
  const _Payer({required this.faceKey, required this.bill, required this.payer, required this.told});
  final GlobalKey faceKey;
  final Invoice bill;
  final Person payer;
  final bool told;

  @override
  Widget build(BuildContext context) {
    final student = context.campus.people.byId(bill.studentId);
    final now = context.watchNow();
    final due = bill.status == InvoiceStatus.due;
    final own = payer.id == student.id;
    return CampusRow(
      pad: 6,
      rule: false,
      leading: FaceAvatar.of(payer, key: faceKey, size: 50),
      title: own ? '${payer.name} ${due ? 'pays this' : 'was billed'}' : '${payer.name} pays for ${student.first}',
      sub: switch (bill) {
        _ when told => 'Got a reminder ${Fmt.ago(bill.remindedAt!, now)}',
        Invoice(remindedAt: final at?) => 'Last reminder ${Fmt.ago(at, now)}',
        _ => payer.phone,
      },
      trailing: Icon(Icons.chevron_right_rounded, color: context.hues.inkFaint),
      onTap: () => context.showPerson(payer),
    );
  }
}

/// Whoever takes something off a bill signs for it, on the bill.
class _PenSigned extends StatelessWidget {
  const _PenSigned({required this.bill, required this.child});
  final Invoice bill;
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(children: [
        child,
        Positioned(
          right: bill.status == InvoiceStatus.due ? 18 : null,
          left: bill.status == InvoiceStatus.due ? null : 18,
          bottom: bill.status == InvoiceStatus.due ? 11 : 24,
          child: IgnorePointer(
            child: ExcludeSemantics(
              excluding: bill.concession == 0,
              child: Signature(context.campus.people.persona(Role.accounts).name, signed: bill.concession > 0, size: const Size(94, 29)),
            ),
          ),
        ),
      ]);
}
