import '../../../../core/core.dart';
import 'work_glyph.dart';

/// One assignment in a list, with what happened to it so far.
class WorkRow extends StatelessWidget {
  const WorkRow(this.a, {super.key, this.rule = true});
  final Assignment a;
  final bool rule;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<WorkStore>();
    final now = context.watchNow();
    final me = context.me;
    final state = store.stateOf(a, me.id);
    final handed = store.submission(a.id, me.id);
    final course = context.campus.timetable.course(a.code);
    return CampusRow(
      leading: WorkGlyph(state: state, tone: context.hues.tone(course.tone), score: handed?.score),
      title: a.title,
      sub: switch (state) {
        WorkState.open => course.name,
        WorkState.submitted =>
          'Handed in ${Fmt.ago(handed!.at, now)}. ${context.campus.people.byId(course.teacherId).styled} marks it.',
        WorkState.marked => handed!.feedback ?? course.name,
        WorkState.late || WorkState.missed => 'Was due ${Fmt.dayTimeIn(a.due, now)}',
      },
      trailing: switch (state) {
        WorkState.open => Pill(
          _left(a.due, now),
          tone: a.due.difference(now).inHours < 30 ? PillTone.warn : PillTone.plain,
          icon: a.due.difference(now).inHours < 30 ? Icons.timer_outlined : null,
        ),
        WorkState.late => Pill(a.lateAt(now)!, tone: PillTone.bad, icon: Icons.timer_outlined),
        WorkState.marked => Text('of ${a.points}', style: T.small.tint(context.hues.inkSoft)),
        WorkState.missed => const Pill('Missed', tone: PillTone.bad),
        WorkState.submitted => null,
      },
      onTap: () => context.openLink(AppLink(LinkKind.work, a.id)),
      rule: rule,
      faint: state == WorkState.missed,
    );
  }

  static String _left(DateTime due, DateTime now) => Fmt.day(due, now);
}

/// Work on the Study tab: up to three pieces to hand in, then one that is with
/// the teacher and the latest one that was given back.
class WorkSection extends StatelessWidget {
  const WorkSection({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<WorkStore>();
    final me = context.me;
    final all = store.forSection(me.section!);
    final open = store.toHandIn(me);
    final away = [
      for (final a in all)
        if (store.stateOf(a, me.id) == WorkState.submitted) a,
    ];
    final back = [
      for (final a in all.reversed)
        if (store.stateOf(a, me.id) == WorkState.marked) a,
    ];
    final list = [...open.take(3), ...away.take(1), ...back.take(1)];
    return GlideColumn(
      children: [
        SectionHead(
          'Work',
          action: 'All work',
          onAction: () => context.openLink(const AppLink(LinkKind.work)),
        ),
        if (list.isEmpty)
          Text('Nothing set yet. New work lands here.', style: T.body.tint(context.hues.inkSoft)),
        for (final (i, a) in list.indexed)
          Appear(
            key: ValueKey(a.id),
            index: i,
            child: WorkRow(a, rule: i < list.length - 1),
          ),
      ],
    );
  }
}

/// All work of the term in groups: to hand in, with the teacher, given back and
/// missed.
class WorkPage extends StatelessWidget {
  const WorkPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<WorkStore>();
    final me = context.me;
    final all = store.forSection(me.section!);
    List<Assignment> of(WorkState s) => [
      for (final a in all)
        if (store.stateOf(a, me.id) == s) a,
    ];
    final open = store.toHandIn(me), late = of(WorkState.late).length;
    Widget part(String title, List<Assignment> list) => GlideColumn(
      key: ValueKey(title),
      children: [
        SectionHead(title),
        for (final (i, a) in list.indexed)
          WorkRow(a, key: ValueKey(a.id), rule: i < list.length - 1),
      ],
    );
    return CampusPage(
      title: 'Work',
      lead: open.isEmpty
          ? 'Nothing to hand in. Go outside.'
          : '${Fmt.plural(open.length, 'piece')} to hand in. ${late == 0 ? 'The next is ${open.first.title}.' : '$late ${late == 1 ? 'is' : 'are'} late already.'}',
      children: [
        for (final (title, list) in [
          ('To hand in', open),
          ('With the teacher', of(WorkState.submitted)),
          ('Given back', of(WorkState.marked).reversed.toList()),
          ('Missed', of(WorkState.missed)),
        ])
          if (list.isNotEmpty) part(title, list),
      ],
    );
  }
}
