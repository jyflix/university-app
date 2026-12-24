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
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SectionHead('Notes'),
      Slip(
        paper: Paper.white,
        lines: true,
        lift: .6,
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
        child: notes.isEmpty
            ? Text('A clean sheet. Write down what will matter later.', style: T.body.tint(Hues.slipInkSoft))
            : Resize(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  for (final (i, n) in notes.indexed)
                    Padding(
                      key: ValueKey('${notes.length - i}'),
                      padding: EdgeInsets.only(top: i == 0 ? 0 : 11),
                      child: _Penned(n, writes: i == 0 && fresh),
                    ),
                ]),
              ),
      ),
      const SizedBox(height: 14),
      Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Expanded(child: CampusField(label: 'Add a note', controller: _text, hint: 'Has a cousin in second year', onChanged: (_) => setState(() {}), onSubmitted: (_) => _write())),
        const SizedBox(width: 10),
        Padding(padding: const EdgeInsets.only(bottom: 3), child: RoundButton(Icons.edit_rounded, label: 'Write it down', size: 48, onTap: _text.text.trim().isEmpty ? null : _write)),
      ]),
    ]);
  }
}

/// A line in blue pen that slants the way a quick hand does.
class _Penned extends StatefulWidget {
  const _Penned(this.text, {required this.writes});
  final String text;
  final bool writes;

  @override
  State<_Penned> createState() => _PennedState();
}

class _PennedState extends State<_Penned> {
  /// Fixed when the line is first shown, so a rebuild does not cut it short.
  late final bool _writes = widget.writes && !context.calm;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: _writes ? 0 : 1, end: 1),
        duration: Duration(milliseconds: 260 + widget.text.length * 16),
        builder: (_, t, child) => ClipRect(clipper: _Upto(t), child: child),
        child: Transform(
          transform: Matrix4.skewX(-.14),
          child: Text(widget.text, style: T.lead.size(16.5).weight(520).width(92).tint(dryInk)),
        ),
      );
}

class _Upto extends CustomClipper<Rect> {
  _Upto(this.t);
  final double t;

  @override
  Rect getClip(Size size) => Rect.fromLTWH(-8, -4, (size.width + 16) * t, size.height + 8);

  @override
  bool shouldReclip(_Upto old) => old.t != t;
}
