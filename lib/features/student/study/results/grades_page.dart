import '../../../../core/core.dart';
import 'mark_rail.dart';

/// The results of every term so far, and a calculator that predicts the average
/// of the current one.
class GradesPage extends StatelessWidget {
  const GradesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final exams = context.watch<ExamStore>();
    final open = [
      for (final t in ExamStore.terms)
        if (exams.opened(t.id)) t,
    ];
    final sealed = [
      for (final t in ExamStore.terms)
        if (!exams.opened(t.id)) t,
    ];
    return CampusPage(
      title: 'Grades',
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            RollingNumber(exams.cgpa, decimals: 2, style: T.figureLarge.size(64).tint(h.ink)),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  'CGPA over ${Fmt.plural(open.length, 'semester')}, ${open.fold(0, (s, t) => s + t.credits)} credits',
                  style: T.body.tint(h.inkSoft),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        TrendLine(
          values: [for (final t in open) t.sgpa],
          labels: [for (final t in open) t.name],
          format: (v) => v.toStringAsFixed(2),
          height: 110,
          floor: (open.map((t) => t.sgpa).reduce((a, b) => a < b ? a : b) - .4).floor(),
          name: 'Average per semester',
        ),
        const SectionHead('Semesters'),
        for (final t in sealed)
          CampusRow(
            key: ValueKey(t.id),
            title: t.name,
            sub: 'Still in its envelope',
            leading: Icon(Icons.mail_rounded, size: 30, color: h.bloomText),
            trailing: Text('Open', style: T.label.tint(h.bloomText)),
            onTap: () => context.openLink(AppLink(LinkKind.result, t.id)),
          ),
        for (final (i, t) in open.reversed.indexed)
          CampusRow(
            key: ValueKey(t.id),
            title: t.name,
            sub: [for (final g in t.grades) g.letter].join('  '),
            trailing: Text(t.sgpa.toStringAsFixed(2), style: T.figure.tint(h.ink)),
            rule: i < open.length - 1,
            onTap: () => context.openLink(AppLink(LinkKind.result, t.id)),
          ),
        const _WhatIf(),
      ],
    );
  }
}

/// Sliders for this term's courses. The predicted average rolls along.
class _WhatIf extends StatefulWidget {
  const _WhatIf();

  @override
  State<_WhatIf> createState() => _WhatIfState();
}

class _WhatIfState extends State<_WhatIf> {
  static const _codes = [...TimetableStore.attended, 'CS207', 'EN205'];
  late final Map<String, int> _marks = {for (final c in _codes) c: _start(c)};

  /// Where the slider of [code] starts: at the average of the work that is already
  /// marked, in percent, or at 75 when there is none.
  int _start(String code) {
    final work = context.campus.work;
    final done = [
      for (final a in work.forSection(context.me.section!))
        if (a.code == code)
          if (work.submission(a.id, context.me.id) case final s? when s.marked) s.score! / a.points,
    ];
    return done.isEmpty
        ? 75
        : (done.reduce((a, b) => a + b) / done.length * 100).round().clamp(
            MarkRail.from,
            MarkRail.to,
          );
  }

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final table = context.campus.timetable;
    final term = Term('now', 'This semester', [
      for (final code in _codes)
        CourseGrade(code, table.course(code).name, table.course(code).credits, _marks[code]!),
    ]);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHead('What if', top: 36),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Text(
                'Set the marks you expect. This is what the semester would come to.',
                style: T.body.tint(h.inkSoft),
              ),
            ),
            const SizedBox(width: 16),
            RollingNumber(term.sgpa, decimals: 2, style: T.figureLarge.tint(h.bloomText)),
          ],
        ),
        const SizedBox(height: 10),
        for (final g in term.grades) ...[
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(child: Text(g.name, style: T.lead)),
              const SizedBox(width: 10),
              Text(_next(g), style: T.small.tint(h.inkSoft)),
            ],
          ),
          MarkRail(
            marks: g.marks,
            letter: g.letter,
            name: g.name,
            color: h.tone(table.course(g.code).tone),
            onChanged: (v) => setState(() => _marks[g.code] = v),
          ),
        ],
        const SizedBox(height: 8),
        Text(
          'Starts from your marked work, or 75 where nothing was marked yet.',
          style: T.small.tint(h.inkSoft),
        ),
      ],
    );
  }

  static String _next(CourseGrade g) {
    final up = MarkRail.letters.entries.where((e) => e.key > g.marks).firstOrNull;
    return up == null
        ? '${g.marks} marks'
        : '${g.marks}, ${up.key - g.marks} more for ${'OAF'.contains(up.value[0]) ? 'an' : 'a'} ${up.value}';
  }
}
