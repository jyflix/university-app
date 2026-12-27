import '../../../../core/core.dart';
import 'thread_page.dart';

/// The page to pick someone to write to, with a search.
class PickPage extends StatefulWidget {
  const PickPage({super.key});

  @override
  State<PickPage> createState() => _PickPageState();
}

class _PickPageState extends State<PickPage> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final people = context.watch<PeopleStore>();
    final me = context.me;
    final searching = _query.trim().isNotEmpty;
    final found = [
      for (final p
          in searching ? people.search(_query) : [for (final r in Role.values) people.persona(r)])
        if (p.id != me.id && p.active) p,
    ];
    return CampusPage(
      title: 'Write to',
      children: [
        SearchField(hint: 'Name, room or section', onChanged: (v) => setState(() => _query = v)),
        SectionHead(
          searching ? Fmt.plural(found.length, 'person', 'people') : 'People you may need',
          top: 22,
        ),
        const SizedBox(height: 4),
        if (found.isEmpty)
          const EmptyState(
            compact: true,
            title: 'Nobody by that name',
            line: 'Try a first name, a room number, or a section such as CS-2A.',
          ),
        for (final (i, p) in found.take(40).indexed)
          CampusRow(
            key: ValueKey(p.id),
            leading: FaceAvatar.of(p),
            title: p.styled,
            sub: p.title,
            rule: i < found.length - 1,
            onTap: () => context.goOn(AppLink(LinkKind.write, p.id), ThreadPage(withId: p.id)),
          ),
        if (found.length > 40)
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Text(
              'And ${found.length - 40} more. Type a little further.',
              style: T.small.tint(context.hues.inkSoft),
            ),
          ),
      ],
    );
  }
}
