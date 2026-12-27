import '../../../../core/core.dart';
import '../others/item_page.dart';
import 'branch.dart';
import 'classes_hit.dart';
import 'leave_form.dart';

/// My leave: what is left of the year's twelve days, and what became of every
/// request. With [id], one request and the classes it touches.
class LeavePage extends StatelessWidget {
  const LeavePage({super.key, this.id});
  final String? id;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LeaveStore>();
    final now = context.watchNow();
    final leave = id == null ? null : store.all.where((l) => l.id == id).firstOrNull;
    if (id != null && leave == null) return const DeadEnd(LinkKind.leave);
    final person = leave == null ? context.me : context.campus.people.byId(leave.personId);
    final asked = store
        .of(person.id)
        .where((l) => l.status == LeaveStatus.pending)
        .fold(0, (s, l) => s + l.days);
    final balance = store.balance(person.id);
    final left = (balance - asked).clamp(0, LeaveBranch.days);
    final registrar = context.campus.people.persona(Role.admin);
    final hour = now.hour + now.minute / 60;
    final dim = context.hues.dark ? .22 : 0.0;
    final sky = SkyTone.at(hour, dim: dim);
    final (line, below) = switch (leave) {
      null => (
        left == 0 ? 'Nothing left' : '${Fmt.plural(left, 'day')} left',
        asked > 0
            ? '${registrar.first} decides about $asked more.'
            : 'Out of twelve. The branch does not mind a shake.',
      ),
      Leave(status: LeaveStatus.pending) => (
        'Not decided yet',
        '${Fmt.plural(leave.days, 'gold leaf', 'gold leaves')} for ${registrar.first} to grant.',
      ),
      Leave(status: LeaveStatus.approved) => (
        leave.to.isBefore(dateOnly(now))
            ? 'It was granted'
            : (leave.from.isBefore(dateOnly(now))
                  ? 'You are off'
                  : 'Off ${Fmt.onDay(leave.from, now)}'),
        '${Fmt.plural(left, 'day')} left this year.',
      ),
      // The reason is written on the slip.
      Leave(status: LeaveStatus.declined) => (
        'Not this time',
        'The leaves are back on the branch.',
      ),
    };
    return ScenePage(
      title: 'Leave',
      ink: sky.barInk,
      height: 430,
      picture: 210,
      headline: SceneTitle(line, above: 'Casual leave', below: below, ink: sky.ink),
      scene: (context, clear) => Stack(
        fit: StackFit.expand,
        children: [
          Sky(hour: hour, dim: dim, sun: false, clouds: 4),
          LeaveBranch(left: left, asked: asked, top: clear + 24, hour: hour),
        ],
      ),
      footer: leave == null
          ? Builder(
              builder: (button) => CampusButton(
                'Ask for leave',
                icon: Icons.edit_calendar_rounded,
                onTap: left == 0
                    ? null
                    : () => button.pushPaper(const LeaveForm(), paper: Paper.buff),
              ),
            )
          : null,
      children: leave == null ? _list(context, store, now) : _one(context, leave, registrar),
    );
  }

  List<Widget> _list(BuildContext context, LeaveStore store, DateTime now) {
    final mine = store.of(context.me.id);
    if (mine.isEmpty) {
      return [
        const SizedBox(height: 20),
        Text(
          'No requests yet. Pick the days, say why, and name someone who stands in for you.',
          style: T.body.size(16.5).tint(context.hues.inkSoft),
        ),
      ];
    }
    return [
      const SectionHead('Your requests', top: 20),
      for (final (i, l) in mine.indexed)
        Padding(
          key: ValueKey(l.id),
          padding: EdgeInsets.only(bottom: i == mine.length - 1 ? 0 : 12),
          child: Appear(
            index: i,
            child: Press(
              onTap: () => context.openLink(AppLink(LinkKind.leave, l.id)),
              give: .98,
              child: SlipNote(
                paper: Paper.buff,
                icon: switch (l.status) {
                  LeaveStatus.pending => Icons.hourglass_top_rounded,
                  LeaveStatus.approved => Icons.check_circle_rounded,
                  LeaveStatus.declined => Icons.block_rounded,
                },
                title: l.days == 1
                    ? Fmt.date(l.from)
                    : '${Fmt.dayMonth(l.from)} to ${Fmt.dayMonth(l.to)}',
                line:
                    '${l.reason}. ${switch (l.status) {
                      LeaveStatus.pending => 'Not decided',
                      LeaveStatus.approved => 'Granted',
                      LeaveStatus.declined => 'Declined',
                    }}',
                figure: '${l.days} d',
                urgent: l.status == LeaveStatus.declined,
              ),
            ),
          ),
        ),
    ];
  }

  List<Widget> _one(BuildContext context, Leave leave, Person registrar) {
    final people = context.campus.people;
    final who = people.byId(leave.personId);
    context.watch<TimetableStore>();
    final classes = context.campus.leave.classesOf(leave);
    final declined = leave.status == LeaveStatus.declined;
    return [
      const SizedBox(height: 18),
      SlipHero(id: '${LinkKind.leave}-${leave.id}', child: LeaveSlip(leave)),
      const SizedBox(height: 18),
      Hands([
        Hand(who, 'Asked', leave.askedAt),
        Hand(
          registrar,
          declined ? 'Declined' : (leave.decidedAt == null ? 'Decides' : 'Granted'),
          leave.decidedAt,
          stopped: declined,
        ),
      ]),
      if (leave.status == LeaveStatus.pending) ...[
        const SizedBox(height: 22),
        Handoff(to: Role.admin, doing: 'to decide', link: AppLink(LinkKind.leave, leave.id)),
      ],
      if (declined) ...[
        const SizedBox(height: 18),
        CampusButton(
          'Ask for other days',
          icon: Icons.edit_calendar_rounded,
          onTap: () => context.push(const LeaveForm()),
        ),
      ],
      if (classes.isNotEmpty) ...[
        SectionHead('${Fmt.plural(classes.length, 'class', 'classes')} in that time'),
        ClassesHit(
          classes,
          cover: people.find(leave.coverId),
          settled: leave.status == LeaveStatus.approved,
        ),
      ],
      if (leave.status == LeaveStatus.pending && leave.personId == context.me.id) ...[
        const SizedBox(height: 18),
        CampusButton('Take it back', tone: Tone.ghost, onTap: () => _takeBack(context, leave)),
      ],
    ];
  }

  void _takeBack(BuildContext context, Leave leave) {
    Buzz.tap(context);
    say(context, 'Request taken back', icon: Icons.undo_rounded, paper: Paper.buff);
    Navigator.of(context).pop();
    context.campus.leave.withdraw(leave.id);
  }
}
