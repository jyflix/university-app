import '../../../core/core.dart';
import '../visitors/pick_person.dart';
import 'box.dart';

/// The form for a parcel that a courier hands over. The owner hears of it right
/// away.
class ReceiveForm extends StatefulWidget {
  const ReceiveForm({super.key});

  @override
  State<ReceiveForm> createState() => _ReceiveFormState();
}

class _ReceiveFormState extends State<ReceiveForm> {
  Person? _to;
  BoxLook? _look;
  final _carrier = TextEditingController();

  static const _carriers = ['Hoopoe', 'Town Post', 'Paperkite', 'Redstart'];

  @override
  void dispose() {
    _carrier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final campus = context.campus;
    final carrier = _carrier.text.trim();
    return SlipForm(
      title: 'Take a parcel in',
      paper: Paper.lilac,
      form: 'Parcel',
      issuer: University.mainGate,
      to: _to,
      toDoes: 'gets the code',
      send: 'Put it on the shelf',
      onSend: (context) {
        campus.gate.receive(personId: _to!.id, carrier: carrier, note: _look!.label);
        Navigator.of(context).pop();
        say(
          context,
          'On the shelf. ${_to!.first} knows.',
          icon: Icons.inventory_2_rounded,
          paper: Paper.lilac,
        );
      },
      ready: (context) => Text(
        '${_to!.first} gets a message with four digits. Whoever reads them out here takes the parcel.',
        style: T.body.tint(context.hues.inkSoft),
      ),
      steps: [
        SlipStep(
          label: 'For',
          question: 'Whose name is on it?',
          value: _to?.name,
          auto: true,
          ask: (_) => PickPerson(
            hint: 'Name or room',
            from: [
              for (final p in campus.people.all)
                if (p.role != Role.guardian) p,
            ],
            picked: _to,
            onPick: (p) => setState(() => _to = p),
          ),
        ),
        SlipStep(
          label: 'Brought by',
          question: 'Who brought it?',
          value: carrier.isEmpty ? null : carrier,
          ask: (_) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ChoiceWrap(
                options: {for (final c in _carriers) c: c},
                isOn: (c) => c == carrier,
                onTap: (c) => setState(() => _carrier.text = c),
              ),
              const SizedBox(height: 14),
              CampusField(
                label: 'Someone else',
                controller: _carrier,
                hint: 'Name on the label',
                maxLength: 24,
                onChanged: (_) => setState(() {}),
              ),
            ],
          ),
        ),
        SlipStep(
          label: 'Looks like',
          question: 'What is it?',
          value: _look?.label,
          auto: true,
          ask: (_) => ChoiceWrap(
            options: {for (final l in BoxLook.values) l: l.label},
            icons: {for (final l in BoxLook.values) l: l.icon},
            isOn: (l) => l == _look,
            onTap: (l) => setState(() => _look = l),
          ),
        ),
      ],
    );
  }
}
