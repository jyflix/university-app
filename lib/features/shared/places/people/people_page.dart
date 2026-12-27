import '../../../../core/core.dart';
import 'person_sheet.dart';

/// The list of everybody on campus whom the person signed in may look up.
class PeoplePage extends StatefulWidget {
  const PeoplePage({super.key, this.query = ''});

  /// What the search field holds at first.
  final String query;

  @override
  State<PeoplePage> createState() => _PeoplePageState();
}

class _PeoplePageState extends State<PeoplePage> {
  late final _field = TextEditingController(text: widget.query);
  Role? _role;

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<PeopleStore>();
    final me = context.me;
    final open = [
      for (final p in store.all)
        if (mayFind(me, p)) p,
    ];
    final roles = [
      for (final r in Role.values)
        if (open.any((p) => p.role == r)) r,
    ];
    final q = _field.text;
    final found =
        [
          for (final p in open)
            if ((_role == null || p.role == _role) && p.answersTo(q)) p,
        ]..sort(
          (a, b) => (a.role == Role.student) != (b.role == Role.student)
              ? (a.role == Role.student ? 1 : -1)
              : a.name.compareTo(b.name),
        );
    return CampusPage(
      title: 'People',
      children: [
        const SizedBox(height: 4),
        SearchField(
          hint: 'Name, section or job',
          controller: _field,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        ChoiceWrap<Role?>(
          scroll: true,
          options: {
            null: 'Everyone',
            for (final r in roles) r: r == Role.health ? 'Health' : r.label,
          },
          isOn: (r) => r == _role,
          onTap: (r) => setState(() => _role = r),
        ),
        const SizedBox(height: 6),
        if (found.isEmpty)
          const EmptyState(
            title: 'Nobody by that name',
            line: 'Try a first name, or a job like nurse or driver.',
          ),
        for (final p in found) PersonRow(p, key: ValueKey(p.id), rule: p != found.last),
      ],
    );
  }
}

/// A row with a face, a name and what they do. A tap opens their sheet.
class PersonRow extends StatelessWidget {
  const PersonRow(this.person, {super.key, this.rule = true});
  final Person person;
  final bool rule;

  @override
  Widget build(BuildContext context) => CampusRow(
    leading: FaceAvatar.of(person, size: 46),
    title: person.styled,
    sub: person.section == null ? person.title : '${person.title}, ${person.section}',
    onTap: () => showPersonSheet(context, person),
    rule: rule,
  );
}
