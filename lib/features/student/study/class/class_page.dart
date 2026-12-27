import '../../../../core/core.dart';
import '../../../shared/blackboard/board_view.dart';
import '../work/work_list.dart';
import 'branch.dart';
import 'mark_question.dart';

/// One class on one day: where, when and who, your mark once the register is
/// closed, and what else belongs to the course.
class ClassPage extends StatelessWidget {
  const ClassPage(this.id, {super.key});
  final String id;

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final me = context.me;
    final table = context.watch<TimetableStore>();
    final marks = context.watch<AttendanceStore>();
    final work = context.watch<WorkStore>();
    final kept = context.watch<BlackboardStore>().forSession(id);
    final c = table.sessionById(id);
    if (c == null) {
      return const CampusPage(
        title: 'Class',
        children: [
          EmptyState(
            title: 'This class is not in the timetable',
            line: 'It may have been moved. Look at your week.',
          ),
        ],
      );
    }
    final open = [
      for (final a in work.toHandIn(me))
        if (a.code == c.slot.code) a,
    ];
    final next = _next(table, me.section!, c, now);
    return CampusPage(
      title: c.course.name,
      lead: _lead(c, now),
      children: [
        const SizedBox(height: 4),
        _Register(c, mark: marks.markOf(me.id, c), now: now),
        MarkQuestion(c),
        const SizedBox(height: 18),
        _Teacher(c),
        if (kept != null) ...[
          const SectionHead('On the blackboard'),
          if (marks.markOf(me.id, c) == Mark.absent)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                'You were away. This is what you missed.',
                style: T.body.tint(context.hues.inkSoft),
              ),
            ),
          BoardView(kept),
        ],
        if (TimetableStore.attended.contains(c.slot.code))
          _Attendance(marks.tally(me.id, c.slot.code), context.hues.tone(c.course.tone)),
        if (open.isNotEmpty) ...[
          const SectionHead('To hand in'),
          for (final (i, a) in open.indexed)
            WorkRow(a, key: ValueKey(a.id), rule: i < open.length - 1),
        ],
        if (next.isNotEmpty) const SectionHead('Next classes'),
        for (final (i, n) in next.indexed)
          CampusRow(
            key: ValueKey(n.id),
            title: '${Fmt.day(n.start, now)}, ${Fmt.time(n.start)}',
            sub: n.cancelled ? 'Cancelled' : n.room,
            faint: n.cancelled,
            rule: i < next.length - 1,
            onTap: () => context.openLink(AppLink(LinkKind.register, n.id)),
            trailing: n.cancelled
                ? const Pill('Cancelled')
                : (n.slot.kind == SlotKind.lecture ? null : Pill(_kind(n.slot.kind))),
          ),
      ],
    );
  }

  static String _lead(ClassSession c, DateTime now) => switch (c.phase(now)) {
    SessionPhase.cancelled => 'Cancelled. The hour is yours.',
    SessionPhase.live =>
      'On now, ${Fmt.span(Duration(minutes: (c.end.difference(now).inSeconds / 60).ceil()))} left',
    SessionPhase.before when c.start.difference(now).inHours < 12 =>
      'Starts ${Fmt.until(c.start, now)}',
    SessionPhase.before => Fmt.dayTime(c.start, now),
    SessionPhase.after =>
      'Over since ${sameDay(c.end, now) ? Fmt.time(c.end) : Fmt.dayTimeIn(c.end, now)}',
  };

  static List<ClassSession> _next(
    TimetableStore table,
    String section,
    ClassSession c,
    DateTime now,
  ) {
    final from = c.start.isAfter(now) ? c.start : now;
    final out = <ClassSession>[];
    for (var d = 0; d < 15 && out.length < 3; d++) {
      for (final s in table.sectionDay(section, DateTime(from.year, from.month, from.day + d))) {
        if (s.slot.code == c.slot.code && s.start.isAfter(from) && out.length < 3) out.add(s);
      }
    }
    return out;
  }
}

