import '../../../core/core.dart';
import 'rooms.dart';

/// Opens a sheet with everything the registrar can do to one class on one day,
/// and who is told about it.
Future<void> showClass(BuildContext context, ClassSession s) {
  // The row that was tapped may be gone by the time something is chosen.
  final page = Navigator.of(context).context;
  return showCampusSheet<void>(
    context,
    title: '${s.course.name}, ${s.slot.section}',
    lead: '${Fmt.dayTime(s.start, context.campus.clock.now)} to ${Fmt.time(s.end)}',
    builder: (_) => _ClassSheet(s.id, page: page),
  );
}

/// Moves a class and says who was told.
void moveClass(BuildContext context, ClassSession s, String room) {
  context.campus.timetable.moveRoom(s, room, by: context.me.id);
  say(
    context,
    '${s.slot.section} goes to $room',
    icon: Icons.meeting_room_rounded,
    paper: Paper.buff,
  );
}

enum _Change { room, teacher }

class _ClassSheet extends StatefulWidget {
  const _ClassSheet(this.id, {required this.page});
  final String id;
  final BuildContext page;

  @override
  State<_ClassSheet> createState() => _ClassSheetState();
}

class _ClassSheetState extends State<_ClassSheet> {
  _Change? _open;
  String? _pick;

  void _toggle(_Change c) => setState(() {
    _open = _open == c ? null : c;
    _pick = null;
  });

  void _then(VoidCallback act) {
    Navigator.pop(context);
    act();
  }

  @override
  Widget build(BuildContext context) {
    final h = context.hues, c = context.campus, page = widget.page;
    final table = context.watch<TimetableStore>();
    final now = context.watchNow();
    final s = table.sessionById(widget.id)!;
    final begun = !s.start.isAfter(now);
    final count = c.people.section(s.slot.section).length;
    final teacher = c.people.byId(s.teacherId), away = c.leave.away(s.course.teacherId, s.date);
    final told = '$count people are told.';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CampusRow(
          leading: FaceAvatar.of(teacher),
          title: teacher.styled,
          sub: s.cancelled
              ? 'Cancelled. ${s.room} is free.'
              : '${s.room}${s.substituted ? ', stands in for ${c.people.byId(s.course.teacherId).first}' : ''}',
          onTap: () => _then(() => page.showPerson(teacher)),
          rule: !begun,
        ),
        if (begun)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              s.cancelled
                  ? 'It did not take place.'
                  : (s.end.isAfter(now)
                        ? 'It is on right now, so it stays where it is.'
                        : 'It is over.'),
              style: T.body.tint(h.inkSoft),
            ),
          )
        else ...[
          if (!s.cancelled) ...[
            _choice(
              context,
              _Change.room,
              Icons.meeting_room_rounded,
              'Move it to another room',
              'Same time. $told',
            ),
            Fold(open: _open == _Change.room, child: _rooms(context, table, s)),
          ],
          // A class that is off because its teacher is on leave can still go to
          // somebody else.
          if (!s.cancelled || away) ...[
            _choice(
              context,
              _Change.teacher,
              Icons.swap_horiz_rounded,
              'Let someone else take it',
              '${s.cancelled ? '${c.people.byId(s.course.teacherId).first} is on leave. ' : ''}Same room, same time. $told',
            ),
            Fold(open: _open == _Change.teacher, child: _teachers(context, s)),
          ],
          if (!s.cancelled)
            CampusRow(
              leading: const GlyphDisc(Icons.event_busy_rounded),
              title: 'Cancel this class',
              sub: '${s.room} becomes free. $told',
              onTap: () => _cancel(s, count),
              rule: table.canRestore(s),
            ),
          if (table.canRestore(s))
            CampusRow(
              leading: const GlyphDisc(Icons.undo_rounded),
              title: 'Put it back',
              sub:
                  'As the timetable had it: ${s.slot.room} with ${c.people.byId(away ? s.teacherId : s.course.teacherId).styled}',
              rule: false,
              onTap: () => _then(() {
                table.restore(s, by: page.me.id);
                say(
                  page,
                  'Back as it was, in ${s.slot.room}',
                  icon: Icons.undo_rounded,
                  paper: Paper.buff,
                );
              }),
            ),
        ],
      ],
    );
  }

  Widget _choice(BuildContext context, _Change what, IconData icon, String title, String sub) =>
      CampusRow(
        leading: GlyphDisc(icon),
        title: title,
        sub: sub,
        onTap: () => _toggle(what),
        trailing: AnimatedRotation(
          turns: _open == what ? .5 : 0,
          duration: context.motion(Moves.brisk),
          child: Icon(Icons.expand_more_rounded, color: context.hues.inkSoft),
        ),
      );

  Widget _rooms(BuildContext context, TimetableStore table, ClassSession s) {
    final free = [
      for (final r in rooms)
        if (r != s.room && takenBy(table, r, s) == null) r,
    ];
    return _Options(
      line: 'Free at ${Fmt.timeShort(s.start)}',
      options: {for (final r in free) r: r},
      pick: _pick,
      onPick: (r) => setState(() => _pick = r),
      button: _pick == null ? 'Pick a room' : 'Move to $_pick',
      onDone: () => _then(() => moveClass(widget.page, s, _pick!)),
    );
  }

  Widget _teachers(BuildContext context, ClassSession s) {
    final c = context.campus, page = widget.page;
    final free = freeFor(c, s);
    final who = c.people.find(_pick);
    return _Options(
      line: free.isEmpty
          ? 'Everyone teaches at ${Fmt.timeShort(s.start)}.'
          : 'Free at ${Fmt.timeShort(s.start)}',
      options: {for (final p in free) p.id: p.styled},
      pick: _pick,
      onPick: (id) => setState(() => _pick = id),
      button: who == null ? 'Pick someone' : 'Give it to ${who.first}',
      onDone: () => _then(() {
        c.timetable.substitute(s, who!.id, by: page.me.id);
        say(
          page,
          '${who.styled} takes ${s.slot.section}',
          icon: Icons.swap_horiz_rounded,
          paper: Paper.buff,
        );
      }),
    );
  }

  void _cancel(ClassSession s, int count) => _then(() async {
    final page = widget.page;
    final yes = await confirm(
      page,
      title: 'Cancel ${s.course.name}?',
      line: '$count people lose this class. You can put it back until it would have started.',
      yes: 'Cancel the class',
    );
    if (!yes || !page.mounted) return;
    page.campus.timetable.cancel(s, by: page.me.id);
    say(
      page,
      '${s.slot.section} knows it is cancelled',
      icon: Icons.event_busy_rounded,
      paper: Paper.buff,
    );
  });
}

class _Options extends StatelessWidget {
  const _Options({
    required this.line,
    required this.options,
    required this.pick,
    required this.onPick,
    required this.button,
    required this.onDone,
  });
  final String line;
  final Map<String, String> options;
  final String? pick;
  final ValueChanged<String> onPick;
  final String button;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(line, style: T.label.tint(context.hues.inkSoft)),
        if (options.isNotEmpty) ...[
          const SizedBox(height: 9),
          ChoiceWrap(options: options, isOn: (o) => o == pick, onTap: onPick),
          const SizedBox(height: 14),
          CampusButton(button, onTap: pick == null ? null : onDone),
        ],
      ],
    ),
  );
}
