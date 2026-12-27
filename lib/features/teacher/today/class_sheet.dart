import '../../../core/core.dart';
import '../blackboard/blackboard_page.dart';
import '../register/register_page.dart';

/// Everything that can be done to one class on one day. Each action says who
/// hears about it.
Future<void> showClassSheet(BuildContext context, String sessionId) {
  final s = context.campus.timetable.sessionById(sessionId)!;
  final now = context.campus.clock.now;
  // The row that was tapped may be gone by the time something is chosen.
  final page = Navigator.of(context).context;
  return showCampusSheet<void>(
    context,
    title: '${s.course.name}, ${s.slot.section}',
    lead:
        '${Fmt.dayTime(s.start, now)} to ${Fmt.time(s.end)}, ${s.room}${standsIn(context, s, before: '. ')}',
    builder: (_) => _ClassActions(sessionId, page: page),
  );
}

/// A sentence that says whose class it really is, when the teacher stands in for
/// somebody. Empty otherwise, without [before] and [after].
String standsIn(BuildContext context, ClassSession s, {String before = '', String after = ''}) =>
    s.teacherId != context.me.id || s.course.teacherId == s.teacherId
    ? ''
    : '${before}You stand in for ${context.campus.people.byId(s.course.teacherId).styled}.$after';

/// Undoes a cancelled or moved class.
void putBack(BuildContext context, ClassSession s) {
  context.campus.timetable.restore(s, by: context.me.id);
  say(
    context,
    'Back as it was. ${s.course.name}, ${s.slot.room}',
    icon: Icons.undo_rounded,
    paper: Paper.buff,
  );
}

/// Every room on the timetable, and whether it is taken during [s].
List<(String, ClassSession?)> roomsFor(TimetableStore table, ClassSession s) {
  final taken = <String, ClassSession>{};
  final rooms = <String>{};
  for (final slot in TimetableStore.slots) {
    rooms.add(slot.room);
    if (slot.weekday != s.date.weekday || slot.id == s.slot.id) continue;
    final other = table.session(slot, s.date);
    if (!other.cancelled && other.start.isBefore(s.end) && other.end.isAfter(s.start)) {
      taken[other.room] = other;
    }
  }
  rooms.remove(s.room);
  return [for (final r in rooms.toList()..sort()) (r, taken[r])]
    ..sort((a, b) => (a.$2 == null ? 0 : 1) - (b.$2 == null ? 0 : 1));
}

class _ClassActions extends StatefulWidget {
  const _ClassActions(this.sessionId, {required this.page});
  final String sessionId;

  /// The page under the sheet, for what happens after it closes.
  final BuildContext page;

  @override
  State<_ClassActions> createState() => _ClassActionsState();
}

class _ClassActionsState extends State<_ClassActions> {
  bool _moving = false;
  String? _room;

  void _then(VoidCallback act) {
    Navigator.pop(context);
    act();
  }

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final page = widget.page;
    final table = context.watch<TimetableStore>();
    final s = table.sessionById(widget.sessionId)!;
    final now = context.watchNow();
    final begun = !s.start.isAfter(now);
    final people = context.campus.people.section(s.slot.section).length;
    final told = 'All $people people in ${s.slot.section} are told.';
    final kept = context.watch<BlackboardStore>().forSession(s.id);
    Widget row(
      IconData icon,
      String title,
      String sub,
      VoidCallback onTap, {
      bool rule = true,
      Widget? trailing,
    }) => CampusRow(
      leading: GlyphDisc(icon),
      title: title,
      sub: sub,
      onTap: onTap,
      rule: rule,
      trailing: trailing,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!s.cancelled)
          row(
            Icons.fact_check_rounded,
            begun ? 'Open the register' : 'Look into the hall',
            begun ? '$people names' : 'The register opens at ${Fmt.time(s.start)}',
            () => _then(() => page.push(RegisterPage(s.id))),
          ),
        if (begun && !s.cancelled)
          row(
            Icons.gesture_rounded,
            'The blackboard',
            kept == null ? 'Draw what was on it, for the whole class' : 'Kept: ${kept.title}',
            () => _then(() => page.push(BlackboardPage(s.id))),
            rule: false,
          ),
        if (!begun && !s.cancelled) ...[
          row(
            Icons.meeting_room_rounded,
            'Move it to another room',
            'Same time. $told',
            () => setState(() => _moving = !_moving),
            trailing: AnimatedRotation(
              turns: _moving ? .5 : 0,
              duration: context.motion(Moves.brisk),
              child: Icon(Icons.expand_more_rounded, color: h.inkSoft),
            ),
          ),
          Fold(open: _moving, child: _rooms(context, table, s)),
          row(
            Icons.event_busy_rounded,
            'Cancel this class',
            '${s.room} becomes free. $told',
            () => _cancel(s, people),
            rule: table.canRestore(s),
          ),
        ],
        if (table.canRestore(s) && !begun)
          row(
            Icons.undo_rounded,
            'Put it back',
            'As the timetable had it: ${s.slot.room}, ${Fmt.time(s.start)}',
            () => _then(() => putBack(page, s)),
            rule: false,
          )
        else if (s.cancelled)
          Text(
            begun
                ? 'It did not take place.'
                : '${context.campus.people.byId(s.course.teacherId).styled} is on leave that day, and nobody stands in.',
            style: T.body.tint(h.inkSoft),
          ),
      ],
    );
  }

  Widget _rooms(BuildContext context, TimetableStore table, ClassSession s) {
    final h = context.hues;
    final rooms = roomsFor(table, s);
    final free = [
      for (final (r, by) in rooms)
        if (by == null) r,
    ];
    final busy = [
      for (final (r, by) in rooms)
        if (by != null) '$r has ${by.slot.section}',
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Free at ${Fmt.timeShort(s.start)}', style: T.label.tint(h.inkSoft)),
          const SizedBox(height: 9),
          ChoiceWrap(
            options: {for (final r in free) r: r},
            isOn: (r) => r == _room,
            onTap: (r) => setState(() => _room = r),
          ),
          if (busy.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text('${busy.join(', ')}.', style: T.small.tint(h.inkSoft)),
          ],
          const SizedBox(height: 14),
          CampusButton(
            _room == null ? 'Pick a room' : 'Move to $_room',
            onTap: _room == null
                ? null
                : () => _then(() {
                    table.moveRoom(s, _room!, by: widget.page.me.id);
                    say(
                      widget.page,
                      '${s.slot.section} goes to $_room',
                      icon: Icons.meeting_room_rounded,
                      paper: Paper.buff,
                    );
                  }),
          ),
        ],
      ),
    );
  }

  void _cancel(ClassSession s, int people) => _then(() async {
    final page = widget.page;
    final yes = await confirm(
      page,
      title: 'Cancel ${s.course.name}?',
      line: '$people people get a message now. You can put it back until it would have started.',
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
