import '../../../core/core.dart';

/// The form for a notice to everyone in the house, or to one floor of it.
/// Students, their guardians, the gate and the warden can read it. Closes with
/// true once it is sent.
class WordForm extends StatefulWidget {
  const WordForm({super.key});

  @override
  State<WordForm> createState() => _WordFormState();
}

/// Notices a warden often has to write, title and text, to fill in the form
/// with one touch.
const _usual = {
  'No water from 11 to 1':
      'The tank on the roof is being cleaned. Fill a bucket before you go to class.',
  'Quiet hours from tonight': 'Tests are close. Doors closed and music in headphones after 10 pm.',
  'Roll call is early today': 'Be in your room by 8:30 pm. It will be quick.',
  'House meeting on the lawn': 'Tonight after dinner. Bring what bothers you about the house.',
};

class _WordFormState extends State<WordForm> {
  final _title = TextEditingController();
  final _body = TextEditingController();
  Set<Role>? _to;

  /// The floor it is for. 0 is the whole house, null that nothing was chosen
  /// yet.
  int? _floor;

  static const _both = {Role.student, Role.guardian}, _house = {Role.student};

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  static String? _text(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();

  void _take(String title) => setState(() {
    _title.text = title;
    _body.text = _usual[title]!;
  });

  @override
  Widget build(BuildContext context) => SlipForm(
    title: 'A word to the house',
    paper: Paper.white,
    form: 'Notice',
    issuer: '${University.hostel}, ${context.me.styled}',
    send: (_floor ?? 0) == 0
        ? 'Tell the house'
        : 'Tell the ${Fmt.inside(HostelStore.floorName(_floor!))}',
    onSend: (context) {
      context.campus.board.post(
        title: _title.text.trim(),
        body: _body.text.trim(),
        byId: context.me.id,
        kind: NoticeKind.hostel,
        floor: _floor == 0 ? null : _floor,
        audience: {..._to!, Role.warden, Role.security},
      );
      Navigator.of(context).pop(true);
    },
    ready: (context) => Text(
      _floor == 0
          ? 'It lands in every inbox at once and on the board by the door.'
          : 'It lands in the inboxes of that floor. The others do not see it.',
      style: T.body.size(16.5).tint(context.hues.inkSoft),
    ),
    steps: [
      SlipStep(
        label: 'In one line',
        question: 'What is it about?',
        hint: 'Take one of these and change it, or write your own.',
        value: _text(_title),
        ask: (_) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ChoiceWrap(
              options: {for (final t in _usual.keys) t: t},
              isOn: (t) => _title.text == t,
              onTap: _take,
            ),
            const SizedBox(height: 16),
            CampusField(
              label: 'Title',
              controller: _title,
              hint: 'What the house needs to know',
              maxLength: 60,
              onChanged: (_) => setState(() {}),
            ),
          ],
        ),
      ),
      SlipStep(
        label: 'The rest',
        question: 'What should they do about it?',
        value: _text(_body),
        ask: (_) => CampusField(
          label: 'Text',
          controller: _body,
          hint: 'When, where, and for how long',
          lines: 3,
          maxLength: 320,
          onChanged: (_) => setState(() {}),
        ),
      ),
      SlipStep(
        label: 'Where',
        question: 'Whom does it concern?',
        auto: true,
        value: switch (_floor) {
          null => null,
          0 => 'The whole house',
          final f => HostelStore.floorName(f),
        },
        ask: (_) => ChoiceWrap(
          options: {
            0: 'The whole house',
            for (var f = 1; f <= HostelStore.floors; f++) f: HostelStore.floorName(f),
          },
          isOn: (f) => f == _floor,
          onTap: (f) => setState(() => _floor = f),
        ),
      ),
      SlipStep(
        label: 'For',
        question: 'Who should read it?',
        auto: true,
        value: _to == null ? null : (_to == _both ? 'Students and guardians' : 'Students'),
        ask: (_) => ChoiceWrap(
          options: const {_both: 'Students and guardians', _house: 'Students only'},
          isOn: (v) => _to == v,
          onTap: (v) => setState(() => _to = v),
        ),
      ),
    ],
  );
}
