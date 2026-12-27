import '../../../core/core.dart';
import '../pulse/parts.dart';
import 'class_sheet.dart';
import 'room_chart.dart';
import 'rooms.dart';

/// Every class of a day on one plan of rooms and hours. Look for a room, a
/// section or a person; pull a class to another room, or open it to cancel.
class ClassesPage extends StatefulWidget {
  const ClassesPage({super.key, this.section});

  /// Shows only this section at first.
  final String? section;

  @override
  State<ClassesPage> createState() => _ClassesPageState();
}

class _ClassesPageState extends State<ClassesPage> {
  late DateTime _day = context.campus.clock.today;
  late String? _section = widget.section;
  String _query = '';
  bool _pulled = false;

  bool _isOn(ClassSession s) {
    if (_section != null && s.slot.section != _section) return false;
    final teacher = context.campus.people.byId(s.teacherId).styled;
    return finds(_query, '${s.room} ${s.slot.section} ${s.course.name} ${s.course.code} $teacher');
  }

  @override
  Widget build(BuildContext context) {
    final h = context.hues, now = context.watchNow(), today = dateOnly(now);
    context.watch<TimetableStore>();
    final classes = classesOn(context.campus, _day);
    final found = [
      for (final s in classes)
        if (_isOn(s)) s,
    ];
    final looking = _query.isNotEmpty || _section != null;
    return CampusPage(
      title: 'Classes',
      lead: _line(classes, now),
      children: [
        const SizedBox(height: 6),
        SearchField(
          hint: 'Room, section, course or teacher',
          onChanged: (q) => setState(() => _query = q),
        ),
        const SizedBox(height: 12),
        ChoiceWrap<String?>(
          options: {null: 'All sections', for (final s in sections) s: s},
          isOn: (s) => s == _section,
          onTap: (s) => setState(() => _section = s),
          scroll: true,
        ),
        const SizedBox(height: 12),
        DayStrip(
          first: today,
          value: _day,
          count: 14,
          onChanged: (d) => setState(() => _day = d),
          enabled: (d) => classesOn(context.campus, d).isNotEmpty,
        ),
        const SizedBox(height: 18),
        if (classes.isEmpty)
          const EmptyState(
            title: 'No classes on this day',
            line: 'Pick another day above.',
            compact: true,
          )
        else ...[
          RoomChart(
            classes: classes,
            isOn: _isOn,
            onTap: (s) => showClass(context, s),
            onMove: (s, room) {
              setState(() => _pulled = true);
              moveClass(context, s, room);
            },
          ),
          Fold(
            open: !_pulled && found.any((s) => !s.cancelled && s.start.isAfter(now)),
            child: Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Row(
                children: [
                  Icon(Icons.swap_vert_rounded, size: 20, color: h.inkSoft),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Pull a class up or down to move it to another room.',
                      style: T.small.tint(h.inkSoft),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SectionHead(looking ? 'Found, ${found.length}' : Fmt.day(_day, now)),
          if (found.isEmpty)
            Text(
              'Nothing here goes by that name ${Fmt.onDay(_day, now)}.',
              style: T.body.tint(h.inkSoft),
            ),
          for (final (i, s) in found.indexed)
            _ClassRow(s, key: ValueKey(s.id), now: now, rule: i < found.length - 1),
        ],
      ],
    );
  }

  /// `2 classes are on, 6 of 8 rooms are free.`
  String _line(List<ClassSession> classes, DateTime now) {
    if (!sameDay(_day, now)) {
      final off = classes.where((s) => s.cancelled).length;
      return '${Fmt.plural(classes.length, 'class', 'classes')} ${Fmt.onDay(_day, now)}${off == 0 ? '.' : ', $off cancelled.'}';
    }
    final on = [
      for (final s in classes)
        if (!s.cancelled && !s.start.isAfter(now) && s.end.isAfter(now)) s,
    ];
    final free = rooms.length - {for (final s in on) s.room}.length;
    return '${on.isEmpty ? 'No class is' : '${Fmt.plural(on.length, 'class', 'classes')} ${on.length == 1 ? 'is' : 'are'}'} on right now. $free of ${rooms.length} rooms are free.';
  }
}

class _ClassRow extends StatelessWidget {
  const _ClassRow(this.s, {super.key, required this.now, required this.rule});
  final ClassSession s;
  final DateTime now;
  final bool rule;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final phase = s.phase(now);
    return CampusRow(
      leading: SizedBox(
        width: 46,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(Fmt.timeShort(s.start), style: T.figure.size(19).tint(h.ink)),
            ),
            const SizedBox(height: 5),
            Container(
              width: 24,
              height: 5,
              decoration: BoxDecoration(
                color: sectionTone(s.slot.section),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ],
        ),
      ),
      title: '${s.course.name}, ${s.slot.section}',
      sub: '${s.room}, ${context.campus.people.byId(s.teacherId).styled}',
      faint: phase == SessionPhase.after || s.cancelled,
      rule: rule,
      onTap: () => showClass(context, s),
      trailing: s.cancelled
          ? const Pill('Cancelled', tone: PillTone.warn, icon: Icons.close_rounded)
          : phase == SessionPhase.live
          ? const Pill('On now', tone: PillTone.good, icon: Icons.play_arrow_rounded)
          : s.substituted
          ? const Pill('Covered', icon: Icons.swap_horiz_rounded)
          : s.moved
          ? const Pill('Moved', icon: Icons.meeting_room_rounded)
          : null,
    );
  }
}
