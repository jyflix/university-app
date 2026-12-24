import '../../../core/core.dart';

/// Asks why, then sends the slip back. The student reads the reason. True when
/// it went back.
Future<bool> declinePass(BuildContext context, Outpass pass) async {
  final store = context.campus.outpass;
  final who = context.campus.people.byId(pass.studentId);
  final reason = await showCampusSheet<String>(context, title: 'Not this time', lead: '${who.first} will read your reason.', builder: (_) => const _Reason());
  if (reason == null) return false;
  store.decline(pass.id, by: Role.warden, reason: reason);
  return true;
}

class _Reason extends StatefulWidget {
  const _Reason();

  @override
  State<_Reason> createState() => _ReasonState();
}

class _ReasonState extends State<_Reason> {
  final _text = TextEditingController();
  static const _usual = ['There is a test that day', 'Late too often', 'Too many nights away', 'Come and talk to me first'];

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ChoiceWrap(
          options: {for (final r in _usual) r: r},
          isOn: (r) => _text.text == r,
          onTap: (r) => setState(() => _text.value = TextEditingValue(text: r, selection: TextSelection.collapsed(offset: r.length))),
        ),
        const SizedBox(height: 14),
        CampusField(label: 'Reason', controller: _text, hint: 'A few words are enough', maxLength: 80, onChanged: (_) => setState(() {})),
        const SizedBox(height: 12),
        CampusButton('Send it back', tone: Tone.bad, onTap: _text.text.trim().isEmpty ? null : () => Navigator.pop(context, _text.text.trim())),
      ]);
}
