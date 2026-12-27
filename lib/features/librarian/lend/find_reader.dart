import '../../../core/core.dart';
import '../library_words.dart';

/// Picks a reader by name, class or room, or by the face of somebody who is in
/// the reading room already.
class FindReader extends StatefulWidget {
  const FindReader({super.key, required this.onPick});
  final ValueChanged<Person> onPick;

  @override
  State<FindReader> createState() => _FindReaderState();
}

class _FindReaderState extends State<FindReader> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final campus = context.campus;
    final library = context.watch<LibraryStore>();
    final here = [for (final id in library.seats.values.take(14)) ?campus.people.find(id)];
    final found = [
      for (final p in campus.people.search(_query))
        if (p.role != Role.guardian) p,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SearchField(hint: 'Name, class or room', onChanged: (q) => setState(() => _query = q)),
        const SizedBox(height: 14),
        if (_query.trim().isEmpty) ...[
          if (here.isNotEmpty) Text('Reading here now', style: T.label.tint(context.hues.inkSoft)),
          const SizedBox(height: 10),
          SizedBox(
            height: 66 + MediaQuery.textScalerOf(context).scale(18),
            child: OverflowBox(
              maxWidth: MediaQuery.sizeOf(context).width,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: Gap.page),
                itemCount: here.length,
                separatorBuilder: (_, _) => const SizedBox(width: 14),
                itemBuilder: (_, i) => Press(
                  onTap: () => widget.onPick(here[i]),
                  give: .92,
                  label: here[i].name,
                  child: SizedBox(
                    width: 62,
                    child: Column(
                      children: [
                        FaceAvatar.of(here[i], size: 56),
                        const SizedBox(height: 6),
                        ExcludeSemantics(
                          child: Text(
                            here[i].first,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: T.small.weight(580),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ] else if (found.isEmpty)
          Text(
            'Nobody by that name. Try the class, such as CS-2A.',
            style: T.body.tint(context.hues.inkSoft),
          )
        else
          for (final p in found.take(5))
            CampusRow(
              key: ValueKey(p.id),
              leading: FaceAvatar.of(p),
              title: p.name,
              sub: readerLine(campus, p),
              rule: p != found.take(5).last,
              onTap: () => widget.onPick(p),
            ),
      ],
    );
  }
}
