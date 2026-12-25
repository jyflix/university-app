import '../../../core/core.dart';
import 'sections.dart';
import 'student_page.dart';
import 'swarm.dart';
import 'tool_tiles.dart';

/// The people a teacher sees every week, with the ones who are slipping first.
class ClassTab extends StatefulWidget {
  const ClassTab({super.key});

  @override
  State<ClassTab> createState() => _ClassTabState();
}

class _ClassTabState extends State<ClassTab> {
  String? _section;

  /// Everyone who does well is one line until somebody wants to see them.
  bool _all = false;

  /// Average share of classes attended per week, oldest first. The daily log
  /// does not change during a day, so it is worked out once per section.
  final _weeks = <String, List<double>>{};

  List<double> _trend(AttendanceStore store, String section, List<Person> people) => _weeks.putIfAbsent(section, () {
        final logs = [for (final p in people) store.dayLog(p.id)];
        return [
          for (var w = 0; w < 12; w++)
            () {
              var sum = 0.0;
              var n = 0;
              for (final log in logs) {
                for (final v in log.sublist(w * 7, w * 7 + 7).nonNulls) {
                  sum += v;
                  n++;
                }
              }
              return n == 0 ? 0.0 : sum / n;
            }(),
        ];
      });

  @override
  Widget build(BuildContext context) {
    final c = context.campus;
    final me = context.me;
    final now = context.watchNow();
    final store = context.watch<AttendanceStore>();
    final taught = taughtBy(c.timetable, me.id);
    final section = _section ??= c.timetable.teacherNowOrNext(me.id, now)?.slot.section ?? taught.keys.first;
    final course = taught[section]!;
    final people = c.people.section(section);
    double rate(Person p) => store.tally(p.id, course.code).rate;
    final sorted = [...people]..sort((a, b) => rate(a).compareTo(rate(b)));
    final groups = [
      ('Below 75%', [for (final p in sorted) if (rate(p) < University.attendanceBar) p]),
      ('One bad week away', [for (final p in sorted) if (rate(p) >= University.attendanceBar && store.tally(p.id, course.code).canMiss < 3) p]),
    ];
    final fine = [for (final p in sorted) if (rate(p) >= University.attendanceBar && store.tally(p.id, course.code).canMiss >= 3) p];
    final weeks = _trend(store, section, people);
    return CampusPage(
      title: 'Class',
      children: [
        const SizedBox(height: 4),
        ChoiceBar(options: {for (final s in taught.keys) s: s}, value: section, onChanged: (s) => setState(() => _section = s)),
        const SizedBox(height: 18),
        Swap(
          child: Column(key: ValueKey(section), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(_headline(groups.first.$2.length, people.length), style: T.title.size(23)),
            const SizedBox(height: 4),
            Text('${course.name}, ${store.tally(people.first.id, course.code).held} classes so far. Each face stands at its attendance.', style: T.body.tint(context.hues.inkSoft)),
            const SizedBox(height: 10),
            AttendanceSwarm(people: people, rate: rate),
            const SizedBox(height: 16),
            ToolTiles(section: section),
            const SectionHead('Week by week'),
            TrendLine(
              values: [for (final w in weeks) w * 100],
              labels: [for (var i = 0; i < 12; i++) Fmt.dayMonth(dayPlus(now, -7 * (11 - i)))],
              format: (v) => '${v.round()}%',
              floor: 50,
              name: 'Attendance per week',
            ),
            for (final (title, list) in groups)
              if (list.isNotEmpty) ...[
                SectionHead(title, trailing: Text('${list.length}', style: T.figureSmall.size(17).tint(context.hues.inkSoft))),
                for (final (i, p) in list.indexed) _PersonRow(p, store.tally(p.id, course.code), last: i == list.length - 1),
              ],
            if (fine.isNotEmpty) ...[
              const SectionHead('Doing fine'),
              CampusRow(
                leading: FaceStack(fine.reversed.toList(), size: 38, max: 4, edge: context.hues.ground),
                title: Fmt.plural(fine.length, 'person', 'people'),
                sub: 'From ${Fmt.percent(rate(fine.first))} to ${Fmt.percent(rate(fine.last))}',
                trailing: AnimatedRotation(turns: _all ? .5 : 0, duration: context.motion(Moves.brisk), child: Icon(Icons.expand_more_rounded, color: context.hues.inkSoft)),
                onTap: () => setState(() => _all = !_all),
                rule: _all,
              ),
              Fold(open: _all, child: Column(children: [for (final (i, p) in fine.reversed.indexed) _PersonRow(p, store.tally(p.id, course.code), last: i == fine.length - 1)])),
            ],
          ]),
        ),
      ],
    );
  }

  static String _headline(int low, int all) => switch (low) {
        0 => 'All $all are above 75%',
        1 => 'One person is below 75%',
        _ => '$low of $all are below 75%',
      };
}

class _PersonRow extends StatelessWidget {
  const _PersonRow(this.person, this.tally, {required this.last});
  final Person person;
  final Tally tally;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final low = tally.rate < University.attendanceBar;
    return CampusRow(
      leading: FaceAvatar.of(person, size: 44),
      title: person.name,
      sub: attendanceLine(tally),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        if (low) ...[Icon(Icons.trending_down_rounded, size: 18, color: h.bad), const SizedBox(width: 6)],
        Text(Fmt.percent(tally.rate), style: T.figure.size(21).tint(low ? h.bad : h.ink)),
      ]),
      onTap: () => context.push(StudentPage(person.id)),
      rule: !last,
    );
  }
}
