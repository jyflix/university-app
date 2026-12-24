import '../../../../core/core.dart';
import 'notice_sheet.dart';

/// Writes a notice and pins it up. Closes with the id of the new notice.
class NoticeForm extends StatefulWidget {
  const NoticeForm({super.key});

  @override
  State<NoticeForm> createState() => _NoticeFormState();
}

/// The usual people a notice is written for.
enum _For {
  everyone('Everyone', {}),
  students('Students', {Role.student}),
  homes('Students and guardians', {Role.student, Role.guardian}),
  staff('All staff', {Role.teacher, Role.warden, Role.cafeteria, Role.security, Role.admin, Role.admissions, Role.librarian, Role.transport, Role.accounts, Role.health, Role.facilities}),
  teachers('Teachers', {Role.teacher});

  const _For(this.label, this.roles);
  final String label;
  final Set<Role> roles;
}

class _NoticeFormState extends State<NoticeForm> {
  final _title = TextEditingController();
  final _body = TextEditingController();
  NoticeKind? _kind;
  _For? _to;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  static String? _text(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();

  @override
  Widget build(BuildContext context) {
    final me = context.me;
    return SlipForm(
      title: 'Pin a notice',
      paper: Paper.white,
      form: 'Notice',
      issuer: me.styled,
      send: 'Pin it up',
      onSend: (context) {
        final campus = context.campus;
        // The writer always sees their own notice.
        final roles = _to!.roles.isEmpty ? const <Role>{} : {..._to!.roles, me.role};
        final n = campus.board.post(title: _title.text.trim(), body: _body.text.trim(), byId: me.id, kind: _kind!, audience: roles);
        Navigator.of(context).pop(n.id);
      },
      ready: (context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Read it once more', style: T.title.size(23)),
        const SizedBox(height: 5),
        Text('It goes to the inbox of ${_to == _For.everyone ? 'everyone' : _to?.label.toLowerCase()} the moment it is up.', style: T.body.tint(context.hues.inkSoft)),
      ]),
      steps: [
        SlipStep(
          label: 'Title',
          question: 'What is it about?',
          hint: 'One line that says it all, like “No water from 11 to 1”.',
          value: _text(_title),
          ask: (_) => CampusField(label: 'Title', controller: _title, hint: 'What people need to know', maxLength: 60, onChanged: (_) => setState(() {})),
        ),
        SlipStep(
          label: 'Text',
          question: 'What should people know or do?',
          value: _text(_body),
          ask: (_) => CampusField(label: 'Text', controller: _body, hint: 'When, where, and what to do about it', lines: 3, maxLength: 320, onChanged: (_) => setState(() {})),
        ),
        SlipStep(
          label: 'Kind',
          half: true,
          question: 'What kind of notice is it?',
          value: _kind?.label,
          auto: true,
          ask: (_) => ChoiceWrap(
            options: {for (final k in NoticeKind.values) k: k.label},
            icons: {for (final k in NoticeKind.values) k: k.icon},
            isOn: (k) => k == _kind,
            onTap: (k) => setState(() => _kind = k),
          ),
        ),
        SlipStep(
          label: 'For',
          question: 'Who is it for?',
          value: _to?.label,
          auto: true,
          ask: (_) => ChoiceWrap(options: {for (final f in _For.values) f: f.label}, isOn: (f) => f == _to, onTap: (f) => setState(() => _to = f)),
        ),
      ],
    );
  }
}
