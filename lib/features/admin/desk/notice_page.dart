import '../../../core/core.dart';
import '../people/names.dart';

/// Opens the notice pad, and the board once the notice is up.
Future<void> writeNotice(BuildContext sheet) async {
  final page = Navigator.of(sheet).context;
  final id = await sheet.pushPaper<String>(const NoticePage(), paper: Paper.white);
  if (id != null && page.mounted) page.openLink(AppLink(LinkKind.notice, id));
}

/// A notice from the registrar for exactly the roles that need it. Every role
/// is picked by its flower.
class NoticePage extends StatefulWidget {
  const NoticePage({super.key});

  @override
  State<NoticePage> createState() => _NoticePageState();
}

class _NoticePageState extends State<NoticePage> {
  final _title = TextEditingController();
  final _body = TextEditingController();
  final _roles = <Role>{};
  NoticeKind? _kind;
  bool _everyone = false;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  static String? _text(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();

  int _reach(PeopleStore people) => people.all.where((p) => p.active && (_everyone || _roles.contains(p.role))).length;

  String? get _for => _everyone
      ? 'Everyone'
      : _roles.isEmpty
          ? null
          : _roles.length < 3
              ? _roles.map(groupOf).join(' and ')
              : '${_roles.length} roles';

  @override
  Widget build(BuildContext context) => SlipForm(
        title: 'Pin a notice',
        paper: Paper.white,
        form: 'Notice',
        issuer: 'Office of the Registrar',
        send: 'Pin it up',
        onSend: (context) {
          final me = context.me;
          final n = context.campus.board.post(
            title: _title.text.trim(),
            body: _body.text.trim(),
            byId: me.id,
            kind: _kind!,
            // Whoever writes a notice sees it too.
            audience: _everyone ? const {} : {..._roles, me.role},
            pinned: _kind == NoticeKind.urgent,
          );
          Navigator.of(context).pop(n.id);
        },
        ready: (context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Read it once more', style: T.title.size(23)),
          const SizedBox(height: 5),
          Text('${Fmt.plural(_reach(context.campus.people), 'person', 'people')} can read it the moment it is up.', style: T.body.tint(context.hues.inkSoft)),
        ]),
        steps: [
          SlipStep(
            label: 'Title',
            question: 'What is it about?',
            hint: 'One line that says it all.',
            value: _text(_title),
            ask: (_) => CampusField(label: 'Title', controller: _title, hint: 'The office closes at 1 on Friday', maxLength: 60, onChanged: (_) => setState(() {})),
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
            hint: 'An urgent one stays pinned to the top.',
            value: _kind?.label,
            auto: true,
            ask: (_) => ChoiceWrap(options: {for (final k in NoticeKind.values) k: k.label}, isOn: (k) => k == _kind, onTap: (k) => setState(() => _kind = k)),
          ),
          SlipStep(
            label: 'For',
            half: true,
            question: 'Who is it for?',
            hint: 'Pick as many flowers as you like.',
            value: _for,
            ask: (_) => _Bouquet(
              everyone: _everyone,
              roles: _roles,
              onEveryone: () => setState(() {
                _everyone = !_everyone;
                _roles.clear();
              }),
              onRole: (r) => setState(() {
                _everyone = false;
                _roles.contains(r) ? _roles.remove(r) : _roles.add(r);
              }),
            ),
          ),
        ],
      );
}

/// All roles as flowers. The chosen ones are open, the others are buds.
class _Bouquet extends StatelessWidget {
  const _Bouquet({required this.everyone, required this.roles, required this.onEveryone, required this.onRole});
  final bool everyone;
  final Set<Role> roles;
  final VoidCallback onEveryone;
  final ValueChanged<Role> onRole;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    bool on(Role r) => everyone || roles.contains(r);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Align(alignment: Alignment.centerLeft, child: ChoicePill('Everyone', on: everyone, onTap: onEveryone, icon: Icons.groups_rounded)),
      const SizedBox(height: 12),
      LayoutBuilder(builder: (context, box) {
        final across = MediaQuery.textScalerOf(context).scale(1) > 1.15 ? 3 : 4;
        return Wrap(children: [
          for (final r in Role.values)
            if (r != Role.admin)
              SizedBox(
                width: box.maxWidth / across,
                child: Press(
                  selected: on(r),
                  label: r.label,
                  onTap: () {
                    Buzz.tick(context);
                    onRole(r);
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    child: Column(children: [
                      TweenAnimationBuilder<double>(
                        tween: Tween(end: on(r) ? 1 : .3),
                        duration: context.motion(Moves.settle),
                        curve: Moves.spring,
                        builder: (context, open, _) => DecoratedBox(
                          // On a leaf, so that the white ones show on white paper too.
                          decoration: BoxDecoration(shape: BoxShape.circle, color: h.dark ? const Color(0xFF23614C) : const Color(0xFF3F9A5B), border: Border.all(color: on(r) ? h.bloomText : h.ground, width: 3)),
                          child: Padding(padding: const EdgeInsets.all(9), child: Blossom(RoleLook.of(r).flower, size: 40, open: open.clamp(0, 1))),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(groupOf(r), maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: T.tiny.weight(on(r) ? 720 : 520).tint(on(r) ? h.ink : h.inkSoft)),
                    ]),
                  ),
                ),
              ),
        ]);
      }),
    ]);
  }
}
