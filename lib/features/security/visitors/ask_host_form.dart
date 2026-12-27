import '../../../core/core.dart';
import 'guest_page.dart';
import 'pick_person.dart';

/// The form for a guest whom nobody announced. The guard writes the pass, and
/// the host is asked whether they may come in.
class AskHostForm extends StatefulWidget {
  const AskHostForm({super.key});

  @override
  State<AskHostForm> createState() => _AskHostFormState();
}

class _AskHostFormState extends State<AskHostForm> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _plate = TextEditingController();
  Person? _host;
  String? _why;
  bool _walks = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _plate.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final campus = context.campus;
    final name = _name.text.trim(), plate = _plate.text.trim().toUpperCase();
    final digits = _phone.text.replaceAll(RegExp(r'\D'), '');
    final host = _host;
    return SlipForm(
      title: 'Not on the list',
      paper: Paper.lilac,
      form: 'Visitor pass',
      issuer: University.mainGate,
      to: host,
      toDoes: 'says yes or no',
      send: 'Tear off the pass',
      onSend: (context) {
        final v = campus.gate.invite(
          name: name,
          phone: _phone.text.trim(),
          purpose: _why!,
          hostId: host!.id,
          expectedAt: campus.clock.now,
          vehicle: plate.isEmpty ? null : plate,
          by: Cast.guard,
        );
        context.goOn(AppLink(LinkKind.visitor, v.id), GuestPage(v.id));
      },
      ready: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Ask before you open', style: T.title.size(23)),
          const SizedBox(height: 5),
          Text(
            '${host!.first} gets a message that ${name.split(' ').first} is here, and says yes or no. If nothing comes back, give them a call.',
            style: T.body.tint(context.hues.inkSoft),
          ),
          const SizedBox(height: 14),
          CampusButton(
            'Call ${host.first}',
            icon: Icons.call_rounded,
            tone: Tone.quiet,
            onTap: () => context.call(host),
          ),
        ],
      ),
      steps: [
        SlipStep(
          label: 'Visitor',
          question: 'Who is it?',
          hint: 'Copy the name from their ID.',
          value: name.length < 2 || digits.length < 10 ? null : '$name, ${_phone.text.trim()}',
          ask: (_) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CampusField(
                label: 'Name',
                controller: _name,
                hint: 'As on their ID',
                maxLength: 40,
                capitals: TextCapitalization.words,
                icon: Icons.person_rounded,
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 14),
              CampusField(
                label: 'Phone',
                controller: _phone,
                hint: 'Ten digits',
                keyboard: TextInputType.phone,
                icon: Icons.phone_rounded,
                maxLength: 16,
                onChanged: (_) => setState(() {}),
              ),
            ],
          ),
        ),
        SlipStep(
          label: 'Meeting',
          question: 'Who do they want to see?',
          value: host?.styled,
          auto: true,
          ask: (_) => PickPerson(
            hint: 'Name, room or office',
            from: [
              for (final p in campus.people.all)
                if (p.role != Role.guardian) p,
            ],
            picked: host,
            onPick: (p) => setState(() => _host = p),
          ),
        ),
        SlipStep(
          label: 'Here for',
          question: 'What for?',
          value: _why,
          auto: true,
          ask: (_) => ChoiceWrap(
            options: {
              for (final r in const [
                'Family visit',
                'Meeting',
                'Delivery',
                'Repair work',
                'Campus tour',
                'Taxi',
              ])
                r: r,
            },
            isOn: (r) => _why == r,
            onTap: (r) => setState(() => _why = r),
          ),
        ),
        SlipStep(
          label: 'Vehicle',
          question: 'By car?',
          value: plate.isNotEmpty ? plate : (_walks ? 'On foot' : null),
          optional: true,
          ask: (_) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CampusField(
                label: 'Number plate',
                controller: _plate,
                hint: 'KA 05 MJ 4410',
                maxLength: 14,
                capitals: TextCapitalization.characters,
                icon: Icons.directions_car_rounded,
                onChanged: (_) => setState(() => _walks = false),
              ),
              const SizedBox(height: 12),
              ChoiceWrap(
                options: const {true: 'On foot'},
                icons: const {true: Icons.directions_walk_rounded},
                isOn: (_) => _walks,
                onTap: (_) => setState(() {
                  _walks = true;
                  _plate.clear();
                }),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
