import '../../../core/core.dart';
import '../bills/bill_form.dart';
import '../bills/bills_page.dart';
import '../jar/jar_scene.dart';
import '../mail/letters.dart';
import 'day_close_page.dart';
import 'fortnight.dart';
import 'late_bills.dart';

/// The accounts officer's day: the jar on the counter, who is late, and what
/// came in.
class AccountsToday extends StatelessWidget {
  const AccountsToday({super.key});

  @override
  Widget build(BuildContext context) {
    final finance = context.watch<FinanceStore>();
    context.watchNow();
    final closed = finance.closedAt;
    final late = finance.overdue, today = finance.collectedToday;
    const ink = Color(0xFFFFF4E2);
    final line = today == 0 ? 'Nothing in yet' : '${Fmt.rupees(today)} in today';
    final headline = SceneTitle(
      line,
      oneLine: true,
      below: closed != null
          ? 'Closed at ${Fmt.time(closed)}'
          : late.isEmpty
          ? 'Nobody is late'
          : '${Fmt.plural(late.length, 'bill')} late, ${Fmt.rupees(late.fold(0, (s, i) => s + i.amount))}',
      ink: ink,
    );
    void bills(BillFilter filter) => context.push(BillsPage(filter: filter));
    void write() => context.push(const BillForm());
    void close() => context.push(const DayClosePage());
    return Letters(
      child: SceneHome(
        title: 'Today',
        height: 456,
        picture: 216,
        ink: ink,
        edge: SceneEdge.flat,
        actions: [SceneAction(Icons.post_add_rounded, 'Write a bill', write)],
        headline: headline,
        scene: JarScene(
          clear: SceneTitle.clearOf(context, headline),
          onSpike: () => bills(BillFilter.paid),
          onCalculator: write,
          onTill: close,
        ),
        children: [
          const OutageLine('admin'),
          LateBills(onAll: () => bills(BillFilter.late)),
          TodaysMoney(onAll: () => bills(BillFilter.paid)),
          const Fortnight(),
          const SizedBox(height: 26),
          CampusButton(
            closed == null ? 'Close the day' : 'See the day roll',
            icon: Icons.receipt_long_rounded,
            tone: Tone.quiet,
            onTap: close,
          ),
        ],
      ),
    );
  }
}
