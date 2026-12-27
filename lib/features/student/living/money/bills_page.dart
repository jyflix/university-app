import '../../../../core/core.dart';
import 'ask_guardian.dart';

/// Every bill in the student's name. Those that are due hang on pins, and below
/// them are the settled ones with their stamp.
class BillsPage extends StatelessWidget {
  const BillsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final finance = context.watch<FinanceStore>();
    final me = context.me;
    final now = context.watchNow();
    final due = finance.dueFor(me.id);
    final settled = [
      for (final i in finance.of(me.id))
        if (i.status != InvoiceStatus.due) i,
    ].reversed.toList();
    final sum = due.fold(0, (s, i) => s + i.amount);
    final who = guardianOf(context).first;
    return CampusPage(
      title: 'Bills',
      lead: due.isEmpty
          ? 'Nothing to pay.'
          : '${Fmt.rupees(sum)} to pay in ${Fmt.plural(due.length, 'bill')}. $who gets them too, and pays.',
      children: [
        for (final (i, bill) in due.indexed)
          Padding(
            key: ValueKey(bill.id),
            padding: const EdgeInsets.only(top: 22),
            child: _Pinned(
              turn: i.isEven ? -.007 : .009,
              child: Press(
                onTap: () => context.openLink(AppLink(LinkKind.invoice, bill.id)),
                give: .98,
                child: SlipHero(id: '${LinkKind.invoice}-${bill.id}', child: _DueSlip(bill, now)),
              ),
            ),
          ),
        if (settled.isNotEmpty) const SectionHead('Settled', top: 34),
        for (final bill in settled)
          Padding(
            key: ValueKey(bill.id),
            padding: const EdgeInsets.only(bottom: 14),
            child: Press(
              onTap: () => context.openLink(AppLink(LinkKind.invoice, bill.id)),
              give: .98,
              child: SlipHero(id: '${LinkKind.invoice}-${bill.id}', child: _PaidSlip(bill)),
            ),
          ),
      ],
    );
  }
}

class _Pinned extends StatelessWidget {
  const _Pinned({required this.turn, required this.child});
  final double turn;
  final Widget child;

  @override
  Widget build(BuildContext context) => Transform.rotate(
    angle: turn,
    child: Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.topCenter,
      children: [
        child,
        const Positioned(
          top: -7,
          child: IgnorePointer(
            child: CustomPaint(size: Size.square(18), painter: _PinPainter()),
          ),
        ),
      ],
    ),
  );
}

class _PinPainter extends CustomPainter {
  const _PinPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    canvas
      ..drawCircle(c + const Offset(3, 5), 7, Paint()..color = const Color(0x331C1030))
      ..drawCircle(c, 8, Paint()..color = const Color(0xFFD42A1C))
      ..drawCircle(c + const Offset(-1, -1), 5, Paint()..color = const Color(0xFFF0574A))
      ..drawCircle(c + const Offset(-2.4, -2.6), 1.7, Paint()..color = const Color(0xFFFFD8D0));
  }

  @override
  bool shouldRepaint(_PinPainter old) => false;
}

class _DueSlip extends StatelessWidget {
  const _DueSlip(this.bill, this.now);
  final Invoice bill;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final late = bill.overdue(now);
    final days = daysBetween(now, bill.due);
    return Slip(
      paper: Paper.sky,
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(bill.title, style: T.lead.size(17.5).weight(700).tint(Hues.slipInk)),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Text(
                  late
                      ? 'Was due on ${Fmt.date(bill.due)}'
                      : days == 0
                      ? 'Due today'
                      : 'Due on ${Fmt.date(bill.due)}, ${days == 1 ? 'tomorrow' : 'in $days days'}',
                  style: T.small
                      .weight(600)
                      .tint(late || days < 2 ? Hues.stampRed : Hues.slipInkSoft),
                ),
              ),
              const SizedBox(width: 12),
              Text(Fmt.rupees(bill.amount), style: T.figure.size(30).tint(Hues.slipInk)),
            ],
          ),
        ],
      ),
    );
  }
}

