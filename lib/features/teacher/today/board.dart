import '../../../core/core.dart';
import '../hall/chalk.dart';
import '../hall/hall_palette.dart';
import 'lesson.dart';

/// What is written on the green board: a line about the class, the state of
/// things in large letters, and the detail.
class LessonBoard extends StatelessWidget {
  const LessonBoard(this.lesson, {super.key, this.above, this.wide = false, this.tight = false});
  final Lesson lesson;

  /// Replaces the first line.
  final String? above;

  /// For a page whose top bar already says which class it is.
  final bool wide;

  /// Only the state of things, in one line.
  final bool tight;

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final s = lesson.session;
    final look = HallPalette.of(context);
    final name = s == null ? '' : '${s.course.name}, ${s.slot.section}';
    final (first, line, below) = switch (lesson.stage) {
      LessonStage.taking => (name, 'Who is here?', null),
      LessonStage.taken => (
        name,
        '${lesson.came} of ${lesson.total} came',
        s!.end.isAfter(now)
            ? '${s.room}, until ${Fmt.time(s.end)}'
            : 'Closed ${Fmt.dayTimeIn(lesson.register!.submittedAt!, now)}',
      ),
      LessonStage.gathering => (
        name,
        '${s!.slot.section} is coming in',
        '${s.room}, starts in ${_minutes(Fmt.minutesTo(s.start, now))}',
      ),
      LessonStage.quiet when s == null => (null, 'No classes ahead', 'Nothing for a whole week'),
      LessonStage.quiet when s!.cancelled => (
        name,
        'Cancelled',
        '${Fmt.day(s.start, now)}, ${Fmt.time(s.start)}',
      ),
      LessonStage.quiet when wide => (Fmt.dayTime(s!.start, now), name, s.room),
      LessonStage.quiet when !sameDay(s!.start, now) => (
        null,
        (context.campus.timetable.teacherDay(context.me.id, now).isEmpty
            ? 'No classes today'
            : 'No more classes'),
        '${s.slot.section} ${Fmt.dayTimeIn(s.start, now)}, ${s.room}',
      ),
      LessonStage.quiet => (
        null,
        'Free until ${Fmt.timeShort(s!.start)}',
        'Then ${s.slot.section} in ${s.room}',
      ),
    };
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.15,
      child: ChalkBoard(
        id: (s?.id, lesson.stage),
        board: look.board,
        lines: tight ? 1 : 3,
        child: Semantics(
          header: true,
          child: tight
              ? (below == null
                    ? _Tally(lesson)
                    : ChalkText(line, size: 25, weight: 700, shrink: true))
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ChalkText(
                      first ?? above ?? 'Next class',
                      size: 16.5,
                      color: HallPalette.chalk.withValues(alpha: .9),
                      shrink: true,
                    ),
                    const SizedBox(height: 2),
                    ChalkText(line, size: 33, weight: 700, width: 104, shrink: true),
                    const SizedBox(height: 4),
                    if (below != null) ChalkText(below, size: 17, shrink: true) else _Tally(lesson),
                  ],
                ),
        ),
      ),
    );
  }

  static String _minutes(int n) => n <= 1 ? 'a moment' : Fmt.span(Duration(minutes: n));
}

/// Counts up as people are marked.
class _Tally extends StatelessWidget {
  const _Tally(this.lesson);
  final Lesson lesson;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: Alignment.centerLeft,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        RollingNumber(
          lesson.came,
          style: T.figure.size(26).tint(HallPalette.yellowChalk),
          duration: const Duration(milliseconds: 260),
        ),
        const SizedBox(width: 6),
        Padding(
          padding: const EdgeInsets.only(bottom: 1),
          child: ChalkText('of ${lesson.total}', size: 17),
        ),
        if (lesson.marked > lesson.came) ...[
          const SizedBox(width: 12),
          Padding(
            padding: const EdgeInsets.only(bottom: 1),
            child: ChalkText(
              '${lesson.marked - lesson.came} away',
              size: 17,
              color: const Color(0xFFFFC4CF),
            ),
          ),
        ],
      ],
    ),
  );
}
