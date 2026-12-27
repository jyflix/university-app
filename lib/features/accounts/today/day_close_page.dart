import 'dart:async';

import '../../../core/core.dart';
import 'till.dart';

/// Closes the day: the till prints everything that came in, the accounts
/// officer signs the roll and it goes on the spike. Once the day is closed, the
/// page shows the signed roll.
class DayClosePage extends StatefulWidget {
  const DayClosePage({super.key});

  @override
  State<DayClosePage> createState() => _DayClosePageState();
}

class _DayClosePageState extends State<DayClosePage> {
  final _scroll = PageScroll();

  /// Whether the day was closed before this page opened.
  late final bool _old;
  late bool _printed, _signed;
  DateTime? _closed;

  @override
  void initState() {
    super.initState();
    _closed = context.campus.finance.closedAt;
    _old = _printed = _signed = _closed != null;
    _scroll.follow(() => mounted && !_printed);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _done() {
    Buzz.tap(context);
    setState(() => _printed = true);
    if (_scroll.hasClients) {
      unawaited(
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: context.motion(Moves.brisk) + const Duration(milliseconds: 1),
          curve: Moves.ease,
        ),
      );
    }
  }

  void _close() {
    if (!mounted) return;
    context.campus.finance.closeDay(context.me.id);
    setState(() => _closed = context.campus.clock.now);
  }

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final finance = context.watch<FinanceStore>();
    final closed = _closed;
    final paid = [
      for (final i in finance.paid.reversed)
        if (sameDay(i.paidAt!, now) && (closed == null || !i.paidAt!.isAfter(closed))) i,
    ];
    return CampusPage(
      title: closed == null ? 'Close the day' : 'The day is closed',
      controller: _scroll,
      footer: _old
          ? null
          : closed != null
          ? CampusButton(
              'Put it on the spike',
              icon: Icons.push_pin_rounded,
              onTap: () => Navigator.of(context).pop(),
            )
          : CampusButton(
              _printed ? 'Sign the roll' : 'Printing',
              icon: _printed ? Icons.draw_rounded : null,
              busy: !_printed,
              onTap: _printed && !_signed ? () => setState(() => _signed = true) : null,
            ),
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
              child: DayRoll(closed: closed, signed: _signed, onSigned: _close),
            ),
          ),
        ),
        if (closed != null)
          Appear(
            child: Text(
              '${context.campus.people.persona(Role.admin).styled} has a copy.',
              textAlign: TextAlign.center,
              style: T.body.tint(context.hues.inkSoft),
            ),
          ),
      ],
    );
  }
}

/// Lets [child] come out of the till like a printed roll. When [old] is true it
/// is simply there.
class _Print extends StatelessWidget {
  const _Print({
    required this.old,
    required this.duration,
    required this.onDone,
    required this.child,
  });
  final bool old;
  final Duration duration;
  final VoidCallback onDone;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      old ? child : PrintOut(duration: duration, onDone: onDone, child: child);
}