String _kind(SlotKind k) => switch (k) {
  SlotKind.lecture => 'Lecture',
  SlotKind.lab => 'Lab',
  SlotKind.tutorial => 'Tutorial',
};

/// The line in the register, stamped once the teacher has closed it.
class _Register extends StatelessWidget {
  const _Register(this.c, {required this.mark, required this.now});
  final ClassSession c;
  final Mark? mark;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final stamp = c.cancelled
        ? const RubberStamp('CANCELLED', color: Hues.stampRed, size: 23)
        : switch (mark) {
            Mark.present => const RubberStamp('PRESENT', size: 23),
            Mark.late => const RubberStamp('LATE', size: 23),
            Mark.excused => const RubberStamp('EXCUSED', size: 23),
            Mark.absent => const RubberStamp('ABSENT', color: Hues.stampRed, size: 23),
            null => null,
          };
    return Stamped(
      down: stamp != null,
      says: mark,
      stamp: stamp ?? const SizedBox(),
      corner: const Offset(16, 14),
      child: Slip(
        paper: Paper.buff,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SlipHead(
              title: 'Class register',
              number: c.course.code,
              issuer: 'Section ${c.slot.section}, ${_kind(c.slot.kind).toLowerCase()}',
            ),
            const SizedBox(height: 10),
            SlipField(
              'When',
              '${Fmt.date(c.start)}, ${Fmt.timeShort(c.start)} to ${Fmt.time(c.end)}',
              strong: true,
            ),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: SlipField('Room', c.room, strong: true)),
                if (c.moved) ...[
                  const SizedBox(width: 16),
                  Expanded(child: SlipField('Moved from', c.slot.room)),
                ],
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 56,
              child: Align(
                alignment: Alignment.topLeft,
                child: Text(
                  stamp != null
                      ? (c.cancelled ? 'Not held' : 'Your mark')
                      : switch (c.phase(now)) {
                          SessionPhase.before => 'Your mark goes here after class',
                          _ => 'The register is still open. Your mark goes here.',
                        },
                  style: T.small.tint(Hues.slipInkSoft),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Teacher extends StatelessWidget {
  const _Teacher(this.c);
  final ClassSession c;

  @override
  Widget build(BuildContext context) {
    final people = context.campus.people;
    final who = people.byId(c.teacherId);
    return Row(
      children: [
        FaceAvatar.of(who, size: 52),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(who.styled, style: T.lead),
              const SizedBox(height: 2),
              Text(
                c.substituted ? 'In for ${people.byId(c.course.teacherId).styled}' : who.title,
                style: T.small.tint(context.hues.inkSoft),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        RoundButton(
          Icons.chat_bubble_rounded,
          label: 'Write to ${who.styled}',
          onTap: () => context.writeTo(who),
        ),
      ],
    );
  }
}

class _Attendance extends StatelessWidget {
  const _Attendance(this.t, this.tone);
  final Tally t;
  final Color tone;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final missed = t.held - t.present;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHead('Your attendance'),
        LeafBranch(tally: t, tone: tone),
        const SizedBox(height: 12),
        Text(
          '${t.present} on the branch, $missed\u00A0on\u00A0the\u00A0ground',
          style: T.lead.size(18),
        ),
        const SizedBox(height: 3),
        Text(switch (t) {
          Tally(mustAttend: > 0) =>
            'That is ${Fmt.percent(t.rate)}. Come to the next ${t.mustAttend} to get back to 75%.',
          Tally(canMiss: 0) =>
            'That is ${Fmt.percent(t.rate)}. Not one more can\u00A0be\u00A0missed.',
          _ => 'That is ${Fmt.percent(t.rate)}. You can still miss ${t.canMiss}.',
        }, style: T.body.tint(t.mustAttend > 0 ? h.bad : h.inkSoft)),
      ],
    );
  }
}
