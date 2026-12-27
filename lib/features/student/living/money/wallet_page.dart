import '../../../../core/core.dart';
import 'ask_guardian.dart';
import 'gullak_view.dart';

/// The page of the canteen wallet: the balance as coins in a gullak, the spending
/// of the last seven days, and every payment in and out.
class WalletPage extends StatefulWidget {
  const WalletPage({super.key});

  @override
  State<WalletPage> createState() => _WalletPageState();
}

class _WalletPageState extends State<WalletPage> {
  bool _asked = false;

  Future<void> _ask() async {
    if (await askForMoney(context) && mounted) setState(() => _asked = true);
  }

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final wallet = context.watch<WalletStore>();
    final me = context.me;
    final now = context.watchNow();
    final balance = wallet.balance(me.id),
        limit = wallet.dailyLimit(me.id),
        spent = wallet.spentToday(me.id);
    final left = limit - spent;
    return CampusPage(
      title: 'Wallet',
      footer: CampusButton(
        'Ask ${guardianOf(context).first} for money',
        icon: Icons.chat_bubble_rounded,
        onTap: _ask,
      ),
      children: [
        RollingNumber(balance, prefix: '₹', style: T.figureLarge.size(60)),
        const SizedBox(height: 4),
        Text(switch (left) {
          _ when limit == 0 =>
            'No daily limit. ${spent == 0 ? 'Nothing spent today.' : '${Fmt.rupees(spent)} spent today.'}',
          <= 0 => 'Today’s limit of ${Fmt.rupees(limit)} is used up. It starts again at midnight.',
          _ =>
            spent == 0
                ? 'Nothing spent today. The limit is ${Fmt.rupees(limit)}.'
                : '${Fmt.rupees(spent)} spent today. ${Fmt.rupees(left)} more is allowed.',
        }, style: T.body.size(16).tint(left <= 0 && limit > 0 ? h.bad : h.inkSoft)),
        GullakView(balance: balance),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(child: Text('Drag the pot to shake it.', style: T.small.tint(h.inkSoft))),
            CampusButton(
              'Add your own',
              tone: Tone.quiet,
              small: true,
              wide: false,
              onTap: () => addByUpi(context),
            ),
          ],
        ),
        Fold(
          open: _asked,
          child: const Padding(
            padding: EdgeInsets.only(top: 18),
            child: Handoff(
              to: Role.guardian,
              doing: 'to add money',
              link: AppLink(LinkKind.wallet),
            ),
          ),
        ),
        _Week(wallet, me.id, now),
        ..._days(context, wallet.entries(me.id), now),
      ],
    );
  }

  List<Widget> _days(BuildContext context, List<WalletEntry> entries, DateTime now) {
    final h = context.hues;
    return [
      const SectionHead('In and out'),
      for (final (i, e) in entries.indexed) ...[
        if (i == 0 || !sameDay(entries[i - 1].at, e.at))
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : 18, bottom: 2),
            child: Text(Fmt.day(e.at, now), style: T.label.tint(h.inkSoft)),
          ),
        CampusRow(
          pad: 10,
          title: e.what,
          sub: Fmt.time(e.at),
          rule: i < entries.length - 1 && sameDay(entries[i + 1].at, e.at),
          trailing: Text(
            '${e.amount > 0 ? '+' : ''}${Fmt.rupees(e.amount)}',
            style: T.figureSmall.size(17.5).tint(e.amount > 0 ? h.good : h.ink),
          ),
        ),
      ],
    ];
  }
}

/// A chart of the spending on each of the last seven days, with the daily limit.
class _Week extends StatelessWidget {
  const _Week(this.wallet, this.id, this.now);
  final WalletStore wallet;
  final String id;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final days = [for (var i = 6; i >= 0; i--) DateTime(now.year, now.month, now.day - i)];
    final spent = [for (final d in days) wallet.spentOn(id, d)];
    final sum = spent.fold(0, (a, b) => a + b);
    final limit = wallet.dailyLimit(id);
    final last = spent.lastIndexWhere((v) => v > 0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHead('The last seven days'),
        Text(
          sum == 0
              ? 'Nothing spent.'
              : '${Fmt.rupees(sum)} spent, about ${Fmt.rupees((sum / 7).round())} a day.',
          style: T.body.tint(context.hues.inkSoft),
        ),
        const SizedBox(height: 16),
        Columns(
          name: 'Spending over seven days',
          values: spent,
          labels: [for (final d in days) Fmt.weekdayShort(d)],
          format: (v) => Fmt.rupees(v.round()),
          goal: limit == 0 ? null : limit,
          goalLabel: limit == 0 ? null : 'Daily limit ${Fmt.rupees(limit)}',
          initial: last < 0 ? null : last,
        ),
      ],
    );
  }
}
