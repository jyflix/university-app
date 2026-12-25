import '../../../../core/core.dart';
import 'range_calendar.dart';

/// My classes on the days I am away, those that would still take place.
List<ClassSession> classesDuring(TimetableStore table, String teacherId, DayRange range) => [
      for (var i = 0; i < range.days; i++)
        for (final c in table.teacherDay(teacherId, DateTime(range.from.year, range.from.month, range.from.day + i)))
          if (c.course.teacherId == teacherId) c,
    ];

/// Whether [other] teaches at the same time as one of [classes].
bool clashes(TimetableStore table, String other, List<ClassSession> classes) =>
    classes.any((c) => table.teacherDay(other, c.date).any((o) => !o.cancelled && o.teacherId == other && o.start.isBefore(c.end) && c.start.isBefore(o.end)));

/// The classes that somebody has to take, or that will not happen.
class ClassesHit extends StatelessWidget {
  const ClassesHit(this.classes, {super.key, required this.cover, this.settled = false});
  final List<ClassSession> classes;
  final Person? cover;

  /// The leave was granted, so what happens to each class is decided.
  final bool settled;

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final h = context.hues;
    if (classes.isEmpty) return Text('No classes on those days.', style: T.body.tint(h.inkSoft));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(
        cover == null ? 'Without a stand-in they are cancelled, and the students are told.' : '${cover!.styled} takes them, same rooms and times.',
        style: T.body.tint(h.inkSoft),
      ),
      const SizedBox(height: 6),
      for (final (i, c) in classes.indexed)
        CampusRow(
          pad: 11,
          rule: i < classes.length - 1,
          leading: SizedBox(width: MediaQuery.textScalerOf(context).scale(48), child: Text(Fmt.timeShort(c.start), softWrap: false, style: T.figure.size(19).tint(h.ink))),
          title: '${c.course.name}, ${c.slot.section}',
          sub: '${Fmt.day(c.date, now)}, ${c.room}',
          trailing: !settled
              ? null
              : c.cancelled
                  ? const Pill('Cancelled', tone: PillTone.warn)
                  : c.substituted
                      ? const Pill('Covered', tone: PillTone.good, icon: Icons.check_rounded)
                      : null,
        ),
    ]);
  }
}
