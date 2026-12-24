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
    final late = finance.overdue, today = finance.collectedToday;
    const ink = Color(0xFFFFF4E2);
    final line = today == 0 ? 'Nothing in yet' : '${Fmt.rupees(today)} in today';
    final headline = SceneTitle(
      line,
      // The jar needs its room, so a long sum is written smaller.
      size: line.length > 16 ? 34 * 16 / line.length : 34,
      below: late.isEmpty ? 'Nobody is late' : '${Fmt.plural(late.length, 'bill')} late, ${Fmt.rupees(late.fold(0, (s, i) => s + i.amount))}',
      ink: ink,
    );
    void bills(BillFilter filter) => context.push(BillsPage(filter: filter));
    void write() => context.push(const BillForm());
    void close() => context.push(const DayClosePage());
    return Letters(
      child: SceneHome(
        title: 'Today',
        height: 456,
        ink: ink,
        edge: SceneEdge.flat,
        actions: [SceneAction(Icons.post_add_rounded, 'Write a bill', write)],
        headline: IgnorePointer(child: headline),
        scene: JarScene(clear: SceneTitle.clearOf(context, headline), onSpike: () => bills(BillFilter.paid), onCalculator: write, onTill: close),
        children: [
          LateBills(onAll: () => bills(BillFilter.late)),
          TodaysMoney(onAll: () => bills(BillFilter.paid)),
          const Fortnight(),
          const SizedBox(height: 26),
          CampusButton('Close the day', icon: Icons.receipt_long_rounded, tone: Tone.quiet, onTap: close),
        ],
      ),
    );
  }
}
