import 'dart:math' as math;

import '../../../core/core.dart';
import '../word/word_form.dart';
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

  /// The titles of the groups that are unfolded. People who are above the bar
  /// are folded into one line per group at first.
  final _open = <String>{};

  /// Average share of classes attended per week, oldest first. The daily log
  /// does not change during a day, so it is worked out once per section.
  final _weeks = <String, List<double>>{};

  List<double> _trend(AttendanceStore store, String section, List<Person> people) =>
      _weeks.putIfAbsent(section, () {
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
    final section = _section ??=
        c.timetable.teacherNowOrNext(me.id, now)?.slot.section ?? taught.keys.first;
    final course = taught[section]!;
    final people = c.people.section(section);
    double rate(Person p) => store.tally(p.id, course.code).rate;
    final sorted = [...people]..sort((a, b) => rate(a).compareTo(rate(b)));
    final low = [
      for (final p in sorted)
        if (rate(p) < University.attendanceBar) p,
    ];
    final well = sorted.sublist(low.length);
    final others = {
      'One bad week away': [
        for (final p in well)
          if (store.tally(p.id, course.code).canMiss < 3) p,
      ],
      'Doing fine': [
        for (final p in well.reversed)
          if (store.tally(p.id, course.code).canMiss >= 3) p,
      ],
    };
    final weeks = _trend(store, section, people);
    return CampusPage(
      title: 'Class',
      children: [
        const SizedBox(height: 4),
        ChoiceBar(
          options: {for (final s in taught.keys) s: s},
          value: section,
          onChanged: (s) => setState(() => _section = s),
        ),
        const SizedBox(height: 18),
        Swap(
          child: GlideColumn(
            key: ValueKey(section),
            children: [
              Text(_headline(low.length, people.length), style: T.title.size(23)),
              const SizedBox(height: 4),
              Text(
                '${course.name}, ${store.tally(people.first.id, course.code).held} classes so far. Each face stands at its attendance.',
                style: T.body.tint(context.hues.inkSoft),
              ),
              const SizedBox(height: 10),
              AttendanceSwarm(people: people, rate: rate),
              const SizedBox(height: 16),
              ToolTiles(section: section),
              const SizedBox(height: 4),
              Builder(
                builder: (row) => CampusRow(
                  leading: const GlyphDisc(Icons.campaign_rounded),
                  title: 'A word to $section',
                  sub: 'It lands in every inbox of the class',
                  trailing: Icon(Icons.chevron_right_rounded, color: context.hues.inkFaint),
                  onTap: () => openClassWord(row, section),
                  rule: false,
                ),
              ),
              const SectionHead('Week by week'),
              TrendLine(
                values: [for (final w in weeks) w * 100],
                labels: [for (var i = 0; i < 12; i++) Fmt.dayMonth(dayPlus(now, -7 * (11 - i)))],
                format: (v) => '${v.round()}%',
                floor: 50,
                name: 'Attendance per week',
              ),
              if (low.isNotEmpty) ...[
                SectionHead(
                  'Below 75%',
                  trailing: Text(
                    '${low.length}',
                    style: T.figureSmall.size(17).tint(context.hues.inkSoft),
                  ),
                ),
                for (final (i, p) in low.indexed)
                  _PersonRow(
                    p,
                    store.tally(p.id, course.code),
                    key: ValueKey(p.id),
                    last: i == low.length - 1,
                  ),
              ],
              for (final MapEntry(key: title, value: list) in others.entries)
                if (list.isNotEmpty) ...[
                  SectionHead(title),
                  _Folded(
                    list,
                    line: _range(rate(list.first), rate(list.last)),
                    open: _open.contains(title),
                    onTap: () => setState(() => _open.remove(title) || _open.add(title)),
                    row: (p, last) => _PersonRow(p, store.tally(p.id, course.code), last: last),
                  ),
                ],
            ],
          ),
        ),
      ],
    );
  }

  static String _range(double a, double b) => Fmt.percent(a) == Fmt.percent(b)
      ? 'At ${Fmt.percent(a)}'
      : 'From ${Fmt.percent(math.min(a, b))} to ${Fmt.percent(math.max(a, b))}';

  static String _headline(int low, int all) => switch (low) {
    0 => 'All $all are above 75%',
    1 => 'One person is below 75%',
    _ => '$low of $all are below 75%',
  };
}

/// A group as one line with a few faces. A tap unfolds the list of everybody.
class _Folded extends StatelessWidget {
  const _Folded(
    this.people, {
    required this.line,
    required this.open,
    required this.onTap,
    required this.row,
  });
  final List<Person> people;
  final String line;
  final bool open;
  final VoidCallback onTap;
  final Widget Function(Person p, bool last) row;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      CampusRow(
        leading: FaceStack(people, size: 38, max: 4, edge: context.hues.ground),
        title: Fmt.plural(people.length, 'person', 'people'),
        sub: line,
        trailing: AnimatedRotation(
          turns: open ? .5 : 0,
          duration: context.motion(Moves.brisk),
          child: Icon(Icons.expand_more_rounded, color: context.hues.inkSoft),
        ),
        onTap: onTap,
        rule: open,
      ),
      Fold(
        open: open,
        child: Column(children: [for (final p in people) row(p, p == people.last)]),
      ),
    ],
  );
}

class _PersonRow extends StatelessWidget {
  const _PersonRow(this.person, this.tally, {super.key, required this.last});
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
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (low) ...[
            Icon(Icons.trending_down_rounded, size: 18, color: h.bad),
            const SizedBox(width: 6),
          ],
          Text(Fmt.percent(tally.rate), style: T.figure.size(21).tint(low ? h.bad : h.ink)),
        ],
      ),
      onTap: () => context.push(StudentPage(person.id)),
      rule: !last,
    );
  }
}
