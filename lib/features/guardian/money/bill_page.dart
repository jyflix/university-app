import 'dart:async';

import '../../../core/core.dart';
import '../kite/ward_day.dart';

/// A bill lying on a page. Opens it when tapped.
class BillSlip extends StatelessWidget {
  const BillSlip(this.bill, {super.key});
  final Invoice bill;

  @override
  Widget build(BuildContext context) => Press(
        onTap: () => context.push(BillPage(bill.id)),
        give: .98,
        child: SlipHero(id: '${LinkKind.invoice}-${bill.id}', child: InvoiceSlip(bill, compact: true)),
      );
}

/// Read a bill and pay it. Paying stamps it and prints the receipt.
class BillPage extends StatefulWidget {
  const BillPage(this.id, {super.key});
  final String id;

  @override
  State<BillPage> createState() => _BillPageState();
}

class _BillPageState extends State<BillPage> {
  static const _ways = {'UPI': 'UPI', 'Card': 'Card', 'Net banking': 'Net banking'};
  final _scroll = ScrollController();
  String _way = 'UPI';
  bool _asking = false;

  /// Paid while this page was open, so the receipt prints after the stamp.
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

  void _pay() {
    setState(() => _asking = true);
    final finance = context.campus.finance, me = context.me.id, id = widget.id, way = _way;
    // The bank goes on with it, also when the page is left meanwhile.
    Timer(context.calm ? Duration.zero : const Duration(milliseconds: 900), () {
      finance.pay(id, method: way, byId: me);
      if (!mounted) return;
      setState(() => (_asking = false, _fresh = true));
      _wait = Timer(context.calm ? Duration.zero : const Duration(milliseconds: 950), _print);
    });
  }

  void _print() {
    if (!mounted) return;
    setState(() => _printing = true);
    WidgetsBinding.instance.addPostFrameCallback(_follow);
  }

  /// Keeps the paper in sight while it comes out.
  void _follow(Duration _) {
    if (!mounted || !_scroll.hasClients) return;
    final p = _scroll.position;
    if (p.pixels < p.maxScrollExtent) _scroll.jumpTo(p.pixels + (p.maxScrollExtent - p.pixels) * .16);
    if (!_printed) WidgetsBinding.instance.addPostFrameCallback(_follow);
  }

  void _out() {
    _printed = true;
    if (!_fresh) return;
    // The last line of the receipt is only measured after this frame.
    afterFrame(this, () {
      if (!_scroll.hasClients) return;
      final end = _scroll.position.maxScrollExtent;
      context.calm ? _scroll.jumpTo(end) : unawaited(_scroll.animateTo(end, duration: Moves.brisk, curve: Moves.ease));
    });
  }

  @override
  Widget build(BuildContext context) {
    final bill = context.watch<FinanceStore>().all.where((i) => i.id == widget.id).firstOrNull;
    if (bill == null) return const BillList();
    final now = context.watchNow();
    final due = bill.status == InvoiceStatus.due;
    final paid = bill.status == InvoiceStatus.paid;
    final accounts = context.campus.people.persona(Role.accounts);
    return CampusPage(
      title: due ? (bill.overdue(now) ? 'Overdue' : 'To pay') : (paid ? 'Paid' : 'Nothing to pay'),
      controller: _scroll,
      footer: due || _fresh ? Resize(alignment: Alignment.bottomCenter, child: Swap(child: _action(bill))) : null,
      children: [
        const SizedBox(height: 6),
        Resize(child: SlipHero(id: '${LinkKind.invoice}-${bill.id}', child: InvoiceSlip(bill))),
        if (due || _fresh)
          Fold(
            open: due && !_asking,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const SectionHead('Pay with'),
              ChoiceBar<String>(options: _ways, value: _way, onChanged: (v) => setState(() => _way = v)),
              const SizedBox(height: 12),
              Swap(
                child: Text(
                  key: ValueKey(_way),
                  switch (_way) {
                    'UPI' => 'Your UPI app would open and ask for your PIN.',
                    'Card' => 'Your bank would send a code to your phone.',
                    _ => 'Your bank’s own page would open.',
                  },
                  style: T.body.tint(context.hues.inkSoft),
                ),
              ),
            ]),
          ),
        if (paid || _asking) Fold(open: paid, child: const Padding(padding: EdgeInsets.only(top: 26), child: _Slot())),
        if (paid && (!_fresh || _printing)) PrintOut(onDone: _out, duration: _fresh ? const Duration(milliseconds: 1700) : const Duration(milliseconds: 700), child: _Receipt(bill)),
        const SizedBox(height: 22),
        CampusButton('Ask ${accounts.first} in accounts', tone: Tone.ghost, icon: Icons.chat_bubble_rounded, onTap: () => context.writeTo(accounts)),
      ],
    );
  }

  /// The knob to slide, then the bank at work, then the way out.
  Widget _action(Invoice bill) {
    if (_fresh) return CampusButton('Done', key: const ValueKey('done'), tone: Tone.quiet, onTap: () => Navigator.of(context).maybePop());
    final sum = Fmt.rupees(bill.amount);
    return Column(key: ValueKey(_asking), mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(_asking ? 'Asking your bank' : 'A trial payment. No real money moves.', textAlign: TextAlign.center, style: T.small.tint(context.hues.inkSoft)),
      const SizedBox(height: 8),
      _asking ? CampusButton('Paying $sum', busy: true, onTap: null) : SlideToAct(label: 'Slide to pay $sum', icon: Icons.currency_rupee_rounded, reset: false, onDone: _pay),
    ]);
  }
}

