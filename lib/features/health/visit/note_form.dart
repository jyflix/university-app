import '../../../core/core.dart';
import '../medicines/medicine.dart';
import 'medicine_pick.dart';
import 'receivers.dart';
import 'rest_moons.dart';
import 'thermometer.dart';

/// The form for the medical note, a mint slip that the doctor fills in while the
/// patient is in the room.
class NoteForm extends StatefulWidget {
  const NoteForm(this.visit, {super.key});
  final Visit visit;

  @override
  State<NoteForm> createState() => _NoteFormState();
}

class _NoteFormState extends State<NoteForm> {
  static const _findings = [
    'Throat is red',
    'Chest is clear',
    'Mild food upset',
    'Lack of sleep',
    'Swollen, not broken',
    'Dust allergy',
    'Drink plenty of water',
    'Eat plain food',
    'Keep it still',
    'Come back in two days',
  ];

  late final Person _who = context.campus.people.byId(widget.visit.personId);
  double? _temperature;
  final _found = <String>[];
  final _words = TextEditingController();

  /// The medicines on the note, and when each is taken. The times are null for
  /// what is not swallowed.
  final _medicines = <String, Set<Daytime>?>{};
  int? _rest;

  @override
  void dispose() {
    _words.dispose();
    super.dispose();
  }

  /// The findings that were ticked and the doctor's own words, as sentences.
  String get _findingsLine {
    final own = _words.text.trim();
    return [
      for (final f in _found) '$f.',
      if (own.isNotEmpty) RegExp(r'[.?]$').hasMatch(own) ? own : '$own.',
    ].join(' ');
  }

  /// Every medicine by name, and how to take it:
  /// `morning and night, from the chemist`.
  Map<String, String> get _given {
    final shelf = context.campus.health.shelf;
    return {
      for (final MapEntry(key: name, value: times) in _medicines.entries)
        name: [
          if (times != null) doseLine(times),
          if (!shelf.containsKey(name)) 'from the chemist',
        ].join(', '),
    };
  }

  /// All medicines as sentences: `Paracetamol 500 morning and night.`
  String get _medicinesLine =>
      [for (final MapEntry(key: name, value: how) in _given.entries) '$name $how'.trim()]
          .map((s) => '$s.')
          .join(' ');

  @override
  Widget build(BuildContext context) {
    final rest = _rest;
    return SlipForm(
      title: '${_who.first}’s note',
      paper: Paper.mint,
      form: 'Medical note',
      issuer: '${University.clinic}, token ${widget.visit.token}',
      to: _who,
      toDoes: 'came in with: ${Fmt.inside(widget.visit.reason)}',
      send: 'Sign and tear off',
      // Nothing has to be opened afterwards: VisitPage sees that the visit is
      // done and shows the note.
      onSend: (context) => context.campus.health.finish(
        widget.visit.id,
        note: _findingsLine,
        medicines: _given,
        restDays: _rest!,
        temperature: _temperature,
      ),
      ready: (_) => _Ready(_who, rest ?? 0),
      steps: [
        SlipStep(
          label: 'Temperature',
          optional: true,
          question: 'How warm are they?',
          value: _temperature == null ? null : '${_temperature!.toStringAsFixed(1)} °C',
          ask: (_) =>
              Thermometer(value: _temperature, onChanged: (t) => setState(() => _temperature = t)),
        ),
        SlipStep(
          label: 'Found',
          question: 'What did you find?',
          value: _findingsLine.isEmpty ? null : _findingsLine,
          ask: (_) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ChoiceWrap<String>(
                options: {for (final f in _findings) f: f},
                isOn: _found.contains,
                onTap: (f) => setState(() => _found.contains(f) ? _found.remove(f) : _found.add(f)),
              ),
              const SizedBox(height: 16),
              CampusField(
                label: 'In your own words',
                controller: _words,
                hint: 'What it is, and what helps',
                lines: 2,
                maxLength: 140,
                onChanged: (_) => setState(() {}),
              ),
            ],
          ),
        ),
        SlipStep(
          label: 'Medicines',
          question: 'Any medicine?',
          optional: true,
          value: _medicines.isEmpty ? null : _medicinesLine,
          ask: (_) => MedicinePick(
            who: _who,
            picked: _medicines,
            onToggle: (m) => setState(
              () => _medicines.containsKey(m)
                  ? _medicines.remove(m)
                  : _medicines[m] = Medicine.of(m).dose,
            ),
            onDose: (m, times) => setState(() => _medicines[m] = times),
          ),
        ),
        SlipStep(
          label: 'Rest',
          question: 'Do they need rest?',
          value: rest == null ? null : (rest == 0 ? 'Not needed' : Fmt.plural(rest, 'day')),
          ask: (_) => RestMoons(
            days: rest,
            back: _who.section == null ? 'Back at work' : 'Back to class',
            onChanged: (d) => setState(() => _rest = d),
          ),
        ),
      ],
    );
  }
}

/// The last look before the note is sent: the signature, and everybody who will
/// get it.
class _Ready extends StatefulWidget {
  const _Ready(this.who, this.rest);
  final Person who;
  final int rest;

  @override
  State<_Ready> createState() => _ReadyState();
}

class _ReadyState extends State<_Ready> {
  bool _signed = false;

  @override
  void initState() {
    super.initState();
    afterFrame(this, () => setState(() => _signed = true));
  }

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final all = receiversOf(context.campus, widget.who, restDays: widget.rest);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Slip(
          paper: Paper.mint,
          padding: const EdgeInsets.fromLTRB(16, 8, 20, 10),
          lift: .5,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Signature(context.me.name, signed: _signed),
              Text(context.me.styled, style: T.tiny.tint(Hues.slipInkSoft)),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Text(
          all.length == 1
              ? 'Only ${widget.who.first} gets this'
              : '${Fmt.plural(all.length, 'person', 'people')} get this',
          style: T.title.size(23),
        ),
        const SizedBox(height: 4),
        for (final (i, r) in all.indexed)
          CampusRow(
            title: r.who.styled,
            sub: '${r.why[0].toUpperCase()}${r.why.substring(1)}',
            leading: FaceAvatar.of(r.who, size: 40),
            pad: 9,
            rule: i < all.length - 1,
          ),
        if (widget.rest > 0 && widget.who.room == null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              '${widget.who.first} lives at home, so the warden is not told.',
              style: T.small.tint(h.inkSoft),
            ),
          ),
      ],
    );
  }
}
