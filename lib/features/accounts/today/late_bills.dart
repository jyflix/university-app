import '../../../core/core.dart';
import '../mail/letters.dart';
import '../mail/payer.dart';

/// The first four bills past their day, the oldest first. Touch a face to send
/// a reminder to whoever pays, or remind everybody who is late at once.
class LateBills extends StatefulWidget {
  const LateBills({super.key, required this.onAll});
  final VoidCallback onAll;

  @override
  State<LateBills> createState() => _LateBillsState();
}

class _LateBillsState extends State<LateBills> {
  static const _shown = 4;
  final _faces = <String, GlobalKey>{};
  final _slips = <String, GlobalKey>{};
  final _button = GlobalKey();

  /// Bills whose letter is in the air.
  final _air = <String>{};

  GlobalKey _key(Map<String, GlobalKey> of, String id) => of.putIfAbsent(id, GlobalKey.new);

  void _remind(Invoice bill) {
    setState(() => _air.add(bill.id));
    context.campus.finance.remind(bill.id);
    Letters.of(context).send(
      _slips[bill.id]!.currentContext!,
      _faces[bill.id]!.currentContext!,
      onDone: () => _landed([bill.id]),
    );
  }

  void _remindAll(List<Invoice> bills) {
    final here = [
      for (final b in bills)
        if (_faces[b.id]?.currentContext != null) b,
    ];
    setState(() => _air.addAll([for (final b in here) b.id]));
    for (final b in bills) {
      context.campus.finance.remind(b.id);
    }
    Letters.of(context).sendAll(
      _button.currentContext!,
      [for (final b in here) _faces[b.id]!.currentContext!],
      onLand: (i) => _landed([here[i].id]),
      onDone: () => _landed([for (final b in here) b.id]),
    );
  }

  void _landed(List<String> ids) {
    if (mounted) setState(() => _air.removeAll(ids));
  }

  @override
  Widget build(BuildContext context) {
    final late = context.watch<FinanceStore>().overdue;
    final now = context.watchNow();
    if (late.isEmpty) {
      return const Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHead('Late'),
          EmptyState(
            title: 'Nobody is late',
            line: 'Bills land here the day after they were due.',
            compact: true,
          ),
        ],
      );
    }
    final rest = [
      for (final b in late)
        if (!b.remindedToday(now)) b,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHead(
          'Late',
          top: 20,
          action: late.length > _shown ? 'All ${late.length}' : null,
          onAction: widget.onAll,
        ),
        for (final b in late.take(_shown))
          Padding(
            key: ValueKey(b.id),
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              children: [
                Expanded(
                  child: Press(
                    onTap: () => context.openLink(AppLink(LinkKind.invoice, b.id)),
                    give: .98,
                    child: SlipHero(
                      key: _key(_slips, b.id),
                      id: '${LinkKind.invoice}-${b.id}',
                      child: _LateSlip(b, now),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                _Payer(
                  key: _key(_faces, b.id),
                  who: payerOf(context.campus, b),
                  sent: b.remindedToday(now) && !_air.contains(b.id),
                  onTap: b.remindedToday(now) ? null : () => _remind(b),
                ),
              ],
            ),
          ),
        const SizedBox(height: 6),
        Swap(
          child: rest.isEmpty
              ? Text(
                  'Everyone who is late has a letter from today.',
                  key: const ValueKey('sent'),
                  style: T.body.tint(context.hues.inkSoft),
                )
              : CampusButton(
                  key: _button,
                  rest.length == 1
                      ? 'Remind ${payerOf(context.campus, rest.first).first}'
                      : 'Remind ${rest.length == late.length ? 'all ${rest.length}' : 'the other ${rest.length}'}',
                  icon: Icons.send_rounded,
                  onTap: () => _remindAll(rest),
                ),
        ),
      ],
    );
  }
}

/// A late bill in two lines: who and how much, how late and for what.
class _LateSlip extends StatelessWidget {
  const _LateSlip(this.bill, this.now);
  final Invoice bill;
  final DateTime now;

  @override
  Widget build(BuildContext context) => Slip(
    paper: Paper.sky,
    lift: .6,
    padding: const EdgeInsets.fromLTRB(15, 13, 15, 15),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Expanded(
              child: Text(
                context.campus.people.byId(bill.studentId).name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: T.lead.weight(680).tint(Hues.slipInk),
              ),
            ),
            const SizedBox(width: 8),
            Text(Fmt.rupees(bill.amount), style: T.figure.size(21).tint(Hues.slipInk)),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          '${sentence(dueLine(bill, now))}. ${bill.title}',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: T.small.weight(560).tint(Hues.stampRed),
        ),
      ],
    ),
  );
}

/// The face a letter goes to, with a word on whether it has gone.
class _Payer extends StatelessWidget {
  const _Payer({super.key, required this.who, required this.sent, required this.onTap});
  final Person who;
  final bool sent;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    return Press(
      onTap: onTap,
      give: .92,
      label: sent ? '${who.name} got a reminder today' : 'Send ${who.name} a reminder',
      child: SizedBox(
        width: 58,
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.1,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  FaceAvatar.of(who, size: 44),
                  Positioned(
                    right: -7,
                    bottom: -4,
                    child: AnimatedContainer(
                      duration: context.motion(Moves.brisk),
                      width: 23,
                      height: 23,
                      decoration: BoxDecoration(
                        color: sent ? h.good : h.bloom,
                        shape: BoxShape.circle,
                        border: Border.all(color: h.ground, width: 2),
                      ),
                      child: Icon(
                        sent ? Icons.check_rounded : Icons.mail_rounded,
                        size: 12.5,
                        color: sent ? h.ground : h.onBloom,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                sent ? 'Sent' : 'Remind',
                style: T.tiny.weight(640).tint(sent ? h.inkSoft : h.bloomText),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
