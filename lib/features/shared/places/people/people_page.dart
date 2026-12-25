import '../../../../core/core.dart';
import 'person_sheet.dart';

/// Everybody who works, teaches or studies here.
class PeoplePage extends StatefulWidget {
  const PeoplePage({super.key, this.query = ''});

  /// What to look for to begin with.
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
    final open = [for (final p in store.all) if (mayFind(me, p)) p];
    final roles = [for (final r in Role.values) if (open.any((p) => p.role == r)) r];
    final q = _field.text.trim().toLowerCase();
    final found = [
      for (final p in open)
        if ((_role == null || p.role == _role) && (q.isEmpty || p.styled.toLowerCase().contains(q) || p.title.toLowerCase().contains(q) || (p.section?.toLowerCase().contains(q) ?? false))) p,
    ]..sort((a, b) => (a.role == Role.student) != (b.role == Role.student) ? (a.role == Role.student ? 1 : -1) : a.name.compareTo(b.name));
    return CampusPage(
      title: 'People',
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(Gap.page, 4, Gap.page, 6),
          sliver: SliverList.list(children: [
            SearchField(hint: 'Name, section or job', controller: _field, onChanged: (_) => setState(() {})),
            const SizedBox(height: 12),
            ChoiceWrap<Role?>(
              scroll: true,
              options: {null: 'Everyone', for (final r in roles) r: r == Role.health ? 'Health' : r.label},
              isOn: (r) => r == _role,
              onTap: (r) => setState(() => _role = r),
            ),
          ]),
        ),
        if (found.isEmpty)
          const SliverToBoxAdapter(child: EmptyState(title: 'Nobody by that name', line: 'Try a first name, or a job like nurse or driver.'))
        else
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: Gap.page),
            sliver: SliverList.builder(
              itemCount: found.length,
              // Whoever stays while the list gets shorter keeps their row.
              findChildIndexCallback: (key) => switch (found.indexWhere((p) => ValueKey(p.id) == key)) { -1 => null, final i => i },
              itemBuilder: (context, i) {
                final row = PersonRow(found[i], rule: i < found.length - 1);
                return KeyedSubtree(key: ValueKey(found[i].id), child: i < 9 ? Appear(index: i, child: row) : row);
              },
            ),
          ),
      ],
    );
  }
}

/// A face, a name and what they do. Opens their sheet.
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
