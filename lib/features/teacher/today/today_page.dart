import 'dart:async';

import '../../../core/core.dart';
import '../hall/hall.dart';
import '../hall/hall_palette.dart';
import '../people/tool_tiles.dart';
import '../register/register_button.dart';
import '../register/register_hands.dart';
import '../register/register_page.dart';
import 'board.dart';
import 'class_list.dart';
import 'desk.dart';
import 'lesson.dart';

/// The teacher's day. The hall on top is the class that is on now, and the
/// register is taken right there with one finger.
class TeacherToday extends StatefulWidget {
  const TeacherToday({super.key});

  @override
  State<TeacherToday> createState() => _TeacherTodayState();
}

class _TeacherTodayState extends State<TeacherToday> {
  bool _swept = false;

  /// Runs while a closed register folds away and the slips below come up under
  /// the finger. A second tap that quick was not meant for them.
  Timer? _folding;

  @override
  void dispose() {
    _folding?.cancel();
    super.dispose();
  }

  void _closed() => setState(
    () =>
        _folding = Timer(const Duration(milliseconds: 700), () => setState(() => _folding = null)),
  );

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    context.watch<TimetableStore>();
    context.watch<AttendanceStore>();
    final me = context.me;
    _openRegisters(context, now);
    final lesson = Lesson.at(context.campus, me.id, now);
    final s = lesson.session;
    final taking = lesson.stage == LessonStage.taking;
    final on = taking || lesson.stage == LessonStage.taken;
    final hands = s == null ? null : RegisterHands(s, lesson.people);
    final Size(:width, :height) = MediaQuery.sizeOf(context);
    return SceneHome(
      title: 'Today',
      height: 480,
      // A small phone needs its benches as wide as a finger too.
      share: height < 720 ? .6 : .54,
      ink: HallPalette.chalk,
      edge: SceneEdge.flat,
      scene: Hall(
        people: lesson.people,
        seat: (i) => lesson.seat(i, now),
        boardBottom: Hall.boardBottomFor(context),
        hour: context.campus.clock.hour,
        low: lesson.stage == LessonStage.quiet,
        open: taking,
        hint: taking && lesson.untouched && !_swept,
        label: _spoken(lesson),
        tag: lesson.stage == LessonStage.quiet || hands == null
            ? null
            : (i) => on ? hands.tag(context, i) : lesson.people[i].first,
        onSweep: taking
            ? (i) {
                if (!_swept) setState(() => _swept = true);
                hands!.sweep(context, i);
              }
            : null,
        onTap: taking
            ? (i) => hands!.tap(context, i)
            : (lesson.stage == LessonStage.quiet ? null : (_) {}),
        onHold: on ? (i) => hands!.hold(context, i) : null,
      ),
      headline: SceneHeadline(
        like: const SceneTitle(
          'Who is here?',
          above: 'The class',
          below: 'So many',
          ink: HallPalette.chalk,
          size: 33,
        ),
        child: Padding(
          padding: EdgeInsets.only(
            right: (width * (1 - Hall.boardWide) - 8).clamp(0, double.infinity),
          ),
          child: LessonBoard(
            lesson,
            above: '${Fmt.greeting(now.hour + now.minute / 60)}, ${me.first}',
          ),
        ),
      ),
      children: [
        Fold(
          open: taking,
          child: on
              ? _TakeRegister(lesson, onClosed: _closed)
              : const SizedBox(width: double.infinity),
        ),
        Fold(
          open: lesson.stage == LessonStage.taken,
          child: on ? _After(lesson) : const SizedBox(width: double.infinity),
        ),
        const OutageLine('banyan'),
        for (final part in [
          const TeacherDesk(),
          const RunningPolls(),
          if (on) ...[const SectionHead('In this class'), ToolTiles(section: s!.slot.section)],
          const TeacherClasses(),
          const LeaveRow(),
        ])
          AbsorbPointer(absorbing: _folding != null, child: part),
      ],
    );
  }

  /// Opens the register of every class that has begun today, also of one that
  /// began while this page was on the screen.
  void _openRegisters(BuildContext context, DateTime now) {
    final c = context.campus;
    for (final s in c.timetable.teacherDay(context.me.id, now)) {
      if (!s.cancelled && s.teacherId == context.me.id && !s.start.isAfter(now)) {
        c.attendance.registerFor(s);
      }
    }
  }

  static String _spoken(Lesson l) => switch (l.stage) {
    LessonStage.taking =>
      'The hall. ${l.marked} of ${l.total} marked. To mark people one by one, open the register as a list.',
    LessonStage.taken => 'The hall. ${l.came} of ${l.total} came.',
    LessonStage.gathering => 'The hall. People are coming in.',
    LessonStage.quiet => 'The hall is empty.',
  };
}

/// Closes the register from the home page.
class _TakeRegister extends StatelessWidget {
  const _TakeRegister(this.lesson, {required this.onClosed});
  final Lesson lesson;
  final VoidCallback onClosed;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Resize(
          alignment: Alignment.topLeft,
          child: Text(registerLine(lesson), style: T.body.tint(context.hues.inkSoft)),
        ),
        const SizedBox(height: 12),
        RegisterButton(lesson, onClosed: onClosed),
        const SizedBox(height: 4),
        Row(
          children: [
            Expanded(
              child: CampusButton(
                'Larger hall',
                small: true,
                tone: Tone.ghost,
                onTap: () => context.openLink(AppLink(LinkKind.register, lesson.session!.id)),
              ),
            ),
            Expanded(
              child: CampusButton(
                'As a list',
                small: true,
                tone: Tone.ghost,
                onTap: () => context.push(RegisterPage(lesson.session!.id, asList: true)),
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

/// Who was away, right after closing.
class _After extends StatelessWidget {
  const _After(this.lesson);
  final Lesson lesson;

  @override
  Widget build(BuildContext context) {
    final away = [
      for (final p in lesson.people)
        if (lesson.register!.marks[p.id] == Mark.absent) p,
    ];
    if (away.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: CampusRow(
        leading: FaceStack(away, size: 34, max: 3, edge: context.hues.ground),
        title: '${Fmt.plural(away.length, 'person', 'people')} absent',
        sub: away.length > 3
            ? '${away.take(3).map((p) => p.first).join(', ')} and ${away.length - 3} more'
            : away.map((p) => p.first).join(', '),
        trailing: Icon(Icons.chevron_right_rounded, color: context.hues.inkFaint),
        onTap: () => context.openLink(AppLink(LinkKind.register, lesson.session!.id)),
        rule: false,
      ),
    );
  }
}
