import '../../../../core/core.dart';
import 'visitor_page.dart';

/// Writes a visitor pass. A guardian writes one for themselves.
class VisitorForm extends StatefulWidget {
  const VisitorForm({super.key});

  @override
  State<VisitorForm> createState() => _VisitorFormState();
}

class _VisitorFormState extends State<VisitorForm> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _why = TextEditingController();
  final _plate = TextEditingController();
  late DateTime _day = _firstDay();
  DateTime? _at;

  /// Whether the visitor comes on foot, so that there is no number plate to ask
  /// for.
  bool _walks = false;

  @override
  void dispose() {
    for (final c in [_name, _phone, _why, _plate]) {
      c.dispose();
    }
    super.dispose();
  }

  /// Today, unless it is too late for a visit.
  DateTime _firstDay() {
    final today = dateOnly(context.campus.clock.now);
    return _timesOn(today).isEmpty ? DateTime(today.year, today.month, today.day + 1) : today;
  }

  /// The times to choose from on [day]: every hour from eight in the morning
  /// until curfew. Today the first two are about half an hour and an hour from
  /// now.
  List<DateTime> _timesOn(DateTime day) {
    final now = context.campus.clock.now;
    final from = DateTime(day.year, day.month, day.day, 8),
        until = DateTime(day.year, day.month, day.day, University.curfewHour);
    return [
      for (final m in const [30, 60])
        if (now.add(Duration(minutes: m - now.minute % 5)) case final t
            when !t.isBefore(from) && t.isBefore(until))
          t,
      for (var t = from; t.isBefore(until); t = t.add(const Duration(hours: 1)))
        if (t.isAfter(now.add(const Duration(minutes: 70)))) t,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final campus = context.campus;
    final me = context.me;
    final now = campus.clock.now;
    final ward = campus.people.find(me.wardId);
    final digits = _phone.text.replaceAll(RegExp(r'\D'), '');
    final name = _name.text.trim(),
        why = _why.text.trim(),
        plate = _plate.text.trim().toUpperCase();
    final times = _timesOn(_day);
    final reasons = ward != null
        ? [
            'Coming to see ${ward.first}',
            'Bringing something',
            'Taking ${ward.first} home',
            'Meeting a teacher',
          ]
        : (me.role == Role.student
              ? const ['Family visit', 'Friend', 'Bringing something', 'Project work']
              : const ['Meeting', 'Guest lecture', 'Interview', 'Delivery']);
    final guest = ward != null ? 'You' : (name.isEmpty ? 'Your guest' : name.split(' ').first);
    return SlipForm(
      title: ward != null ? 'Visit ${ward.first}' : 'Expect a visitor',
      paper: Paper.lilac,
      form: 'Visitor pass',
      issuer: University.mainGate,
      to: campus.people.persona(Role.security),
      toDoes: 'opens the gate',
      send: 'Tear off the pass',
      onSend: (context) {
        final v = campus.gate.invite(
          name: ward != null ? me.name : name,
          phone: ward != null ? me.phone : _phone.text.trim(),
          purpose: why,
          hostId: ward?.id ?? me.id,
          expectedAt: _at!,
          vehicle: plate.isEmpty ? null : plate,
          by: me.id,
        );
        context.goOn(AppLink(LinkKind.visitor, v.id), VisitorPage(id: v.id));
      },
      ready: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(ward != null ? 'Then you have a pass' : 'Then send it on', style: T.title.size(23)),
          const SizedBox(height: 5),
          Text(
            ward != null
                ? 'The gate knows that you are coming, and ${ward.first} gets a message. Show the code when you arrive.'
                : 'The pass has a code. $guest shows it at the gate and walks in without a call to you.',
            style: T.body.tint(context.hues.inkSoft),
          ),
        ],
      ),
      steps: [
        if (ward == null)
          SlipStep(
            label: 'Visitor',
            question: 'Who is coming?',
            hint: 'The gate calls this number if they do not turn up.',
            value: name.length < 2 || digits.length < 10
                ? null
                : '$name, ${_phone.text.trim().replaceAll(' ', '\u00A0')}',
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
          label: 'Here for',
          question: ward != null ? 'What brings you?' : 'What for?',
          value: why.isEmpty ? null : why,
          ask: (_) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ChoiceWrap(
                options: {for (final r in reasons) r: r},
                isOn: (r) => _why.text == r,
                onTap: (r) => setState(() => _why.text = r),
              ),
              const SizedBox(height: 14),
              CampusField(
                label: 'Or in your own words',
                controller: _why,
                hint: 'A birthday lunch',
                maxLength: 40,
                onChanged: (_) => setState(() {}),
              ),
            ],
          ),
        ),
        SlipStep(
          label: 'Expected',
          question: 'When?',
          value: _at == null ? null : Fmt.dayTime(_at!, now),
          ask: (_) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ChoiceWrap<DateTime>(
                options: {
                  for (var i = 0; i < 5; i++)
                    if (DateTime(now.year, now.month, now.day + i) case final d) d: Fmt.day(d, now),
                },
                isOn: (d) => d == _day,
                onTap: (d) => setState(() {
                  _day = d;
                  _at = null;
                }),
              ),
              const SizedBox(height: 18),
              if (times.isEmpty)
                Text(
                  'The gate takes no visitors this late. Pick another day.',
                  style: T.body.tint(context.hues.inkSoft),
                )
              else
                ChoiceWrap<DateTime>(
                  options: {
                    for (final t in times)
                      t: t.difference(now).inMinutes <= 60 && sameDay(t, now)
                          ? 'In ${t.difference(now).inMinutes > 40 ? 'an hour' : 'half an hour'}'
                          : Fmt.time(t),
                  },
                  isOn: (t) => t == _at,
                  onTap: (t) => setState(() => _at = t),
                ),
            ],
          ),
        ),
        SlipStep(
          label: 'Vehicle',
          question: ward != null ? 'Do you come by car?' : 'By car?',
          hint: 'With the number plate, the barrier goes up right away.',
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
