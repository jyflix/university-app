import 'package:flutter/foundation.dart';

import '../../../../core/core.dart';
import 'bouquet.dart';
import 'notice_sheet.dart';

/// Opens the notice pad, and the notice once it is up.
Future<void> pinNotice(BuildContext sheet) async {
  final page = Navigator.of(sheet).context;
  final id = await sheet.pushPaper<String>(const NoticeForm(), paper: Paper.white);
  if (id != null && page.mounted) page.openLink(AppLink(LinkKind.notice, id));
}

/// Writes a notice and pins it up. The registrar picks its readers role by
/// role, by their flowers. Closes with the id of the new notice.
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
  staff('All staff', {
    Role.teacher,
    Role.warden,
    Role.cafeteria,
    Role.security,
    Role.admin,
    Role.admissions,
    Role.librarian,
    Role.transport,
    Role.accounts,
    Role.health,
    Role.facilities,
  }),
  teachers('Teachers', {Role.teacher});

  const _For(this.label, this.roles);
  final String label;
  final Set<Role> roles;
}

class _NoticeFormState extends State<NoticeForm> {
  final _title = TextEditingController();
  final _body = TextEditingController();
  NoticeKind? _kind;

  /// Empty for everyone, null while nobody is picked.
  Set<Role>? _to;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  static String? _text(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();

  String? get _for => switch (_to) {
    null => null,
    final to when _For.values.any((f) => setEquals(f.roles, to)) =>
      _For.values.firstWhere((f) => setEquals(f.roles, to)).label,
    final to when to.length < 3 => Fmt.list([
      for (final (i, r) in to.indexed) i == 0 ? groupOf(r) : Fmt.inside(groupOf(r)),
    ]),
    final to => '${to.length} roles',
  };

  @override
  Widget build(BuildContext context) {
    final me = context.me, office = me.role == Role.admin;
    final readers = context.campus.people.all
        .where(
          (p) =>
              p.active &&
              p.id != me.id &&
              ((_to?.isEmpty ?? false) || (_to?.contains(p.role) ?? false)),
        )
        .length;
    return SlipForm(
      title: 'Pin a notice',
      paper: Paper.white,
      form: 'Notice',
      issuer: office ? 'Office of the Registrar' : me.styled,
      send: 'Pin it up',
      onSend: (context) {
        final campus = context.campus;
        // The writer always sees their own notice.
        final roles = _to!.isEmpty ? const <Role>{} : {..._to!, me.role};
        final n = campus.board.post(
          title: _title.text.trim(),
          body: _body.text.trim(),
          byId: me.id,
          kind: _kind!,
          audience: roles,
          pinned: office && _kind == NoticeKind.urgent,
        );
        Navigator.of(context).pop(n.id);
      },
      ready: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Read it once more', style: T.title.size(23)),
          const SizedBox(height: 5),
          Text(
            '${Fmt.plural(readers, 'person', 'people')} can read it the moment it is up.',
            style: T.body.tint(context.hues.inkSoft),
          ),
        ],
      ),
      steps: [
        SlipStep(
          label: 'Title',
          question: 'What is it about?',
          hint: 'One line that says it all, like “No water from 11 to 1”.',
          value: _text(_title),
          ask: (_) => CampusField(
            label: 'Title',
            controller: _title,
            hint: 'What people need to know',
            maxLength: 60,
            onChanged: (_) => setState(() {}),
          ),
        ),
        SlipStep(
          label: 'Text',
          question: 'What should people know or do?',
          value: _text(_body),
          ask: (_) => CampusField(
            label: 'Text',
            controller: _body,
            hint: 'When, where, and what to do about it',
            lines: 3,
            maxLength: 320,
            onChanged: (_) => setState(() {}),
          ),
        ),
        SlipStep(
          label: 'Kind',
          half: true,
          question: 'What kind of notice is it?',
          hint: office ? 'An urgent one stays pinned to the top.' : null,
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
          half: true,
          question: 'Who is it for?',
          hint: office ? 'Pick as many flowers as you like.' : null,
          value: _for,
          auto: !office,
          ask: (_) => office
              ? Bouquet(picked: _to, onPick: (to) => setState(() => _to = to))
              : ChoiceWrap(
                  options: {for (final f in _For.values) f: f.label},
                  isOn: (f) => _to != null && setEquals(f.roles, _to),
                  onTap: (f) => setState(() => _to = f.roles),
                ),
        ),
      ],
    );
  }
}
