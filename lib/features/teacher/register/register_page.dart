import 'dart:math' as math;

import '../../../core/core.dart';
import '../hall/hall.dart';
import '../hall/hall_palette.dart';
import '../today/board.dart';
import '../today/class_sheet.dart';
import '../today/lesson.dart';
import 'register_button.dart';
import 'register_hands.dart';
import 'register_list.dart';

/// The register of one class. The hall fills the screen, with names on the
/// benches; the list shows the same register for slow and exact work.
class RegisterPage extends StatefulWidget {
  const RegisterPage(this.sessionId, {super.key, this.asList = false});
  final String sessionId;
  final bool asList;

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  bool? _list;
  bool _swept = false;

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    context.watch<AttendanceStore>();
    final s = context.watch<TimetableStore>().sessionById(widget.sessionId)!;
    final lesson = Lesson.of(context.campus, s, now);
    // A screen reader gets the list first.
    final list = _list ?? (widget.asList || MediaQuery.accessibleNavigationOf(context));
    final flip = RoundButton(
      list ? Icons.event_seat_rounded : Icons.format_list_bulleted_rounded,
      label: list ? 'Show the hall' : 'Show as a list',
      onTap: () => setState(() => _list = !list),
      fill: list ? null : HallPalette.chalk.withValues(alpha: .16),
      ink: list ? null : HallPalette.chalk,
    );
    final foot = _Foot(lesson, asList: list);
    return PageSwap(
      child: list
          ? CampusPage(
              key: const ValueKey('list'),
              title: '${s.slot.section}, ${Fmt.dayIn(s.start, now)}',
              lead: '${s.course.name} at ${Fmt.time(s.start)}, ${s.room.replaceAll(' ', '\u00A0')}',
              actions: [flip],
              footer: foot,
              children: [RegisterList(lesson)],
            )
          : Scaffold(
              key: const ValueKey('hall'),
              backgroundColor: context.hues.ground,
              body: Column(
                children: [
                  Expanded(child: _hall(context, lesson, now, flip)),
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      Gap.page,
                      12,
                      Gap.page,
                      math.max(14, MediaQuery.paddingOf(context).bottom),
                    ),
                    child: foot,
                  ),
                ],
              ),
            ),
    );
  }

  Widget _hall(BuildContext context, Lesson lesson, DateTime now, Widget flip) {
    final hands = RegisterHands(lesson.session!, lesson.people);
    final taking = lesson.stage == LessonStage.taking;
    final width = MediaQuery.sizeOf(context).width;
    final top = MediaQuery.paddingOf(context).top;
    final rows = math.max(4, (lesson.total / (width / 54)).ceil());
    return LayoutBuilder(
      builder: (context, box) {
        // On a small screen the board gives its room to the names.
        final tight = !Hall.fitsNames(context, box.maxHeight, rows);
        return Stack(
          children: [
            Positioned.fill(
              child: Hall(
                people: lesson.people,
                seat: (i) => lesson.seat(i, now),
                boardBottom: Hall.boardBottomFor(context, lines: tight ? 0 : 99),
                hour: context.campus.clock.hour,
                rows: rows,
                named: true,
                anyWay: true,
                low: lesson.stage == LessonStage.quiet,
                open: taking,
                hint: taking && lesson.untouched && !_swept,
                label:
                    'The hall. ${lesson.marked} of ${lesson.total} marked. The list view has every name.',
                tag: lesson.register == null ? null : (i) => hands.tag(context, i),
                onSweep: taking
                    ? (i) {
                        if (!_swept) setState(() => _swept = true);
                        hands.sweep(context, i);
                      }
                    : null,
                onTap: taking
                    ? (i) => hands.tap(context, i)
                    : (lesson.stage == LessonStage.taken ? (i) => hands.hold(context, i) : null),
                onHold: lesson.register == null ? null : (i) => hands.hold(context, i),
              ),
            ),
            Positioned(
              left: tight ? 72 : Gap.page,
              top: tight ? top + 14 : top + 66,
              width: width * Hall.boardWide - (tight ? 72 : Gap.page) - 10,
              child: IgnorePointer(child: LessonBoard(lesson, wide: true, tight: tight)),
            ),
            Positioned(
              left: 14,
              right: 14,
              top: top + 8,
              child: Row(
                children: [
                  RoundButton(
                    Icons.arrow_back_rounded,
                    label: 'Back',
                    onTap: () => Navigator.maybePop(context),
                    fill: HallPalette.chalk.withValues(alpha: .16),
                    ink: HallPalette.chalk,
                  ),
                  const Spacer(),
                  flip,
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

/// What can be done with the register now.
class _Foot extends StatelessWidget {
  const _Foot(this.lesson, {required this.asList});
  final Lesson lesson;
  final bool asList;

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final s = lesson.session!;
    final soft = T.small.size(14).tint(context.hues.inkSoft);
    final missed = lesson.register?.marks[Cast.student] == Mark.absent;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: switch (lesson.stage) {
        LessonStage.taking || LessonStage.taken => [
          for (final (of, who) in context.campus.attendance.questioned(s.teacherId))
            if (of.id == s.id)
              CampusRow(
                leading: FaceAvatar.of(context.campus.people.byId(who), size: 44),
                title:
                    'Was ${context.campus.people.byId(who).first} ${lesson.register!.marks[who] == Mark.late ? 'on time' : 'there'}?',
                sub: '“${lesson.register!.queries[who]!.why}”',
                trailing: Icon(Icons.chevron_right_rounded, color: context.hues.inkFaint),
                onTap: () => showMark(context, s, context.campus.people.byId(who)),
                rule: false,
                pad: 4,
              ),
          Resize(
            child: lesson.stage == LessonStage.taking
                ? Text(registerLine(lesson, asList: asList), style: soft)
                : missed
                ? Handoff(
                    to: Role.guardian,
                    doing: 'to see the note',
                    link: AppLink(LinkKind.register, s.id),
                  )
                : const SizedBox(width: double.infinity),
          ),
          const SizedBox(height: 10),
          RegisterButton(lesson, onDone: () => Navigator.maybePop(context)),
        ],
        _ when s.cancelled => [
          Text('Nobody comes to a cancelled class.', style: soft),
          if (context.campus.timetable.canRestore(s)) ...[
            const SizedBox(height: 10),
            CampusButton(
              'Put it back',
              icon: Icons.undo_rounded,
              tone: Tone.quiet,
              onTap: () => putBack(context, s),
            ),
          ],
        ],
        _ => [
          Text(
            '${standsIn(context, s, after: ' ')}The register opens with the class, ${Fmt.dayTimeIn(s.start, now)}.',
            style: soft,
          ),
          const SizedBox(height: 10),
          CampusButton(
            'Change this class',
            tone: Tone.quiet,
            onTap: () => showClassSheet(context, s.id),
          ),
        ],
      },
    );
  }
}
