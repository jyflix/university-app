import '../../../core/core.dart';

/// The form for an incident, in three short answers.
class ReportForm extends StatefulWidget {
  const ReportForm({super.key});

  @override
  State<ReportForm> createState() => _ReportFormState();
}

class _ReportFormState extends State<ReportForm> {
  final _what = TextEditingController();
  final _detail = TextEditingController();
  String? _place;

  @override
  void dispose() {
    _what.dispose();
    _detail.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final campus = context.campus;
    final what = _what.text.trim(), detail = _detail.text.trim();
    return SlipForm(
      title: 'Report an incident',
      paper: Paper.buff,
      form: 'Incident',
      issuer: University.mainGate,
      send: 'Write it down',
      onSend: (context) {
        campus.safety.report(title: what, place: _place!, detail: detail, byId: context.me.id);
        Navigator.of(context).pop();
        say(context, 'Written down', icon: Icons.edit_note_rounded, paper: Paper.buff);
      },
      steps: [
        SlipStep(
          label: 'What',
          question: 'What happened?',
          value: what.length < 3 ? null : what,
          ask: (_) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ChoiceWrap(
                options: {
                  for (final r in const [
                    'Light out',
                    'Door left open',
                    'Noise at night',
                    'Stray dog',
                    'Broken fence',
                    'Argument',
                  ])
                    r: r,
                },
                isOn: (r) => _what.text == r,
                onTap: (r) => setState(() => _what.text = r),
              ),
              const SizedBox(height: 14),
              CampusField(
                label: 'Or in your own words',
                controller: _what,
                hint: 'A window left open',
                maxLength: 40,
                onChanged: (_) => setState(() {}),
              ),
            ],
          ),
        ),
        SlipStep(
          label: 'Where',
          question: 'Where was it?',
          value: _place,
          auto: true,
          ask: (_) => ChoiceWrap(
            options: {for (final p in University.places) p.name: p.name},
            isOn: (p) => _place == p,
            onTap: (p) => setState(() => _place = p),
          ),
        ),
        SlipStep(
          label: 'Done about it',
          question: 'What did you do about it?',
          value: detail.isEmpty ? null : detail,
          optional: true,
          ask: (_) => CampusField(
            label: 'In a sentence or two',
            controller: _detail,
            hint: 'Locked it and told the warden',
            lines: 3,
            maxLength: 160,
            onChanged: (_) => setState(() {}),
          ),
        ),
      ],
    );
  }
}
