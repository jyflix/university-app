import '../../../core/core.dart';
import 'pot_scene.dart';

/// The buttons below the pot: send the money that was dropped in to the
/// student, or take it out again.
class SendLine extends StatelessWidget {
  const SendLine({super.key, required this.fill, required this.ward});
  final PotFill fill;
  final Person ward;

  void _send(BuildContext context) {
    final sum = fill.sum;
    final campus = context.campus;
    campus.wallet.topUp(ward.id, sum, byId: context.me.id);
    Buzz.thud(context);
    fill.empty();
    say(
      context,
      '${ward.first} knows the ${Fmt.rupees(sum)} came from you.',
      icon: Icons.savings_rounded,
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: fill,
    builder: (context, _) {
      final line = Padding(
        padding: const EdgeInsets.only(top: 18),
        child: fill.sum == 0
            ? Text(
                'Drag coins and notes into the pot, or tap them. No real money moves in this app.',
                style: T.body.tint(context.hues.inkSoft),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  CampusButton(
                    'Send ${Fmt.rupees(fill.sum)} to ${ward.first}',
                    icon: Icons.savings_rounded,
                    onTap: () => _send(context),
                  ),
                  CampusButton('Take it out again', tone: Tone.ghost, onTap: fill.empty),
                ],
              ),
      );
      return Resize(child: line);
    },
  );
}

/// How long the balance lasts at the pace of the last seven days, or null when
/// there is too little to go by.
String? lasts(WalletStore wallet, String id, DateTime now) {
  final days = [
    for (var i = 1; i <= 7; i++) wallet.spentOn(id, DateTime(now.year, now.month, now.day - i)),
  ];
  final pace = days.fold(0, (s, v) => s + v) / days.length;
  if (pace < 5) return null;
  final left = (wallet.balance(id) / pace).floor();
  if (left < 1) return 'Less than a day of spending';
  // A line break never comes between the number and its word.
  return left > 60
      ? 'Enough for two months and more'
      : 'Lasts about ${Fmt.plural(left, 'day').replaceAll(' ', '\u00A0')}';
}

/// A chart of what was spent on each of the last seven days, today included.
class SpentWeek extends StatefulWidget {
  const SpentWeek(this.studentId, {super.key});
  final String studentId;

  @override
  State<SpentWeek> createState() => _SpentWeekState();
}

class _SpentWeekState extends State<SpentWeek> {
  int? _on;

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final wallet = context.watch<WalletStore>();
    final days = [for (var i = 6; i >= 0; i--) DateTime(now.year, now.month, now.day - i)];
    final spent = [for (final d in days) wallet.spentOn(widget.studentId, d)];
    // While nothing was spent today, the chart opens on yesterday.
    final on = _on ?? (spent.last > 0 ? 6 : 5);
    final where = [
      for (final e in wallet.entries(widget.studentId))
        if (e.amount < 0 && sameDay(e.at, days[on])) e.what.split(',').first,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '${Fmt.rupees(spent.fold(0, (s, v) => s + v))} in seven days, ${Fmt.rupees((spent.fold(0, (s, v) => s + v) / 7).round())} a day.',
          style: T.body.tint(context.hues.inkSoft),
        ),
        const SizedBox(height: 8),
        Columns(
          values: spent,
          labels: [for (final d in days) Fmt.weekdayShort(d)],
          format: (v) => Fmt.rupees(v.round()),
          height: 118,
          initial: on,
          name: 'Spent each day',
          onPick: (i) => setState(() => _on = i),
        ),
        const SizedBox(height: 6),
        Text(
          where.isEmpty
              ? '${Fmt.day(days[on], now)}: nothing spent.'
              : '${Fmt.day(days[on], now)}: ${{...where}.join(', ')}.',
          style: T.body.tint(context.hues.inkSoft),
        ),
      ],
    );
  }
}

/// One line of the wallet.
class EntryRow extends StatelessWidget {
  const EntryRow(this.e, {super.key, required this.now, this.rule = true, this.dated = true});
  final WalletEntry e;
  final DateTime now;
  final bool rule;

  /// Whether the line names the day too, for places without a heading that does.
  final bool dated;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final gain = e.amount > 0;
    return CampusRow(
      title: e.what,
      sub: dated ? Fmt.dayTime(e.at, now) : Fmt.time(e.at),
      trailing: Text(
        '${gain ? '+' : ''}${Fmt.rupees(e.amount)}',
        style: T.figureSmall.size(17).tint(gain ? h.good : h.ink),
      ),
      pad: 10,
      rule: rule,
    );
  }
}
