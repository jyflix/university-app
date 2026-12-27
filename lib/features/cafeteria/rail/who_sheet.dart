import '../../../core/core.dart';

/// Finds the person at the counter by name, room or class. Null when the sheet
/// is closed without a choice.
Future<Person?> showWhoSheet(BuildContext context) =>
    showCampusSheet<Person>(context, title: 'Whose is it?', builder: (_) => const _WhoSheet());

class _WhoSheet extends StatefulWidget {
  const _WhoSheet();

  @override
  State<_WhoSheet> createState() => _WhoSheetState();
}

class _WhoSheetState extends State<_WhoSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final campus = context.campus;
    // Before anything is typed, it offers the people who ordered last.
    final found = _query.trim().isEmpty
        ? {for (final o in campus.canteen.orders) ?campus.people.find(o.personId)}
        : campus.people.search(_query);
    final list = found.take(6).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        SearchField(hint: 'Name, room or class', onChanged: (q) => setState(() => _query = q)),
        const SizedBox(height: 8),
        if (list.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Text(
              'Nobody by that name. Take the order without one.',
              style: T.body.tint(context.hues.inkSoft),
            ),
          )
        else
          for (final (i, p) in list.indexed)
            CampusRow(
              leading: FaceAvatar.of(p, size: 46),
              title: p.name,
              sub: [
                p.title,
                if (p.allergies.isNotEmpty)
                  'allergic to ${p.allergies.join(' and ').toLowerCase()}',
              ].join(', '),
              rule: i < list.length - 1,
              onTap: () => Navigator.pop(context, p),
            ),
      ],
    );
  }
}
