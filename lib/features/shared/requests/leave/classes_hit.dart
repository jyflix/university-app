import '../../../../core/core.dart';

/// The classes that fall into a leave. Each one is taken by [cover] or is
/// cancelled. Without a [cover], all of them are.
class ClassesHit extends StatelessWidget {
  const ClassesHit(this.classes, {super.key, required this.cover, this.settled = false});
  final List<ClassSession> classes;
  final Person? cover;

  /// Whether the leave is granted. Then the list shows what was decided for each
  /// class, and before that what would happen.
  final bool settled;

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final h = context.hues;
    bool taken(ClassSession c) =>
        settled ? !c.cancelled : cover != null && context.campus.leave.free(cover!.id, c);
    final all = classes.length, n = classes.where(taken).length, one = all == 1;
    return GlideColumn(
      children: [
        Text(switch (cover) {
          final who? when n == all =>
            '${who.styled} takes ${one ? 'it, same room and time' : 'them, same rooms and times'}.',
          final who? when n > 0 =>
            '${who.styled} ${settled ? 'takes' : 'can take'} $n of $all. The ${all - n == 1 ? 'other is' : 'others are'} cancelled.',
          final who? =>
            '${who.styled} is not free then. ${one ? 'It is' : 'They are'} cancelled, and the students are told.',
          null when settled => '${one ? 'It is' : 'They are'} cancelled, and the students know.',
          null =>
            'Without a stand-in ${one ? 'it is' : 'they are'} cancelled, and the students are told.',
        }, style: T.body.tint(h.inkSoft)),
        const SizedBox(height: 6),
        for (final (i, c) in classes.indexed)
          CampusRow(
            key: ValueKey(c.id),
            pad: 11,
            rule: i < classes.length - 1,
            leading: SizedBox(
              width: MediaQuery.textScalerOf(context).scale(48),
              child: Text(
                Fmt.timeShort(c.start),
                softWrap: false,
                style: T.figure.size(19).tint(h.ink),
              ),
            ),
            title: c.course.name,
            sub: '${c.slot.section}. ${Fmt.day(c.date, now)}, ${c.room}',
            trailing: cover == null && !settled
                ? null
                : taken(c)
                ? const Pill('Covered', tone: PillTone.good, icon: Icons.check_rounded)
                : const Pill('Cancelled', tone: PillTone.warn, icon: Icons.close_rounded),
          ),
      ],
    );
  }
}
