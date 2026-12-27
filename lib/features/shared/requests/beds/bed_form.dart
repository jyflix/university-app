import '../../../../core/core.dart';
import 'bed_page.dart';

/// Asks the warden for another room.
class BedForm extends StatefulWidget {
  const BedForm({super.key});

  @override
  State<BedForm> createState() => _BedFormState();
}

class _BedFormState extends State<BedForm> {
  final _why = TextEditingController();

  static const _usual = [
    'It is loud at night',
    'I sleep badly in the heat',
    'I want to live with a friend',
    'The two of us do not get on',
  ];

  @override
  void dispose() {
    _why.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final me = context.me, hostel = context.campus.hostel;
    final warden = context.campus.people.persona(Role.warden);
    final free = hostel.freeBeds.where((r) => r != me.room).length;
    final why = _why.text.trim();
    return SlipForm(
      title: 'Another room',
      paper: Paper.canary,
      form: 'Another room',
      issuer: University.hostel,
      to: warden,
      toDoes: 'finds a bed',
      send: 'Tear off and send',
      onSend: (context) {
        final b = hostel.askForBed(me.id, why: why);
        context.goOn(AppLink(LinkKind.bed, b.id), BedPage(b.id));
      },
      ready: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Ready to go', style: T.title.size(23)),
          const SizedBox(height: 5),
          Text(
            free == 0
                ? 'Every bed is taken right now. ${warden.first} keeps your slip.'
                : '${Fmt.plural(free, 'bed is', 'beds are')} free right now. ${warden.first} decides who gets it.',
            style: T.body.tint(context.hues.inkSoft),
          ),
        ],
      ),
      steps: [
        SlipStep(
          label: 'Why',
          question: 'Why would you like to move?',
          hint: 'Only ${warden.first} reads this.',
          value: why.isEmpty ? null : why,
          ask: (_) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ChoiceWrap(
                options: {for (final u in _usual) u: u},
                isOn: (u) => _why.text == u,
                onTap: (u) => setState(() => _why.text = u),
              ),
              const SizedBox(height: 14),
              CampusField(
                label: 'Or in your own words',
                controller: _why,
                hint: 'One line is enough',
                maxLength: 80,
                onChanged: (_) => setState(() {}),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
