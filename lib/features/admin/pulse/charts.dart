import '../../../core/core.dart';
import '../applicants/files_page.dart';
import '../classes/classes_page.dart';
import 'part_page.dart';
import 'parts.dart';

/// Fees that came in on each of the last fourteen days.
class FeesChart extends StatelessWidget {
  const FeesChart({super.key});

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final finance = context.watch<FinanceStore>();
    final days = [...finance.daily.take(finance.daily.length - 1), finance.collectedToday];
    final total = days.fold(0, (a, b) => a + b);
    DateTime day(int i) => DateTime(now.year, now.month, now.day - (days.length - 1 - i));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHead(
          'Fees over two weeks',
          action: 'Bills',
          onAction: () => context.push(const PartPage(Part.fees)),
        ),
        Text(
          '${Fmt.rupeesShort(total)} came in since ${Fmt.dayMonth(day(0))}.',
          style: T.body.tint(context.hues.inkSoft),
        ),
        const SizedBox(height: 12),
        Columns(
          name: 'Fees collected each day',
          values: days,
          labels: [
            for (var i = 0; i < days.length; i++)
              i == days.length - 1
                  ? 'Today'
                  : (days.length - 1 - i) % 4 == 0
                  ? Fmt.dayMonth(day(i))
                  : '',
          ],
          format: (v) => Fmt.rupeesShort(v.round()),
          height: 130,
        ),
      ],
    );
  }
}

/// How often each section comes to class, next to the attendance that is needed
/// to sit the exams.
class SectionsChart extends StatelessWidget {
  const SectionsChart({super.key});

  @override
  Widget build(BuildContext context) {
    context.watch<AttendanceStore>();
    final h = context.hues, c = context.campus;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHead(
          'Attendance by section',
          action: 'Classes',
          onAction: () => context.push(const ClassesPage()),
        ),
        for (final (i, s) in sections.indexed)
          Builder(
            builder: (context) {
              final people = c.people.section(s), rate = termRate(c, people);
              final under = people
                  .where(
                    (p) =>
                        c.attendance.tallies(p.id).isNotEmpty &&
                        c.attendance.overall(p.id) < University.attendanceBar,
                  )
                  .length;
              return Press(
                onTap: () => context.push(ClassesPage(section: s)),
                give: .985,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(s, style: T.lead),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              under == 0
                                  ? 'Everyone may sit the exam'
                                  : '$under of ${people.length} below ${Fmt.percent(University.attendanceBar)}',
                              style: T.small.tint(h.inkSoft),
                            ),
                          ),
                          Text(Fmt.percent(rate), style: T.figure),
                        ],
                      ),
                      const SizedBox(height: 8),
                      MeterBar(
                        rate,
                        goal: University.attendanceBar,
                        goalLabel: i == sections.length - 1
                            ? '${Fmt.percent(University.attendanceBar)} needed'
                            : null,
                        label: '$s, ${Fmt.percent(rate)}',
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
      ],
    );
  }
}

/// How many of this year's applicants are at each stage, from seed to bloom.
class ApplicantsChart extends StatefulWidget {
  const ApplicantsChart({super.key});

  @override
  State<ApplicantsChart> createState() => _ApplicantsChartState();
}

class _ApplicantsChartState extends State<ApplicantsChart> {
  int _stage = Stage.offered.index;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AdmissionStore>();
    final counts = [for (final s in Stage.values) store.count(s)];
    final stage = Stage.values[_stage];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHead(
          'Applicants by stage',
          action: 'All files',
          onAction: () => context.push(const FilesPage()),
        ),
        Text(
          '${counts.fold(0, (a, b) => a + b)} people asked about a place, and ${counts[Stage.enrolled.index]} of them enrolled.',
          style: T.body.tint(context.hues.inkSoft),
        ),
        const SizedBox(height: 12),
        Columns(
          name: 'Applicants by stage',
          values: counts,
          labels: [for (final s in Stage.values) s.label],
          format: (v) => '${v.round()}',
          initial: _stage,
          onPick: (i) => setState(() => _stage = i),
          height: 120,
        ),
        const SizedBox(height: 12),
        CampusButton(
          counts[_stage] == 0 ? 'No files here' : 'Open ${Fmt.plural(counts[_stage], 'file')}',
          tone: Tone.quiet,
          onTap: counts[_stage] == 0 ? null : () => context.push(FilesPage(stage: stage)),
        ),
      ],
    );
  }
}
