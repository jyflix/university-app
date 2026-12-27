import '../../../core/core.dart';
import '../../shared/applicants/plant_look.dart';
import '../file/file_page.dart';
import 'counter_page.dart';
import 'hall.dart';

/// The form for somebody new who asks about a place. Once it is sent, they have
/// a buff file in the drawer and a seed in the greenhouse.
class EnquiryForm extends StatefulWidget {
  const EnquiryForm({super.key});

  @override
  State<EnquiryForm> createState() => _EnquiryFormState();
}

class _EnquiryFormState extends State<EnquiryForm> {
  final _name = TextEditingController();
  final _city = TextEditingController();
  final _phone = TextEditingController();
  final _score = TextEditingController();
  String? _programme;
  String? _source;

  static const _sources = ['Website', 'School visit', 'Phone call', 'Friend', 'Education fair'];

  @override
  void dispose() {
    _name.dispose();
    _city.dispose();
    _phone.dispose();
    _score.dispose();
    super.dispose();
  }

  static String? _text(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();

  /// Marks out of a hundred, or null for anything else.
  int? get _marks => switch (int.tryParse(_score.text.trim())) {
    final m? when m > 0 && m <= 100 => m,
    _ => null,
  };

  String get _first => (_tidy(_name) ?? 'them').split(' ').first;

  /// The text with a capital at the start of every word, however quickly it was
  /// typed, or null when it is empty.
  static String? _tidy(TextEditingController c) => switch (_text(c)) {
    final text? => [
      for (final w in text.split(RegExp(r'\s+'))) w[0].toUpperCase() + w.substring(1),
    ].join(' '),
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    final store = context.campus.admissions;
    return SlipForm(
      title: 'New enquiry',
      paper: Paper.buff,
      form: 'Enquiry',
      issuer: 'Admissions, Clock Tower',
      send: 'Plant the seed',
      onSend: (context) {
        // When the person at the counter came for this, the file gets their face
        // and the counter is free again.
        final asked = store.errand == Errand.enquiry.label;
        final a = store.enquire(
          name: _tidy(_name)!,
          programmeId: _programme!,
          city: _tidy(_city)!,
          phone: _phone.text.trim(),
          source: _source!,
          score: _marks ?? 0,
          face: asked ? faceOf(store.serving) : null,
        );
        if (asked) store.counterFree();
        context.goOn(AppLink(LinkKind.applicant, a.id), FilePage(a.id, fresh: true));
      },
      ready: (context) => Row(
        children: [
          Icon(
            Icons.local_florist_rounded,
            size: 34,
            color: _programme == null ? null : Species.of(_programme!).color,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('A seed for $_first', style: T.title.size(23)),
                const SizedBox(height: 4),
                Text(
                  'It gets its own pot in the greenhouse, and a file in the drawer.',
                  style: T.body.tint(context.hues.inkSoft),
                ),
              ],
            ),
          ),
        ],
      ),
      steps: [
        SlipStep(
          label: 'Name',
          question: 'Who is asking?',
          value: _tidy(_name),
          ask: (_) => CampusField(
            label: 'Name',
            controller: _name,
            capitals: TextCapitalization.words,
            hint: 'First and last name',
            maxLength: 40,
            onChanged: (_) => setState(() {}),
          ),
        ),
        SlipStep(
          label: 'Programme',
          question: 'What would they like to study?',
          value: _programme == null ? null : store.programme(_programme!).name,
          auto: true,
          ask: (context) => Column(
            children: [
              for (final (i, p) in AdmissionStore.programmes.indexed)
                CampusRow(
                  leading: Icon(Icons.local_florist_rounded, color: Species.of(p.id).color),
                  title: p.name,
                  sub: store.left(p.id) > 0
                      ? '${Fmt.plural(store.left(p.id), 'seat')} left'
                      : 'Full this year',
                  trailing: p.id == _programme
                      ? Icon(Icons.check_circle_rounded, color: context.hues.bloomText)
                      : null,
                  rule: i < AdmissionStore.programmes.length - 1,
                  onTap: () => setState(() => _programme = p.id),
                ),
            ],
          ),
        ),
        SlipStep(
          label: 'From',
          half: true,
          question: 'Where do they live?',
          value: _tidy(_city),
          ask: (_) => CampusField(
            label: 'Town or city',
            controller: _city,
            capitals: TextCapitalization.words,
            hint: 'Shillong',
            maxLength: 30,
            onChanged: (_) => setState(() {}),
          ),
        ),
        SlipStep(
          label: 'Phone',
          question: 'How can we reach them?',
          value: _text(_phone),
          ask: (_) => CampusField(
            label: 'Phone',
            controller: _phone,
            hint: '12200 55510',
            keyboard: TextInputType.phone,
            maxLength: 16,
            onChanged: (_) => setState(() {}),
          ),
        ),
        SlipStep(
          label: 'Found us through',
          half: true,
          question: 'How did they find us?',
          value: _source,
          auto: true,
          ask: (_) => ChoiceWrap(
            options: {for (final s in _sources) s: s},
            isOn: (s) => s == _source,
            onTap: (s) => setState(() => _source = s),
          ),
        ),
        SlipStep(
          label: 'Entrance score',
          question: 'Do they have a score yet?',
          hint: 'Out of 100. Leave it empty if the exam is still ahead.',
          value: _marks == null ? null : '$_marks of 100',
          optional: true,
          ask: (_) => CampusField(
            label: 'Score',
            controller: _score,
            hint: '82',
            keyboard: TextInputType.number,
            maxLength: 3,
            onChanged: (_) => setState(() {}),
          ),
        ),
      ],
    );
  }
}
