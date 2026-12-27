import '../../../core/core.dart';
import '../people/sections.dart';

/// Writes a word to one class and opens the notice once it is out.
Future<void> openClassWord(BuildContext from, String section) async {
  final id = await from.pushPaper<String>(ClassWordForm(section), paper: Paper.white);
  if (id != null && from.mounted) from.openLink(AppLink(LinkKind.notice, id));
}

/// A word from a teacher to everyone in one class, and to their guardians if
/// they should know. Closes with the id of the notice.
class ClassWordForm extends StatefulWidget {
  const ClassWordForm(this.section, {super.key});
  final String section;

  @override
  State<ClassWordForm> createState() => _ClassWordFormState();
}

/// Things a teacher has to say most weeks.
const _usual = {
  'Bring your laptops tomorrow':
      'We build it together in the second half. Share with a neighbour if you have none.',
  'Read two pages before we meet':
      'Only the first section of the next chapter. It takes ten minutes and saves us twenty.',
  'I am ten minutes late':
      'Start with the last question of the sheet. Compare with whoever sits next to you.',
  'Questions before the test':
      'Write to me until Friday evening. I go through all of them in class.',
};

class _ClassWordFormState extends State<ClassWordForm> {
  late String _section = widget.section;
  final _title = TextEditingController();
  final _body = TextEditingController();
  Set<Role>? _to;

  static const _class = {Role.student}, _both = {Role.student, Role.guardian};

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
  Widget build(BuildContext context) {
    final me = context.me;
    final sections = taughtBy(context.campus.timetable, me.id).keys;
    final people = context.campus.people.section(_section).length;
    return SlipForm(
      title: 'A word to $_section',
      paper: Paper.white,
      form: 'Notice',
      issuer: me.styled,
      send: 'Tell $_section',
      onSend: (context) {
        final n = context.campus.board.post(
          title: _title.text.trim(),
          body: _body.text.trim(),
          byId: me.id,
          kind: NoticeKind.classes,
          section: _section,
          audience: {..._to!, Role.teacher},
        );
        Navigator.of(context).pop(n.id);
      },
      ready: (context) => Text(
        'It lands in the inboxes of all $people${_to == _both ? ' and of their guardians' : ''}. Other classes do not see it.',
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
                hint: 'What the class needs to know',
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
            hint: 'What, until when, and where',
            lines: 3,
            maxLength: 320,
            onChanged: (_) => setState(() {}),
          ),
        ),
        SlipStep(
          label: 'For',
          question: 'Who should read it?',
          auto: true,
          value: _to == null ? null : '$_section${_to == _both ? ' and guardians' : ''}',
          ask: (_) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ChoiceBar(
                options: {for (final s in sections) s: s},
                value: _section,
                onChanged: (s) => setState(() => _section = s),
              ),
              const SizedBox(height: 14),
              ChoiceWrap(
                options: const {_class: 'The class', _both: 'The class and their guardians'},
                isOn: (v) => _to == v,
                onTap: (v) => setState(() => _to = v),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
