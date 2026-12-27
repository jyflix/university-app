import '../../../../core/core.dart';
import 'found_art.dart';

/// The form for handing in something that was found. Closes with the id of the
/// new thing on the shelf.
class FoundForm extends StatefulWidget {
  const FoundForm({super.key});

  @override
  State<FoundForm> createState() => _FoundFormState();
}

class _FoundFormState extends State<FoundForm> {
  final _what = TextEditingController();
  final _note = TextEditingController();
  String? _place;

  @override
  void dispose() {
    _what.dispose();
    _note.dispose();
    super.dispose();
  }

  static String? _text(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();

  @override
  Widget build(BuildContext context) {
    final campus = context.campus;
    final me = context.me;
    final guard = campus.people.persona(Role.security);
    return SlipForm(
      title: 'I found something',
      paper: Paper.lilac,
      form: 'Found',
      issuer: University.mainGate,
      to: me.role == Role.security ? null : guard,
      toDoes: 'keeps it at the gate',
      send: 'Hand it in',
      onSend: (context) {
        final item = campus.board.reportFound(
          what: _what.text.trim(),
          place: _place!,
          byId: me.id,
          note: _note.text.trim(),
        );
        Navigator.of(context).pop(item.id);
      },
      ready: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Drop it at the gate', style: T.title.size(23)),
          const SizedBox(height: 5),
          Text(
            'It goes on the shelf in the app now. Leave the real thing at ${University.mainGate} when you pass.',
            style: T.body.tint(context.hues.inkSoft),
          ),
        ],
      ),
      steps: [
        SlipStep(
          label: 'What it is',
          question: 'What did you find?',
          value: _text(_what),
          ask: (_) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: CampusField(
                      label: 'Thing',
                      controller: _what,
                      hint: 'Black umbrella, blue water bottle',
                      maxLength: 40,
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  _Sketch(_what.text, tone: campus.board.found.length % 6),
                ],
              ),
              const SizedBox(height: 10),
              ChoiceWrap(
                options: {
                  for (final t in Thing.values)
                    if (t != Thing.other) t: t.label,
                },
                isOn: (t) => _what.text == t.label,
                onTap: (t) => setState(
                  () => _what.value = TextEditingValue(
                    text: t.label,
                    selection: TextSelection.collapsed(offset: t.label.length),
                  ),
                ),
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
            isOn: (p) => p == _place,
            onTap: (p) => setState(() => _place = p),
          ),
        ),
        SlipStep(
          label: 'Anything that proves whose it is',
          question: 'How would the owner know it?',
          hint: 'A sticker, a dent, initials. Leave out what only the owner should know.',
          value: _text(_note),
          optional: true,
          ask: (_) => CampusField(
            label: 'Details',
            controller: _note,
            hint: 'A dent near the base',
            maxLength: 100,
            onChanged: (_) => setState(() {}),
          ),
        ),
      ],
    );
  }
}

/// The thing beside its name, as soon as the name says what it is.
class _Sketch extends StatelessWidget {
  const _Sketch(this.what, {required this.tone});
  final String what;
  final int tone;

  @override
  Widget build(BuildContext context) {
    final thing = Thing.of(what);
    return Resize(
      child: thing == Thing.other
          ? const SizedBox.shrink()
          : Padding(
              padding: const EdgeInsets.only(left: 14),
              child: Swap(
                child: ThingPicture(key: ValueKey(thing), what, tone: tone, size: 78),
              ),
            ),
    );
  }
}
