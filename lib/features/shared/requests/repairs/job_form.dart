import '../../../../core/core.dart';
import 'close_up.dart';
import 'job_page.dart';

/// Fills in the buff job card. Pointing at the broken part writes most of it.
class JobForm extends StatefulWidget {
  const JobForm({super.key, this.kind, this.title = '', this.place, this.after = JobPage.new});

  /// What is broken, when it was touched in the picture of the room. Null when
  /// the form has to ask.
  final JobKind? kind;

  /// What is wrong and where, when somebody has written it down before, such as
  /// a guard on a round.
  final String title;
  final String? place;

  /// What opens once the card is torn off.
  final Widget Function(String jobId) after;

  @override
  State<JobForm> createState() => _JobFormState();
}

class _JobFormState extends State<JobForm> {
  late JobKind? _kind = widget.kind;
  Fault? _fault;
  late final _title = TextEditingController(text: widget.title);
  final _more = TextEditingController();
  final _spot = TextEditingController();
  bool? _urgent;

  /// The building. It starts with the hostel for residents, who mostly mean
  /// their own room.
  late Place? _place = University.places
      .where(
        (p) => widget.place == null
            ? context.me.room != null && p.id == 'kaveri'
            : p.name == widget.place,
      )
      .firstOrNull;
  late bool _myRoom = context.me.room != null && widget.place == null;

  static const _notes = ['Knock first', 'I am in after 5 pm', 'The key is with the warden'];

  @override
  void dispose() {
    _title.dispose();
    _more.dispose();
    _spot.dispose();
    super.dispose();
  }

  void _pickFault(Fault f) => setState(() {
    _fault = f;
    _title.text = f.title;
  });

  String? get _what => _title.text.trim().isEmpty || _kind == null ? null : _title.text.trim();

  String? get _where {
    if (_myRoom) return 'Kaveri ${context.me.room}';
    if (_place == null) return null;
    final spot = _spot.text.trim();
    return spot.isEmpty ? _place!.name : '${_place!.name}, $spot';
  }

  @override
  Widget build(BuildContext context) {
    final campus = context.campus;
    final warden = campus.people.persona(Role.warden);
    final fixer = campus.people.persona(Role.facilities);
    return SlipForm(
      title: 'Ask for a repair',
      paper: Paper.buff,
      form: 'Job card',
      issuer: 'Facilities office',
      to: warden,
      toDoes: 'gives it to someone',
      send: 'Tear off and send',
      onSend: (context) {
        final job = campus.jobs.raise(
          kind: _kind!,
          title: _what!,
          detail: _more.text.trim(),
          place: _where!,
          placeId: _place!.id,
          by: context.me.id,
          urgent: _urgent!,
        );
        context.goOn(AppLink(LinkKind.job, job.id), widget.after(job.id));
      },
      ready: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Then it is out of your hands', style: T.title.size(23)),
          const SizedBox(height: 5),
          Text(
            '${warden.first} finds someone, usually ${fixer.first}. You get a message when it is fixed, and you say if it really is.',
            style: T.body.tint(context.hues.inkSoft),
          ),
        ],
      ),
      steps: [
        SlipStep(
          label: 'What is wrong',
          question: _kind == null ? 'What is broken?' : 'Which part?',
          hint: _kind == null ? null : 'Touch it, or write it in your own words.',
          value: _what,
          ask: (_) => _kind == null
              ? ThingGrid(onPick: (k) => setState(() => _kind = k))
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    PartPicker(kind: _kind!, fault: _fault, onPick: _pickFault),
                    const SizedBox(height: 14),
                    CampusField(
                      label: 'In your own words',
                      controller: _title,
                      hint: 'What does it do, or not do?',
                      maxLength: 48,
                      onChanged: (_) => setState(() => _fault = null),
                    ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: CampusButton(
                        'It is something else',
                        tone: Tone.ghost,
                        wide: false,
                        small: true,
                        icon: Icons.grid_view_rounded,
                        onTap: () => setState(() {
                          _kind = _fault = null;
                          _title.clear();
                        }),
                      ),
                    ),
                  ],
                ),
        ),
        SlipStep(label: 'Where', question: 'Where is it?', value: _where, ask: _askWhere),
        SlipStep(
          label: 'How soon',
          question: 'Can it wait?',
          hint: 'Urgent is for sparks, water on the floor, or a door that does not lock.',
          value: switch (_urgent) {
            null => null,
            true => 'Urgent',
            false => 'It can wait',
          },
          auto: true,
          ask: (_) => ChoiceWrap(
            options: const {false: 'It can wait', true: 'Urgent'},
            icons: const {false: Icons.schedule_rounded, true: Icons.priority_high_rounded},
            isOn: (u) => u == _urgent,
            onTap: (u) => setState(() => _urgent = u),
          ),
        ),
        SlipStep(
          label: 'Good to know',
          question: 'Anything ${fixer.first} should know?',
          value: _more.text.trim().isEmpty ? null : _more.text.trim(),
          optional: true,
          ask: (_) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CampusField(
                label: 'Note',
                controller: _more,
                hint: 'Since when, how often, how to get in',
                lines: 2,
                maxLength: 120,
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 10),
              ChoiceWrap(
                options: {for (final n in _notes) n: n},
                isOn: (n) => _more.text == n,
                onTap: (n) => setState(() => _more.text = n),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _askWhere(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      ChoiceWrap<Place?>(
        options: {
          if (context.me.room != null) null: 'My room',
          for (final p in University.places) p: p.name,
        },
        isOn: (p) => p == null ? _myRoom : !_myRoom && p == _place,
        onTap: (p) => setState(() {
          _myRoom = p == null;
          _place = p ?? University.place('kaveri');
        }),
      ),
      if (!_myRoom && _place != null) ...[
        const SizedBox(height: 14),
        CampusField(
          label: 'Which room or corner',
          controller: _spot,
          hint: 'Second floor, next to the stairs',
          maxLength: 40,
          onChanged: (_) => setState(() {}),
        ),
      ],
    ],
  );
}
