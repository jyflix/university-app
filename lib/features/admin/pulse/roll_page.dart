import '../../../core/core.dart';
import 'part_page.dart';
import 'parts.dart';

/// The registrar's copy of the last day roll, the list of a day's payments that
/// the accounts office has signed.
class RollPage extends StatelessWidget {
  const RollPage({super.key});

  @override
  Widget build(BuildContext context) {
    final finance = context.watch<FinanceStore>();
    final now = context.watchNow();
    if (finance.rolls.isEmpty) return const PartPage(Part.fees);
    final at = finance.rolls.first;
    final priya = context.campus.people.persona(Role.accounts);
    return CampusPage(
      title: sameDay(at, now) ? 'The day is closed' : 'The last day roll',
      children: [
        const SizedBox(height: 4),
        Text(
          '${priya.first} signed the roll ${Fmt.at(at, now)}.',
          style: T.body.tint(context.hues.inkSoft),
        ),
        const SizedBox(height: 18),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 26),
          child: DayRoll(closed: at),
        ),
        const SizedBox(height: 10),
        CampusRow(
          title: 'Bills past their day',
          trailing: Icon(Icons.chevron_right_rounded, color: context.hues.inkFaint),
          onTap: () => PartPage.open(context, Part.fees),
        ),
        CampusRow(
          leading: FaceAvatar.of(priya),
          title: priya.styled,
          sub: priya.title,
          trailing: RoundButton(
            Icons.chat_bubble_rounded,
            label: 'Write to ${priya.first}',
            onTap: () => context.writeTo(priya),
          ),
          onTap: () => context.showPerson(priya),
          rule: false,
        ),
      ],
    );
  }
}
