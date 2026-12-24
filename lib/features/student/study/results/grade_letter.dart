import '../../../../core/core.dart';

/// The statement of grades. When [fresh], it prints itself line by line, rolls
/// up the average and throws petals once.
class GradeLetter extends StatefulWidget {
  const GradeLetter(this.term, {super.key, required this.fresh});
  final Term term;
  final bool fresh;

  @override
  State<GradeLetter> createState() => _GradeLetterState();
}

class _GradeLetterState extends State<GradeLetter> with SingleTickerProviderStateMixin {
  late final _print = AnimationController(vsync: this, duration: Duration(milliseconds: 500 + widget.term.grades.length * 330))..addListener(_line);
  final _figure = GlobalKey();
  int _printed = 0;
  bool _summed = false;
  bool _begun = false;

  int get _lines => widget.term.grades.length;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_begun) return;
    _begun = true;
    if (!widget.fresh || context.calm) {
      _print.value = 1;
      _summed = true;
      return;
    }
    _print.forward().whenComplete(_sum);
  }

  /// One tick per printed line.
  void _line() {
    final n = (_print.value * _lines).floor();
    if (n == _printed) return;
    _printed = n;
    if (widget.fresh && mounted && !context.calm) Buzz.tick(context);
  }

  Future<void> _sum() async {
    if (!mounted) return;
    setState(() => _summed = true);
    await Future<void>.delayed(const Duration(milliseconds: 760));
    if (!mounted || _figure.currentContext == null) return;
    Buzz.thud(context);
    PetalBurst.fire(_figure.currentContext!, Flowers.gulmohar, count: 34);
  }

  @override
  void dispose() {
    _print.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final term = widget.term;
    return Slip(
      paper: Paper.white,
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SlipHead(title: 'Statement of grades', number: context.me.cardNo, issuer: '${University.name}, ${context.me.name}'),
        const SizedBox(height: 12),
        AnimatedBuilder(
          animation: _print,
          builder: (context, _) => Column(children: [
            for (final (i, g) in term.grades.indexed) ClipRect(clipper: _Printed(Curves.easeInOut.transform((_print.value * _lines - i).clamp(0, 1))), child: _GradeLine(g)),
          ]),
        ),
        const DottedRule(),
        const SizedBox(height: 14),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Average this term', style: T.small.tint(Hues.slipInkSoft)),
              const SizedBox(height: 2),
              SizedBox(
                key: _figure,
                height: 58,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: AnimatedOpacity(
                    duration: context.motion(Moves.quick),
                    opacity: _summed ? 1 : 0,
                    child: RollingNumber(_summed ? term.sgpa : 0, decimals: 2, duration: const Duration(milliseconds: 900), style: T.figureLarge.size(50).tint(Hues.slipInk)),
                  ),
                ),
              ),
              Text('SGPA out of 10, ${term.credits} credits', style: T.small.tint(Hues.slipInkSoft)),
            ]),
          ),
          Column(children: [
            Signature(context.campus.people.persona(Role.admin).name, signed: _summed, size: const Size(100, 36)),
            Text('Controller of exams', style: T.tiny.tint(Hues.slipInkSoft)),
          ]),
        ]),
      ]),
    );
  }
}

class _GradeLine extends StatelessWidget {
  const _GradeLine(this.g);
  final CourseGrade g;

  @override
  Widget build(BuildContext context) => MergeSemantics(
        child: Column(children: [
          const DottedRule(),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(g.name, style: T.body.weight(620).tint(Hues.slipInk)),
                  Text('${Fmt.plural(g.credits, 'credit')}, ${g.marks} marks', style: T.small.tint(Hues.slipInkSoft)),
                ]),
              ),
              const SizedBox(width: 12),
              SizedBox(width: 44, child: Text(g.letter, textAlign: TextAlign.right, style: T.figure.size(27).tint(Hues.slipInk))),
            ]),
          ),
        ]),
      );
}

class _Printed extends CustomClipper<Rect> {
  const _Printed(this.t);
  final double t;

  @override
  Rect getClip(Size size) => Rect.fromLTWH(0, 0, size.width * t, size.height);

  @override
  bool shouldReclip(_Printed old) => old.t != t;
}