class _PaidSlip extends StatelessWidget {
  const _PaidSlip(this.bill);
  final Invoice bill;

  @override
  Widget build(BuildContext context) => Slip(
    paper: Paper.sky,
    lift: .5,
    padding: const EdgeInsets.fromLTRB(16, 13, 14, 13),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(bill.title, style: T.lead.weight(680).tint(Hues.slipInk)),
              const SizedBox(height: 2),
              Text(
                bill.paidAt == null
                    ? Fmt.rupees(bill.gross)
                    : '${Fmt.rupees(bill.amount)}, ${Fmt.dayMonth(bill.paidAt!)}${bill.how}',
                style: T.small.weight(560).tint(Hues.slipInkSoft),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        RubberStamp(
          bill.status == InvoiceStatus.paid ? 'PAID' : 'WAIVED',
          color: Hues.stampRed,
          size: 21,
          angle: -.1,
        ),
      ],
    ),
  );
}

/// One bill: what it is for, who pays, and the receipt once it is paid.
class BillPage extends StatefulWidget {
  const BillPage(this.id, {super.key});
  final String id;

  @override
  State<BillPage> createState() => _BillPageState();
}

class _BillPageState extends State<BillPage> {
  bool _asked = false;

  @override
  Widget build(BuildContext context) {
    final finance = context.watch<FinanceStore>();
    if (!context.campus.has(AppLink(LinkKind.invoice, widget.id))) {
      return const GonePage(
        title: 'Bill',
        line: 'This bill is not in the book any more.',
        action: 'See all bills',
        link: AppLink(LinkKind.invoice),
      );
    }
    final bill = finance.byId(widget.id);
    final h = context.hues;
    final now = context.watchNow();
    final who = guardianOf(context);
    final due = bill.status == InvoiceStatus.due;
    final link = AppLink(LinkKind.invoice, bill.id);
    return CampusPage(
      title: switch (bill.status) {
        InvoiceStatus.paid => 'Paid',
        InvoiceStatus.waived => 'Nothing to pay',
        InvoiceStatus.due => bill.overdue(now) ? 'Late' : 'To pay',
      },
      footer: due
          ? CampusButton(
              _asked ? 'Asked just now' : 'Ask ${who.first} to pay',
              icon: _asked ? Icons.check_rounded : Icons.chat_bubble_rounded,
              onTap: _asked
                  ? null
                  : () {
                      askToPay(context, bill);
                      setState(() => _asked = true);
                    },
            )
          : null,
      children: [
        const SizedBox(height: 6),
        SlipHero(id: '${LinkKind.invoice}-${bill.id}', child: InvoiceSlip(bill)),
        const SizedBox(height: 24),
        if (due) ...[
          Text(_dueIn(bill, now), style: T.title),
          const SizedBox(height: 4),
          Text(
            'Fees go to your guardian, not out of the canteen wallet. ${who.first} can pay by UPI or card.',
            style: T.body.tint(h.inkSoft),
          ),
          const SizedBox(height: 18),
          Handoff(to: Role.guardian, doing: 'to pay it', link: link),
        ] else if (bill.status == InvoiceStatus.paid)
          Padding(padding: const EdgeInsets.symmetric(horizontal: 22), child: ReceiptSlip(bill))
        else
          Text(
            bill.concessionReason ?? 'The accounts office waived this one.',
            style: T.body.size(16.5),
          ),
      ],
    );
  }

  static String _dueIn(Invoice bill, DateTime now) {
    final days = daysBetween(now, bill.due);
    return switch (days) {
      < 0 => '${Fmt.plural(-days, 'day')} late',
      0 => 'Due today',
      1 => 'Due tomorrow',
      _ => '$days days left',
    };
  }
}
