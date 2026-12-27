import '../../../../core/core.dart';
import 'body_map.dart';
import 'clinic_page.dart';

/// Books a visit to Neem House. You point at what hurts.
class VisitForm extends StatefulWidget {
  const VisitForm({super.key});

  @override
  State<VisitForm> createState() => _VisitFormState();
}

class _VisitFormState extends State<VisitForm> {
  final _reason = TextEditingController();
  Ache? _ache;

  /// Whether the visit is tomorrow. True from the start when today has no free
  /// time left.
  late bool _tomorrow = _slots(false).isEmpty;
  ({DateTime at, bool now})? _when;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  /// Every half hour that is still free on that day.
  List<DateTime> _slots(bool tomorrow) {
    final now = context.campus.clock.now;
    final visits = context.campus.health.visits;
    return [
      for (var m = 9 * 60; m < 18 * 60; m += 30)
        if (dayPlus(now, tomorrow ? 1 : 0, m) case final at
            when at.isAfter(now.add(const Duration(minutes: 10))) &&
                !visits.any((v) => v.at == at && v.status == VisitStatus.booked))
          at,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final campus = context.campus;
    final me = context.me;
    final now = campus.clock.now;
    final doctor = campus.people.persona(Role.health);
    final text = _reason.text.trim();
    final slots = _slots(_tomorrow);
    return SlipForm(
      title: 'See the doctor',
      paper: Paper.mint,
      form: 'Visit',
      issuer: University.clinic,
      to: doctor,
      toDoes: 'reads it before you come',
      send: 'Tear off and book',
      onSend: (context) {
        final visit = campus.health.book(personId: me.id, reason: text, at: _when!.at);
        context.goOn(AppLink(LinkKind.visit, visit.id), ClinicPage(id: visit.id));
      },
      ready: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _when!.now ? 'Then walk over' : 'Then come at ${Fmt.time(_when!.at)}',
            style: T.title.size(23),
          ),
          const SizedBox(height: 5),
          Text(
            'You get a token. Sit down on the bench and say that you are here.${me.allergies.isEmpty ? '' : ' ${doctor.styled} knows that you are allergic to ${me.allergies.join(' and ').toLowerCase()}.'}',
            style: T.body.tint(context.hues.inkSoft),
          ),
        ],
      ),
      steps: [
        SlipStep(
          label: 'What is wrong',
          question: 'Where does it hurt?',
          hint: 'Point at it, or write it down.',
          value: text.isEmpty ? null : text,
          ask: (_) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              BodyMap(
                face: me.face,
                ache: _ache,
                onPick: (a) => setState(() {
                  _ache = a;
                  _reason.text = a.reason;
                }),
              ),
              const SizedBox(height: 14),
              CampusField(
                label: 'In your own words',
                controller: _reason,
                hint: 'Since when, and what makes it worse',
                maxLength: 70,
                onChanged: (_) => setState(() => _ache = null),
              ),
            ],
          ),
        ),
        SlipStep(
          label: 'When',
          question: 'When do you come?',
          hint: '${University.clinic} is open all night. Booked times start at 9:00 am.',
          value: switch (_when) {
            null => null,
            (:final now, at: _) when now => 'Now',
            (:final at, now: _) => Fmt.dayTime(at, now),
          },
          ask: (_) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CampusButton(
                'I am coming now',
                icon: Icons.directions_walk_rounded,
                tone: _when?.now ?? false ? Tone.bloom : Tone.quiet,
                onTap: () => setState(() => _when = (at: now, now: true)),
              ),
              const SizedBox(height: 18),
              Text('Or book a time', style: T.lead),
              const SizedBox(height: 10),
              ChoiceBar(
                options: const {false: 'Today', true: 'Tomorrow'},
                value: _tomorrow,
                onChanged: (v) => setState(() => _tomorrow = v),
              ),
              const SizedBox(height: 14),
              if (slots.isEmpty)
                Text(
                  'No more times today. Come now, or pick one tomorrow.',
                  style: T.body.tint(context.hues.inkSoft),
                )
              else
                ChoiceWrap<DateTime>(
                  options: {for (final s in slots) s: Fmt.time(s)},
                  isOn: (s) => _when != null && !_when!.now && _when!.at == s,
                  onTap: (s) => setState(() => _when = (at: s, now: false)),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
