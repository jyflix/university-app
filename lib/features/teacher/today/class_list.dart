import '../../../core/core.dart';
import '../../shared/week/day_thread.dart';
import 'class_sheet.dart';
import 'my_week.dart';

/// Today's classes along one thread, or the next day that has any.
class TeacherClasses extends StatelessWidget {
  const TeacherClasses({super.key});

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final me = context.me;
    final table = context.watch<TimetableStore>();
    context.watch<AttendanceStore>();
    var day = dateOnly(now);
    var list = table.teacherDay(me.id, day);
    for (var i = 0; i < 7 && (list.isEmpty || !list.last.end.isAfter(now)); i++) {
      day = DateTime(day.year, day.month, day.day + 1);
      list = table.teacherDay(me.id, day);
    }
    if (list.isEmpty) return const SizedBox.shrink();
    return GlideColumn(
      children: [
        SectionHead(
          sameDay(day, now) ? 'Your classes' : '${Fmt.day(day, now)}’s classes',
          action: 'Week',
          onAction: () => context.push(const TeacherWeek()),
        ),
        for (final (i, s) in list.indexed)
          Appear(
            key: ValueKey(s.id),
            index: i,
            child: _ClassRow(s, now, last: i == list.length - 1),
          ),
      ],
    );
  }
}

class _ClassRow extends StatelessWidget {
  const _ClassRow(this.s, this.now, {required this.last});
  final ClassSession s;
  final DateTime now;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final phase = s.phase(now);
    final live = phase == SessionPhase.live;
    final over = phase == SessionPhase.after || s.cancelled;
    final away = s.teacherId != context.me.id;
    final inFor = away || s.course.teacherId == s.teacherId
        ? ''
        : ', in for ${context.campus.people.byId(s.course.teacherId).styled}';
    final register = s.start.isAfter(now) || s.cancelled || away
        ? null
        : context.campus.attendance.registerFor(s);
    return Press(
      onTap: () => showClassSheet(context, s.id),
      give: .985,
      hint: 'Register, room and cancelling',
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: 50,
              child: Padding(
                padding: const EdgeInsets.only(top: 14),
                child: Text(
                  Fmt.timeShort(s.start),
                  style: T.figureSmall.size(17).tint(over ? h.inkFaint : h.ink),
                ),
              ),
            ),
            DayThread(s, now, last: last),
            const SizedBox(width: 10),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${s.slot.section}, ${s.course.name}',
                            style: T.lead
                                .tint(over ? h.inkSoft : h.ink)
                                .copyWith(
                                  decoration: s.cancelled ? TextDecoration.lineThrough : null,
                                ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            away
                                ? '${context.campus.people.byId(s.teacherId).styled} takes it'
                                : live
                                ? '${s.room}$inFor. ${Fmt.minutesTo(s.end, now)} min left'
                                : '${s.room}${s.moved ? ', not ${s.slot.room}' : ''}$inFor',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: T.small.tint(h.inkSoft),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    if (s.cancelled)
                      const Pill('Cancelled')
                    else if (register != null && register.submitted)
                      Pill(
                        '${register.count(Mark.present) + register.count(Mark.late)} came',
                        tone: PillTone.good,
                        icon: Icons.check_rounded,
                      )
                    else if (register != null)
                      Pill(
                        live ? 'Now' : 'Register open',
                        tone: live ? PillTone.bloom : PillTone.warn,
                      )
                    else if (s.moved)
                      const Pill('Moved', tone: PillTone.warn)
                    else
                      Icon(Icons.more_horiz_rounded, color: h.inkFaint),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
