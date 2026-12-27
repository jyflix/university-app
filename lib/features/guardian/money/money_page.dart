import '../../../core/core.dart';
import '../kite/ward_day.dart';
import 'bill_page.dart';
import 'ledger.dart';
import 'limit_dial.dart';
import 'pot_scene.dart';

/// The guardian's third tab: a pot to put pocket money in, the bills, what the
/// student spent, and their daily limit.
class MoneyPage extends StatefulWidget {
  const MoneyPage({super.key});

  @override
  State<MoneyPage> createState() => _MoneyPageState();
}

class _MoneyPageState extends State<MoneyPage> {
  final _fill = PotFill();

  @override
  void dispose() {
    _fill.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final ward = context.ward;
    final wallet = context.watch<WalletStore>();
    final bills = context.watch<FinanceStore>().dueFor(ward.id);
    final entries = wallet.entries(ward.id);
    return SceneHome(
      title: 'Money',
      height: 470,
      ink: Colors.white,
      edge: SceneEdge.flat,
      scene: PotScene(
        fill: _fill,
        hour: now.hour + now.minute / 60,
        top: MediaQuery.paddingOf(context).top + 74,
      ),
      headline: SceneHeadline(
        like: const SceneTitle(
          '₹',
          above: 'In the pot',
          below: 'Lasts about\ntwo lines',
          ink: Colors.white,
          size: 48,
        ),
        child: _Balance(
          wallet.balance(ward.id),
          name: ward.first,
          below: lasts(wallet, ward.id, now),
        ),
      ),
      children: [
        SendLine(fill: _fill, ward: ward),
        SectionHead(
          bills.isEmpty ? 'Bills' : 'To pay',
          action: 'All bills',
          onAction: () => context.openLink(const AppLink(LinkKind.invoice)),
        ),
        if (bills.isEmpty)
          Text('All paid. The next bill lands here.', style: T.body.tint(context.hues.inkSoft))
        else
          for (final (i, b) in bills.indexed)
            Padding(
              key: ValueKey(b.id),
              padding: EdgeInsets.only(top: i == 0 ? 2 : 12),
              child: BillSlip(b),
            ),
        const SectionHead('The last seven days'),
        SpentWeek(ward.id),
        const SizedBox(height: 10),
        for (final (i, e) in entries.take(3).indexed)
          EntryRow(e, key: ObjectKey(e), now: now, rule: i < 2),
        const SizedBox(height: 8),
        CampusButton(
          'Everything in and out',
          tone: Tone.quiet,
          onTap: () => context.openLink(const AppLink(LinkKind.wallet)),
        ),
        const SectionHead('Daily limit'),
        LimitDial(ward.id),
        PaidThisYear(ward.id),
      ],
    );
  }
}

/// The balance, written on the wall beside the pot.
class _Balance extends StatelessWidget {
  const _Balance(this.balance, {required this.name, required this.below});
  final int balance;
  final String name;
  final String? below;

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: 1.15,
    child: Align(
      alignment: Alignment.centerLeft,
      heightFactor: 1,
      child: FractionallySizedBox(
        widthFactor: .4,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'In $name’s pot',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: T.label.size(16).tint(Colors.white.withValues(alpha: .92)),
            ),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: RollingNumber(
                balance,
                prefix: '₹',
                style: T.display.size(48).tint(Colors.white),
              ),
            ),
            if (below != null) ...[
              const SizedBox(height: 6),
              Text(
                below!,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: T.body.size(16).weight(520).tint(Colors.white.withValues(alpha: .92)),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}

/// The page of the student's wallet: the pot, the daily limit, and everything
/// that ever went in or out.
class WalletPage extends StatefulWidget {
  const WalletPage({super.key, this.limit = false});

  /// Whether the page was opened for the daily limit. Then its knob comes first.
  final bool limit;

  @override
  State<WalletPage> createState() => _WalletPageState();
}

class _WalletPageState extends State<WalletPage> {
  final _fill = PotFill();

  /// The daily limit when the page was opened.
  late final int _was = context.campus.wallet.dailyLimit(context.ward.id);

  @override
  void dispose() {
    _fill.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final ward = context.ward;
    final wallet = context.watch<WalletStore>();
    final entries = wallet.entries(ward.id);
    final days = <DateTime, List<WalletEntry>>{};
    for (final e in entries) {
      (days[dateOnly(e.at)] ??= []).add(e);
    }
    final knob = LimitDial(ward.id), changed = wallet.dailyLimit(ward.id) != _was;
    return CampusPage(
      title: widget.limit ? 'Daily limit' : '${ward.first}’s pot',
      lead:
          '${Fmt.rupees(wallet.balance(ward.id))} in ${widget.limit ? 'the pot' : 'it'}${switch (lasts(wallet, ward.id, now)) {
            final l? => '. $l',
            null => '',
          }}.',
      children: [
        if (widget.limit) ...[
          const SizedBox(height: 14),
          knob,
          if (changed)
            const Padding(
              padding: EdgeInsets.only(top: 18),
              child: Handoff(
                to: Role.student,
                doing: 'to order now',
                link: AppLink(LinkKind.order),
              ),
            ),
          const SizedBox(height: 28),
        ],
        const SizedBox(height: 6),
        ClipRSuperellipse(
          borderRadius: BorderRadius.circular(26),
          child: SizedBox(
            height: 330,
            child: PotScene(fill: _fill, hour: now.hour + now.minute / 60, top: 26),
          ),
        ),
        SendLine(fill: _fill, ward: ward),
        if (!widget.limit) ...[const SectionHead('Daily limit'), knob],
        const SectionHead('The last seven days'),
        SpentWeek(ward.id),
        if (entries.isEmpty)
          const EmptyState(
            title: 'Nothing yet',
            line: 'What goes in and out shows here.',
            compact: true,
          ),
        for (final d in days.entries) ...[
          SectionHead(Fmt.day(d.key, now)),
          for (final e in d.value)
            EntryRow(e, key: ObjectKey(e), now: now, dated: false, rule: e != d.value.last),
        ],
      ],
    );
  }
}
