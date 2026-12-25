import '../../../core/core.dart';

/// Asks why a paper is refused. The answer is written on the paper.
Future<void> showRefuse(BuildContext context, PaperRequest request) {
  final who = context.campus.people.byId(request.studentId);
  return showCampusSheet<void>(
    context,
    title: 'Why not?',
    lead: '${who.first} reads your answer on the paper and can ask again.',
    builder: (_) => _Reasons(request, page: Navigator.of(context).context),
  );
}

class _Reasons extends StatefulWidget {
  const _Reasons(this.request, {required this.page});
  final PaperRequest request;
  final BuildContext page;

  @override
  State<_Reasons> createState() => _ReasonsState();
}

class _ReasonsState extends State<_Reasons> {
  final _own = TextEditingController();
  String? _pick;

  static const _usual = ['The name does not match', 'A bill is still open', 'Say what it is for', 'You have one that is still valid'];

  String get _why => _own.text.trim().isNotEmpty ? _own.text.trim() : (_pick ?? '');

  @override
  void dispose() {
    _own.dispose();
    super.dispose();
  }

  void _refuse() {
    final r = widget.request, papers = context.campus.papers;
    final who = context.campus.people.byId(r.studentId);
    Navigator.pop(context);
    // Taken back in the meantime: the page below says so.
    if (!papers.pending.contains(r)) return;
    papers.decide(r.id, seal: false, reason: _why);
    say(widget.page, '${who.first} knows why', icon: Icons.reply_rounded);
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ChoiceWrap(
          options: {for (final w in _usual) w: w},
          isOn: (w) => w == _pick && _own.text.trim().isEmpty,
          onTap: (w) => setState(() {
            _pick = w;
            _own.clear();
          }),
        ),
        const SizedBox(height: 16),
        CampusField(label: 'In your own words', controller: _own, hint: 'One sentence is enough', maxLength: 140, onChanged: (_) => setState(() {})),
        const SizedBox(height: 16),
        CampusButton('Send it back', tone: Tone.bad, onTap: _why.isEmpty ? null : _refuse),
      ]);
}
