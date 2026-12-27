import '../../../core/core.dart';
import '../kite/ward_day.dart';

/// Results term by term. A term stays sealed here until the student has opened
/// it, so that they are the first to know.
class ResultsPage extends StatefulWidget {
  const ResultsPage({super.key, this.termId});
  final String? termId;

  @override
  State<ResultsPage> createState() => _ResultsPageState();
}

class _ResultsPageState extends State<ResultsPage> {
  late String _on = widget.termId ?? _latest;

  String get _latest {
    final exams = context.campus.exams;
    return (ExamStore.terms.where((t) => exams.opened(t.id)).lastOrNull ?? ExamStore.terms.last).id;
  }

  @override
  Widget build(BuildContext context) {
    final exams = context.watch<ExamStore>();
    final name = context.ward.first;
    final term = exams.term(_on);
    final open = [
      for (final t in ExamStore.terms)
        if (exams.opened(t.id)) t,
    ];
    return CampusPage(
      title: 'Results',
      lead: open.isEmpty
          ? null
          : '${exams.cgpa.toStringAsFixed(2)} out of 10 across ${Fmt.plural(open.length, 'semester')}.',
      children: [
        const SizedBox(height: 4),
        ChoiceBar<String>(
          options: {for (final t in ExamStore.terms) t.id: t.name},
          value: _on,
          onChanged: (v) => setState(() => _on = v),
        ),
        const SizedBox(height: 18),
        Swap(
          child: KeyedSubtree(
            key: ValueKey('$_on ${exams.opened(_on)}'),
            child: exams.opened(_on) ? _Marks(term) : _Sealed(term),
          ),
        ),
        const SizedBox(height: 22),
        if (exams.opened(_on))
          CampusButton(
            'Write to $name',
            icon: Icons.chat_bubble_rounded,
            onTap: () => context.writeTo(context.ward),
          ),
      ],
    );
  }
}

/// The marksheet, on white paper.
class _Marks extends StatelessWidget {
  const _Marks(this.term);
  final Term term;

  @override
  Widget build(BuildContext context) {
    final best = term.grades.reduce((a, b) => a.marks >= b.marks ? a : b);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Slip(
          paper: Paper.white,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SlipHead(title: term.name, issuer: '${context.ward.name}, ${University.name}'),
              const SizedBox(height: 12),
              for (final g in term.grades)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Expanded(child: Text(g.name, style: T.body.weight(540).tint(Hues.slipInk))),
                      const SizedBox(width: 12),
                      Text('${g.marks}', style: T.figureSmall.size(17).tint(Hues.slipInkSoft)),
                      SizedBox(
                        width: 44,
                        child: Text(
                          g.letter,
                          textAlign: TextAlign.right,
                          style: T.title.size(20).tint(Hues.slipInk),
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 8),
              const DottedRule(),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(child: Text('Grade average', style: T.lead.tint(Hues.slipInk))),
                  Text(
                    term.sgpa.toStringAsFixed(2),
                    style: T.figureLarge.size(36).tint(Hues.slipInk),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Text('Best in ${best.name}, with ${best.marks}. Worth a word.', style: T.body.size(16.5)),
      ],
    );
  }
}

/// A closed envelope with the student's name on it.
class _Sealed extends StatelessWidget {
  const _Sealed(this.term);
  final Term term;

  @override
  Widget build(BuildContext context) {
    final name = context.ward.first;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AspectRatio(
          aspectRatio: 1.62,
          child: CustomPaint(
            painter: _EnvelopePainter(context.hues.dark),
            child: Align(
              alignment: const Alignment(0, .66),
              child: Text('For $name, ${term.name}', style: T.lead.tint(Hues.slipInk)),
            ),
          ),
        ),
        const SizedBox(height: 18),
        Text('$name has not opened this yet', style: T.heading),
        const SizedBox(height: 4),
        Text(
          'It opens here as soon as they have read it themselves. No peeking, not even for you.',
          style: T.body.tint(context.hues.inkSoft),
        ),
        const SizedBox(height: 18),
        Handoff(to: Role.student, doing: 'to open it', link: AppLink(LinkKind.result, term.id)),
      ],
    );
  }
}

class _EnvelopePainter extends CustomPainter {
  _EnvelopePainter(this.dark);
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final p = Paint();
    final body = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(7));
    final paper = dark ? const Color(0xFFEAE3EE) : const Color(0xFFFFFFFF);
    canvas
      ..drawRRect(
        body.shift(const Offset(0, 7)),
        Paint()
          ..color = const Color(0xFF1C1030).withValues(alpha: .12)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
      )
      ..drawRRect(body, p..color = paper)
      ..save()
      ..clipRRect(body)
      ..drawPath(
        Path()
          ..moveTo(0, 0)
          ..lineTo(w * .46, h * .53)
          ..quadraticBezierTo(w * .5, h * .57, w * .54, h * .53)
          ..lineTo(w, 0)
          ..close(),
        p..color = Color.lerp(paper, const Color(0xFF6C5A86), .13)!,
      )
      ..restore()
      ..translate(w * .5, h * .47);
    paintBlossom(canvas, h * .135, Flowers.gulmohar);
  }

  @override
  bool shouldRepaint(_EnvelopePainter old) => old.dark != dark;
}