/// The mouth of the receipt printer.
class _Slot extends StatelessWidget {
  const _Slot();

  @override
  Widget build(BuildContext context) => Container(
        height: 12,
        margin: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(color: context.hues.dark ? const Color(0xFF4A415B) : const Color(0xFF332B40), borderRadius: BorderRadius.circular(6)),
      );
}

class _Receipt extends StatelessWidget {
  const _Receipt(this.bill);
  final Invoice bill;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(22, 0, 22, 14),
        child: Slip(
          paper: Paper.white,
          bottom: SlipEdge.zigzag,
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 26),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SlipHead(title: 'Receipt', number: bill.receiptNo, issuer: University.name),
            const SizedBox(height: 12),
            SlipField('For', bill.title),
            const SizedBox(height: 8),
            SlipLine('Amount', Fmt.rupees(bill.amount), strong: true),
            SlipLine('Paid by', bill.method ?? 'Counter'),
            SlipLine(Fmt.date(bill.paidAt!), Fmt.time(bill.paidAt!)),
            const SizedBox(height: 14),
            BarStrip(bill.receiptNo, height: 40),
          ]),
        ),
      );
}

/// Everything paid so far in this academic year.
class PaidThisYear extends StatelessWidget {
  const PaidThisYear(this.studentId, {super.key});
  final String studentId;

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final paid = [for (final i in context.watch<FinanceStore>().of(studentId)) if (i.status == InvoiceStatus.paid && now.difference(i.paidAt!).inDays < 365) i]..sort((a, b) => b.paidAt!.compareTo(a.paidAt!));
    if (paid.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SectionHead('Paid this year'),
      RollingNumber(paid.fold(0, (s, i) => s + i.amount), prefix: '₹', style: T.figureLarge.tint(context.hues.ink)),
      const SizedBox(height: 6),
      for (final i in paid)
        CampusRow(
          title: i.title,
          sub: '${Fmt.dayMonth(i.paidAt!)}${i.method == null ? '' : ', by ${i.method}'}',
          trailing: Text(Fmt.rupees(i.amount), style: T.figureSmall.size(17)),
          onTap: () => context.push(BillPage(i.id)),
          rule: i != paid.last,
        ),
    ]);
  }
}

/// Every bill: what is due, then what was paid.
class BillList extends StatelessWidget {
  const BillList({super.key});

  @override
  Widget build(BuildContext context) {
    final ward = context.ward;
    final now = context.watchNow();
    final due = context.watch<FinanceStore>().dueFor(ward.id);
    final sum = due.fold(0, (s, i) => s + i.amount);
    return CampusPage(title: 'Bills', lead: due.isEmpty ? null : '${Fmt.rupees(sum)} to pay. The first is due\u00A0${Fmt.dayIn(due.first.due, now)}.', children: [
      if (due.isEmpty) EmptyState(title: 'All paid', line: 'New bills for ${ward.first} land here.', compact: true),
      for (final b in due) Padding(padding: const EdgeInsets.only(top: 12), child: BillSlip(b)),
      PaidThisYear(ward.id),
    ]);
  }
}
