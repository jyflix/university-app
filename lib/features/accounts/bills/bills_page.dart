import '../../../core/core.dart';
import '../mail/payer.dart';
import 'bill_form.dart';

/// The three groups of bills the ledger can show. A late bill is not in [due],
/// and [paid] holds the waived ones as well.
enum BillFilter {
  due('Due'),
  late('Late'),
  paid('Paid');

  const BillFilter(this.label);
  final String label;

  bool has(Invoice i, DateTime now) => switch (this) {
    due => i.status == InvoiceStatus.due && !i.overdue(now),
    late => i.overdue(now),
    paid => i.status != InvoiceStatus.due,
  };
}

/// Every bill of the term, as pages of the ledger.
class BillsPage extends StatefulWidget {
  const BillsPage({super.key, this.filter = BillFilter.due});

  /// The group of bills that is shown first.
  final BillFilter filter;

  @override
  State<BillsPage> createState() => _BillsPageState();
}

class _BillsPageState extends State<BillsPage> {
  late BillFilter _filter = widget.filter;
  String _query = '';

  /// Ledger pages for what is on show, with a heading each.
  List<(String, List<Invoice>)> _pages(List<Invoice> all, DateTime now) {
    if (_query.isNotEmpty) {
      return [
        for (final f in const [BillFilter.late, BillFilter.due, BillFilter.paid])
          (
            f.label,
            [
              for (final i in all)
                if (f.has(i, now)) i,
            ],
          ),
      ];
    }
    final some = [
      for (final i in all)
        if (_filter.has(i, now)) i,
    ];
    final today = dateOnly(now);
    int days(DateTime d) => daysBetween(today, d);
    final shelves = <String, List<Invoice>>{};
    for (final i in some) {
      final name = switch (_filter) {
        BillFilter.late => days(i.due) >= -7 ? 'Less than a week' : 'More than a week',
        BillFilter.due => switch (days(i.due)) {
          <= 0 => 'Today',
          < 7 => 'In the next seven days',
          < 14 => 'The week after',
          _ => 'Later',
        },
        BillFilter.paid =>
          i.paidAt == null
              ? 'Waived'
              : (days(i.paidAt!) >= -6 ? Fmt.day(i.paidAt!, now) : 'Before that'),
      };
      shelves.putIfAbsent(name, () => []).add(i);
    }
    return [for (final e in shelves.entries) (e.key, e.value)];
  }

  @override
  Widget build(BuildContext context) {
    final finance = context.watch<FinanceStore>();
    final people = context.campus.people;
    final now = context.watchNow();
    final h = context.hues;
    final all = [
      ...finance.outstanding,
      ...finance.paid,
      for (final i in finance.all)
        if (i.status == InvoiceStatus.waived) i,
    ].where((i) => finds(_query, '${people.byId(i.studentId).name} ${i.title}')).toList();
    final late = finance.overdue.fold(0, (s, i) => s + i.amount);
    final due = finance.outstanding.fold(0, (s, i) => s + i.amount) - late;
    final pages = [
      for (final p in _pages(all, now))
        if (p.$2.isNotEmpty) p,
    ];
    return CampusPage(
      title: 'Bills',
      lead:
          '${Fmt.rupeesShort(finance.billed)} billed this semester, ${Fmt.percent(finance.collectedShare)} of it is in.',
      actions: [
        RoundButton(
          Icons.post_add_rounded,
          label: 'Write a bill',
          onTap: () => context.push(const BillForm()),
        ),
      ],
      children: [
        const SizedBox(height: 4),
        SplitBar(
          parts: [
            ('In', finance.collected, h.bloom),
            ('Due', due, h.tone(1)),
            ('Late', late, h.bad),
          ],
          format: (n) => Fmt.rupeesShort(n.round()),
        ),
        const SizedBox(height: 20),
        SearchField(
          hint: 'Student or kind of bill',
          onChanged: (v) => setState(() => _query = v.trim()),
        ),
        Fold(
          open: _query.isEmpty,
          child: Padding(
            padding: const EdgeInsets.only(top: 12),
            child: ChoiceBar<BillFilter>(
              options: {for (final f in BillFilter.values) f: f.label},
              value: _filter,
              counts: {
                for (final f in BillFilter.values) f: all.where((i) => f.has(i, now)).length,
              },
              onChanged: (f) => setState(() => _filter = f),
            ),
          ),
        ),
        const SizedBox(height: 18),
        if (pages.isEmpty)
          _query.isEmpty
              ? switch (_filter) {
                  BillFilter.due => const EmptyState(
                    title: 'Nothing is due',
                    line: 'New bills land here until their day comes.',
                    compact: true,
                  ),
                  BillFilter.late => const EmptyState(
                    title: 'Nobody is late',
                    line: 'Bills move here the day after they were due.',
                    compact: true,
                  ),
                  BillFilter.paid => const EmptyState(
                    title: 'Nothing is paid yet',
                    line: 'Paid bills keep their receipt here.',
                    compact: true,
                  ),
                }
              : EmptyState(
                  title: 'No bill for “$_query”',
                  line: 'Try a first name, or “mess”.',
                  compact: true,
                ),
        for (final (title, bills) in pages)
          Padding(
            key: ValueKey('$_filter $title'),
            padding: const EdgeInsets.only(bottom: 18),
            child: _LedgerPage(title: title, bills: bills, now: now),
          ),
      ],
    );
  }
}

/// One sheet of the ledger: a line for each bill and the sum below.
class _LedgerPage extends StatelessWidget {
  const _LedgerPage({required this.title, required this.bills, required this.now});
  final String title;
  final List<Invoice> bills;
  final DateTime now;

  @override
  Widget build(BuildContext context) => Slip(
    paper: Paper.sky,
    lift: .6,
    bottom: SlipEdge.cut,
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
    // The sheet grows and shrinks with the number of its lines.
    child: Resize(
      child: GlideColumn(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(child: Text(title, style: T.heading.tint(Hues.slipInk))),
              Text(
                Fmt.rupees(bills.fold(0, (s, i) => s + i.amount)),
                style: T.figure.size(19).tint(Hues.slipInk),
              ),
            ],
          ),
          const SizedBox(height: 6),
          for (final b in bills)
            Column(key: ValueKey(b.id), children: [const DottedRule(), _Line(b, now)]),
        ],
      ),
    ),
  );
}

class _Line extends StatelessWidget {
  const _Line(this.bill, this.now);
  final Invoice bill;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final who = context.campus.people.byId(bill.studentId);
    final late = bill.overdue(now);
    final state = switch (bill.status) {
      InvoiceStatus.paid => '${bill.method}, ${Fmt.dayMonth(bill.paidAt!)}',
      InvoiceStatus.waived => 'Waived',
      InvoiceStatus.due =>
        bill.remindedToday(now) ? '${dueLine(bill, now)}, reminded today' : dueLine(bill, now),
    };
    return Press(
      onTap: () => context.openLink(AppLink(LinkKind.invoice, bill.id)),
      give: .985,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(
          children: [
            FaceAvatar.of(who, size: 36),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    who.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: T.lead.size(16).tint(Hues.slipInk),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    '${bill.title}. ${sentence(state)}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: T.small
                        .weight(late ? 600 : 500)
                        .tint(late ? Hues.stampRed : Hues.slipInkSoft),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Text(Fmt.rupees(bill.amount), style: T.figureSmall.size(16.5).tint(Hues.slipInk)),
          ],
        ),
      ),
    );
  }
}
