import '../../../core/core.dart';
import '../kite/ward_day.dart';
import 'kite_chart.dart';

/// The guardian's second tab: how often the student comes to class, which exam
/// is next, and what came of the last one.
class StudiesPage extends StatelessWidget {
  const StudiesPage({super.key});

  @override
  Widget build(BuildContext context) =>
      const CampusPage(title: 'Studies', children: [_Standing(), _Exams(), _Results()]);
}

/// Attendance, measured against the share that is needed to sit the exam.
class _Standing extends StatelessWidget {
  const _Standing();

  @override
  Widget build(BuildContext context) {
    final ward = context.ward;
    final store = context.watch<AttendanceStore>();
    if (store.tallies(ward.id).isEmpty) return const SizedBox.shrink();
    final low = store
        .tallies(ward.id)
        .values
        .where((t) => t.rate < University.attendanceBar)
        .length;
    final bar = Fmt.percent(University.attendanceBar);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHead(
          'Attendance',
          top: 10,
          action: 'All classes',
          onAction: () => context.openLink(const AppLink(LinkKind.register)),
        ),
        Text(
          '${Fmt.percent(store.overall(ward.id))} in all. An exam asks for $bar${low == 0 ? ', and every course has it' : ''}.',
          style: T.body.tint(context.hues.inkSoft),
        ),
        const SizedBox(height: 8),
        KiteChart(ward.id, sky: 210),
      ],
    );
  }
}

/// The next exam. The others are one tap away.
class _Exams extends StatefulWidget {
  const _Exams();

  @override
  State<_Exams> createState() => _ExamsState();
}

class _ExamsState extends State<_Exams> {
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final exams = [
      for (final e in context.watch<ExamStore>().exams)
        if (e.start.isAfter(now)) e,
    ];
    if (exams.isEmpty) return const SizedBox.shrink();
    return Column(
      children: [
        SectionHead(
          'Exams',
          action: exams.length < 2 ? null : (_all ? 'Fewer' : 'All ${exams.length}'),
          onAction: () => setState(() => _all = !_all),
        ),
        _ExamRow(exams.first, now, rule: _all),
        if (exams.length > 1)
          Fold(
            open: _all,
            child: Column(
              children: [for (final e in exams.skip(1)) _ExamRow(e, now, rule: e != exams.last)],
            ),
          ),
      ],
    );
  }
}

class _ExamRow extends StatelessWidget {
  const _ExamRow(this.e, this.now, {required this.rule});
  final Exam e;
  final DateTime now;
  final bool rule;

  @override
  Widget build(BuildContext context) => CampusRow(
    leading: SizedBox(
      width: 46,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${e.start.day}', style: T.figure.size(25)),
          Text(Fmt.month(e.start), style: T.tiny.tint(context.hues.inkSoft)),
        ],
      ),
    ),
    title: context.campus.timetable.course(e.code).name,
    sub:
        '${Fmt.weekdayShort(e.start)} ${Fmt.time(e.start)}, ${context.watch<AttendanceStore>().maySit(context.ward.id, e.code) ? '${e.hall.replaceAll(' ', '\u00A0')}, seat\u00A0${e.seat}' : 'not on the hall ticket yet'}',
    trailing: Text(Fmt.until(e.start, now), style: T.small.tint(context.hues.inkSoft)),
    rule: rule,
  );
}

/// The latest result, or an envelope while the student has not opened it, and
/// the last work that was marked.
class _Results extends StatelessWidget {
  const _Results();

  @override
  Widget build(BuildContext context) {
    final exams = context.watch<ExamStore>();
    final last = ExamStore.terms.where((t) => exams.opened(t.id)).lastOrNull;
    final sealed = ExamStore.terms.where((t) => !exams.opened(t.id)).lastOrNull;
    final ward = context.ward, name = ward.first;
    final work = context.watch<WorkStore>();
    final marked = work
        .forSection(ward.section!)
        .where((a) => work.stateOf(a, ward.id) == WorkState.marked)
        .lastOrNull;
    return Column(
      children: [
        SectionHead(
          'Results',
          action: 'All results',
          onAction: () => context.openLink(const AppLink(LinkKind.result)),
        ),
        if (sealed != null)
          CampusRow(
            leading: const _Envelope(),
            title: '${sealed.name} is out',
            sub: '$name opens it first. Then you can.',
            rule: marked != null,
            onTap: () => context.openLink(AppLink(LinkKind.result, sealed.id)),
          )
        else if (last != null)
          CampusRow(
            leading: SizedBox(
              width: 46,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(last.sgpa.toStringAsFixed(2), style: T.figure.size(25)),
              ),
            ),
            title: last.name,
            sub: 'Out of 10, over ${Fmt.plural(last.grades.length, 'course')}',
            rule: marked != null,
            onTap: () => context.openLink(AppLink(LinkKind.result, last.id)),
          ),
        if (marked != null)
          CampusRow(
            leading: SizedBox(
              width: 46,
              child: Text(
                '${work.submission(marked.id, ward.id)!.score}',
                style: T.figure.size(25),
              ),
            ),
            title: marked.title,
            sub: 'Out of ${marked.points}, ${context.campus.timetable.course(marked.code).name}',
            rule: false,
            onTap: () => context.openLink(AppLink(LinkKind.work, marked.id)),
          ),
      ],
    );
  }
}

/// The envelope beside a result that the student has not opened yet.
class _Envelope extends StatelessWidget {
  const _Envelope();

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 46,
    child: Align(
      alignment: Alignment.centerLeft,
      child: Icon(Icons.mail_rounded, size: 27, color: context.hues.bloomText),
    ),
  );
}
