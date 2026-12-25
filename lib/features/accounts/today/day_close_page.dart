import 'dart:async';

import '../../../core/core.dart';
import 'day_roll.dart';
import 'till.dart';

/// Closes the day: the till prints everything that came in, Priya signs the
/// roll and it goes on the spike. Later it shows the signed roll.
class DayClosePage extends StatefulWidget {
  const DayClosePage({super.key});

  @override
  State<DayClosePage> createState() => _DayClosePageState();
}

class _DayClosePageState extends State<DayClosePage> {
  final _scroll = ScrollController();

  /// Whether it was closed before this page opened.
  late final bool _old;
  late bool _printed, _signed;
  DateTime? _closed;

  @override
  void initState() {
    super.initState();
    _closed = closedAt(context.campus, context.campus.clock.now);
    _old = _printed = _signed = _closed != null;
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

  void _close() {
    if (!mounted) return;
    closeDay(context.campus, context.me);
    setState(() => _closed = context.campus.clock.now);
  }

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final finance = context.watch<FinanceStore>();
    final closed = _closed;
    final paid = [for (final i in finance.paid.reversed) if (sameDay(i.paidAt!, now) && (closed == null || !i.paidAt!.isAfter(closed))) i];
    return CampusPage(
      title: closed == null ? 'Close the day' : 'The day is closed',
      controller: _scroll,
      footer: _old
          ? null
          : closed != null
              ? CampusButton('Put it on the spike', icon: Icons.push_pin_rounded, onTap: () => Navigator.of(context).pop())
              : CampusButton(_printed ? 'Sign the roll' : 'Printing', icon: _printed ? Icons.draw_rounded : null, busy: !_printed, onTap: _printed && !_signed ? () => setState(() => _signed = true) : null),
      children: [
        const SizedBox(height: 4),
        TillTop(sum: finance.collectedToday, busy: !_printed),
        Transform.translate(
          offset: const Offset(0, -20),
          child: _Print(
            old: _old,
            onDone: _done,
            duration: Duration(milliseconds: 1500 + 90 * paid.length.clamp(0, 14)),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(26, 0, 26, 14),
              child: _Roll(paid: paid, late: finance.overdue, now: closed ?? now, signed: _signed, stamped: closed != null, onSigned: _close),
            ),
          ),
        ),
        if (closed != null)
          Appear(child: Text('${context.campus.people.persona(Role.admin).styled} has a copy.', textAlign: TextAlign.center, style: T.body.tint(context.hues.inkSoft))),
      ],
    );
  }
}

/// Comes out of the till, unless it has done so before.
class _Print extends StatelessWidget {
  const _Print({required this.old, required this.duration, required this.onDone, required this.child});
  final bool old;
  final Duration duration;
  final VoidCallback onDone;
  final Widget child;

  @override
  Widget build(BuildContext context) => old ? child : PrintOut(duration: duration, onDone: onDone, child: child);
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
