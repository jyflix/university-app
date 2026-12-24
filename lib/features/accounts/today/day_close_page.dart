import 'dart:async';

import '../../../core/core.dart';
import 'till.dart';

/// Closes the day: the till prints everything that came in, Priya signs the
/// roll and it goes on the spike.
class DayClosePage extends StatefulWidget {
  const DayClosePage({super.key});

  @override
  State<DayClosePage> createState() => _DayClosePageState();
}

class _DayClosePageState extends State<DayClosePage> {
  final _scroll = ScrollController();
  bool _printed = false;
  bool _signed = false;
  bool _stamped = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(_follow);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Keeps the end of the roll in sight while it comes out.
  void _follow(Duration _) {
    if (!mounted || _printed || !_scroll.hasClients) return;
    final p = _scroll.position;
    if (p.pixels < p.maxScrollExtent) _scroll.jumpTo(p.pixels + (p.maxScrollExtent - p.pixels) * .14);
    WidgetsBinding.instance.addPostFrameCallback(_follow);
  }

  void _done() {
    Buzz.tap(context);
    setState(() => _printed = true);
    if (_scroll.hasClients) unawaited(_scroll.animateTo(_scroll.position.maxScrollExtent, duration: context.motion(Moves.brisk) + const Duration(milliseconds: 1), curve: Moves.ease));
  }

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final finance = context.watch<FinanceStore>();
    final paid = [for (final i in finance.paid.reversed) if (sameDay(i.paidAt!, now)) i];
    return CampusPage(
      title: _stamped ? 'The day is closed' : 'Close the day',
      controller: _scroll,
      footer: _stamped
          ? CampusButton('Put it on the spike', icon: Icons.push_pin_rounded, onTap: () => Navigator.of(context).pop())
          : CampusButton(_printed ? 'Sign the roll' : 'Printing', icon: _printed ? Icons.draw_rounded : null, busy: !_printed, onTap: _printed && !_signed ? () => setState(() => _signed = true) : null),
      children: [
        const SizedBox(height: 4),
        TillTop(sum: finance.collectedToday, busy: !_printed),
        Transform.translate(
          offset: const Offset(0, -20),
          child: PrintOut(
            onDone: _done,
            duration: Duration(milliseconds: 1500 + 90 * paid.length.clamp(0, 14)),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(26, 0, 26, 14),
              child: _Roll(paid: paid, late: finance.overdue, now: now, signed: _signed, stamped: _stamped, onSigned: () {
                if (mounted) setState(() => _stamped = true);
              }),
            ),
          ),
        ),
      ],
    );
  }
}

class _Roll extends StatelessWidget {
  const _Roll({required this.paid, required this.late, required this.now, required this.signed, required this.stamped, required this.onSigned});
  final List<Invoice> paid;
  final List<Invoice> late;
  final DateTime now;
  final bool signed;
  final bool stamped;
  final VoidCallback onSigned;

  @override
  Widget build(BuildContext context) {
    final people = context.campus.people;
    final ways = <String, int>{};
    for (final i in paid) {
      ways.update(i.method ?? 'Other', (s) => s + i.amount, ifAbsent: () => i.amount);
    }
    final sum = paid.fold(0, (s, i) => s + i.amount);
    return Stamped(
      down: stamped,
      corner: const Offset(16, 30),
      stamp: RubberStamp('CLOSED', sub: '${Fmt.dayMonth(now)}  ${Fmt.time(now)}'.toUpperCase(), size: 27, angle: -.14),
      child: Slip(
        paper: Paper.white,
        bottom: SlipEdge.zigzag,
        padding: const EdgeInsets.fromLTRB(18, 24, 18, 26),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SlipHead(title: 'Day roll', number: Fmt.dayMonth(now), issuer: 'Accounts office, ${University.short}'),
          const SizedBox(height: 14),
          if (paid.isEmpty) Text('No payments today.', style: T.body.tint(Hues.slipInk)),
          for (final i in paid) SlipLine('${Fmt.timeShort(i.paidAt!)}  ${people.byId(i.studentId).name}', Fmt.rupees(i.amount)),
          if (ways.isNotEmpty) ...[const SizedBox(height: 10), const DottedRule(), const SizedBox(height: 8)],
          for (final MapEntry(key: way, value: amount) in ways.entries) SlipLine(way, Fmt.rupees(amount)),
          const SizedBox(height: 6),
          SlipLine('All together', Fmt.rupees(sum), strong: true),
          const SizedBox(height: 8),
          Text(late.isEmpty ? 'Nobody is late.' : '${Fmt.plural(late.length, 'bill')} late, ${Fmt.rupees(late.fold(0, (s, i) => s + i.amount))} still out.', style: T.small.tint(Hues.slipInkSoft)),
          const SizedBox(height: 32),
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Signature(context.me.name, signed: signed, size: const Size(116, 40), onDone: onSigned),
              Text(context.me.name, style: T.tiny.tint(Hues.slipInkSoft)),
            ]),
          ]),
        ]),
      ),
    );
  }
}
