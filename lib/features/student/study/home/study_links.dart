import '../../../../core/core.dart';
import '../../../shared/blackboard/drawing.dart';
import '../class/blackboards_page.dart';
import '../results/envelope.dart';
import '../results/grades_page.dart';
import '../results/result_page.dart';

/// The envelope with a term's result that the student has not opened yet. Shows
/// nothing when all of them have been opened.
class ResultWaiting extends StatelessWidget {
  const ResultWaiting({super.key});

  @override
  Widget build(BuildContext context) {
    final exams = context.watch<ExamStore>();
    final term = ExamStore.terms.where((t) => !exams.opened(t.id)).firstOrNull;
    if (term == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHead('Your ${term.name} result is in'),
        const SizedBox(height: 4),
        Builder(
          builder: (envelope) => Press(
            onTap: () => envelope.push(ResultPage(term.id)),
            give: .97,
            tilt: true,
            label: 'Sealed envelope, ${term.name} result',
            hint: 'Opens it',
            child: const SealedEnvelope(),
          ),
        ),
        const SizedBox(height: 14),
        Text('Break the seal when you feel ready.', style: T.body.tint(context.hues.inkSoft)),
      ],
    );
  }
}

/// The way to the week, to the blackboards and to the grades.
class StudyLinks extends StatelessWidget {
  const StudyLinks({super.key});

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final exams = context.watch<ExamStore>();
    final days = [
      for (var d = 1; d <= 6; d++)
        [
          for (final s in TimetableStore.slots)
            if (s.section == context.me.section && s.weekday == d) s,
        ],
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHead('Look something up', top: 34),
        CampusRow(
          leading: CustomPaint(
            size: const Size(52, 44),
            painter: _MiniWeave(days, [
              for (final c in TimetableStore.courses) (c.code, h.tone(c.tone)),
            ], h.line),
          ),
          title: 'Your week',
          sub: 'Every class from Monday to Saturday',
          trailing: Icon(Icons.chevron_right_rounded, color: h.inkFaint),
          onTap: () => context.openLink(const AppLink(LinkKind.register)),
        ),
        if (context.watch<BlackboardStore>().forSection(context.me.section!).firstOrNull
            case (final board, final c)?)
          CampusRow(
            leading: DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                border: Border.all(color: BoardLook.of(context).wood, width: 3),
                borderRadius: BorderRadius.circular(4),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: CustomPaint(
                  size: const Size(52, 43),
                  painter: SlatePainter(BoardLook.of(context)),
                  foregroundPainter: SmallDrawing(board),
                ),
              ),
            ),
            title: 'Blackboards',
            sub: '${board.title}, from ${c.course.name}',
            trailing: Icon(Icons.chevron_right_rounded, color: h.inkFaint),
            onTap: () => context.push(const BlackboardsPage()),
          ),
        CampusRow(
          leading: SizedBox(
            width: 52,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                exams.cgpa.toStringAsFixed(2),
                style: T.figure.size(27).tint(h.bloomText),
              ),
            ),
          ),
          title: 'Grades',
          sub: 'Every semester, and what this one could be',
          trailing: Icon(Icons.chevron_right_rounded, color: h.inkFaint),
          onTap: () => context.push(const GradesPage()),
          rule: false,
        ),
      ],
    );
  }
}

/// The student's week in miniature, in the colours of the courses.
class _MiniWeave extends CustomPainter {
  _MiniWeave(this.days, this.tones, this.thread);
  final List<List<ClassSlot>> days;
  final List<(String, Color)> tones;
  final Color thread;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width / 6;
    final line = Paint()
      ..strokeWidth = 1.4
      ..color = thread;
    for (final (d, day) in days.indexed) {
      final x = w * d;
      canvas.drawLine(Offset(x + w / 2, 0), Offset(x + w / 2, size.height), line);
      for (final s in day) {
        double y(int m) => (m - 530) / 440 * size.height;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTRB(x + 1, y(s.start), x + w - 1, y(s.end)),
            const Radius.circular(1.5),
          ),
          Paint()..color = tones.firstWhere((t) => t.$1 == s.code).$2,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_MiniWeave old) => old.thread != thread;
}
