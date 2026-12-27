import '../../../core/core.dart';

/// What the office took in on each of the last fourteen days.
class Fortnight extends StatefulWidget {
  const Fortnight({super.key});

  @override
  State<Fortnight> createState() => _FortnightState();
}

class _FortnightState extends State<Fortnight> {
  int? _on;

  @override
  Widget build(BuildContext context) {
    final finance = context.watch<FinanceStore>();
    final now = context.watchNow();
    if (finance.daily.isEmpty) return const SizedBox.shrink();
    final values = [...finance.daily.take(finance.daily.length - 1), finance.collectedToday];
    final days = [for (var i = values.length - 1; i >= 0; i--) dayPlus(now, -i)];
    final best = values.indexOf(values.reduce((a, b) => a > b ? a : b));
    final sum = values.fold(0, (a, b) => a + b);
    final on = _on ?? best;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHead('The last two weeks'),
        Text(
          '${Fmt.rupeesShort(sum)} came in. ${on == best ? 'The best day was ${Fmt.weekday(days[best])}, ${Fmt.dayMonth(days[best])}.' : '${Fmt.day(days[on], now)} brought ${values[on] == 0 ? 'nothing' : Fmt.rupeesShort(values[on])}.'}',
          style: T.body.tint(context.hues.inkSoft),
        ),
        const SizedBox(height: 8),
        Columns(
          values: values,
          labels: [
            for (final (i, d) in days.indexed)
              (values.length - 1 - i).isEven || i == on ? '${d.day}' : '',
          ],
          format: (v) => Fmt.rupeesShort(v.round()),
          height: 120,
          initial: best,
          name: 'Money in, by day',
          onPick: (i) => setState(() => _on = i),
        ),
      ],
    );
  }
}

/// The latest payments of today, four at most. [onAll] opens the rest.
class TodaysMoney extends StatelessWidget {
  const TodaysMoney({super.key, required this.onAll});
  final VoidCallback onAll;

  static const _shown = 4;

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final paid = [
      for (final i in context.watch<FinanceStore>().paid)
        if (sameDay(i.paidAt!, now)) i,
    ];
    final people = context.campus.people;
    return GlideColumn(
      children: [
        SectionHead(
          'Came in today',
          action: paid.length > _shown ? 'All ${paid.length}' : null,
          onAction: onAll,
        ),
        if (paid.isEmpty)
          Text(
            'Nothing so far. Payments from phones and from the counter drop into the jar by themselves.',
            style: T.body.tint(context.hues.inkSoft),
          ),
        for (final (i, b) in paid.take(_shown).indexed)
          CampusRow(
            key: ValueKey(b.id),
            title: people.byId(b.studentId).name,
            sub: '${b.title}. ${b.method}, ${Fmt.time(b.paidAt!)}',
            leading: FaceAvatar.of(people.byId(b.studentId)),
            trailing: Text(Fmt.rupees(b.amount), style: T.figureSmall.size(17)),
            onTap: () => context.openLink(AppLink(LinkKind.invoice, b.id)),
            rule: i < paid.length - 1 && i < _shown - 1,
          ),
      ],
    );
  }
}
