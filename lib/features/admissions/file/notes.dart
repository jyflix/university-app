import '../../../core/core.dart';

/// What the desk knows about somebody, written in pen on a ruled sheet. The
/// newest note is on top and writes itself in.
class NotesPart extends StatefulWidget {
  const NotesPart(this.a, {super.key});
  final Applicant a;

  @override
  State<NotesPart> createState() => _NotesPartState();
}

class _NotesPartState extends State<NotesPart> {
  final _text = TextEditingController();
  late int _known = widget.a.notes.length;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _write() {
    final text = _text.text.trim();
    if (text.isEmpty) return;
    FocusScope.of(context).unfocus();
    context.campus.admissions.note(widget.a.id, text);
    Buzz.tick(context);
    setState(_text.clear);
  }

  @override
  Widget build(BuildContext context) {
    final notes = widget.a.notes;
    final fresh = notes.length > _known;
    if (fresh) afterFrame(this, () => _known = notes.length);
    final rule = MediaQuery.textScalerOf(context).scale(25);
    final margin = 18 + MediaQuery.textScalerOf(context).scale(42);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHead('Notes'),
        Slip(
          paper: Paper.white,
          lift: .6,
          padding: EdgeInsets.zero,
          child: CustomPaint(
            painter: _Ruled(rule, margin),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, _Ruled.top, 16, 14),
              child: Resize(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (notes.isEmpty)
                      Padding(
                        padding: EdgeInsets.only(left: margin - 18 + 10),
                        child: Text(
                          'A clean sheet. Write down what will matter later.',
                          strutStyle: _line,
                          style: T.body.tint(Hues.slipInkSoft),
                        ),
                      ),
                    for (final (i, note) in notes.indexed)
                      MergeSemantics(
                        key: ValueKey(notes.length - i),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: margin - 18 + 10,
                              child: Text(
                                Fmt.dayMonth(note.at),
                                maxLines: 1,
                                softWrap: false,
                                strutStyle: _line,
                                style: T.small.width(88).tint(Hues.slipInkSoft),
                              ),
                            ),
                            Expanded(
                              child: _Penned(note.text, rule: rule, writes: i == 0 && fresh),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: CampusField(
                label: 'Add a note',
                controller: _text,
                hint: 'Has a cousin in second year',
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => _write(),
              ),
            ),
            const SizedBox(width: 10),
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: RoundButton(
                Icons.edit_rounded,
                label: 'Write it down',
                size: 48,
                onTap: _text.text.trim().isEmpty ? null : _write,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Every line of the sheet is this high, whatever stands on it.
const _line = StrutStyle(
  fontSize: 16.5,
  height: 25 / 16.5,
  leadingDistribution: TextLeadingDistribution.even,
  forceStrutHeight: true,
);

/// The lines of an exercise book, with a red one where the margin ends.
class _Ruled extends CustomPainter {
  _Ruled(this.rule, this.margin);
  final double rule;
  final double margin;

  /// Where the first line of writing begins.
  static const top = 14.0;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..strokeWidth = 1;
    for (var y = top + rule * .92; y < size.height - 5; y += rule) {
      canvas.drawLine(
        Offset(0, y),
        Offset(size.width, y),
        p..color = const Color(0xFF3B2B6B).withValues(alpha: .14),
      );
    }
    canvas.drawLine(
      Offset(margin, 0),
      Offset(margin, size.height),
      p..color = const Color(0xFFD8455A).withValues(alpha: .5),
    );
  }

  @override
  bool shouldRepaint(_Ruled old) => old.rule != rule || old.margin != margin;
}

/// A note in blue pen that slants the way a quick hand does.
class _Penned extends StatefulWidget {
  const _Penned(this.text, {required this.rule, required this.writes});
  final String text;
  final double rule;
  final bool writes;

  @override
  State<_Penned> createState() => _PennedState();
}

class _PennedState extends State<_Penned> {
  /// Fixed when the note is first shown, so a rebuild does not cut it short.
  late final bool _writes = widget.writes && !context.calm;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: _writes ? 0 : 1, end: 1),
    duration: Duration(milliseconds: 260 + widget.text.length * 16),
    builder: (_, t, child) =>
        t == 1 ? child! : ClipPath(clipper: _Upto(t, widget.rule), child: child),
    child: Text(
      widget.text,
      strutStyle: _line,
      style: T.lead
          .size(16.5)
          .weight(520)
          .width(92)
          .tint(dryInk)
          .copyWith(fontStyle: FontStyle.italic),
    ),
  );
}

/// Shows what the pen has written so far, one line after the other.
class _Upto extends CustomClipper<Path> {
  _Upto(this.t, this.rule);
  final double t;
  final double rule;

  @override
  Path getClip(Size size) {
    final at = t * (size.height / rule).round(), full = at.floor();
    return Path()
      ..addRect(Rect.fromLTRB(-8, -4, size.width + 8, full * rule))
      ..addRect(Rect.fromLTWH(-8, full * rule, (size.width + 16) * (at - full), rule));
  }

  @override
  bool shouldReclip(_Upto old) => old.t != t || old.rule != rule;
}
