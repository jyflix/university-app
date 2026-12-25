import '../../../core/core.dart';
import '../scene/desk_job.dart';

/// Books that should come back within a week, in the order they are due.
class DueSoon extends StatefulWidget {
  const DueSoon({super.key, required this.library});
  final LibraryStore library;

  @override
  State<DueSoon> createState() => _DueSoonState();
}

class _DueSoonState extends State<DueSoon> {
  static const _few = 4;
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final people = context.campus.people, library = widget.library;
    final soon = [for (final l in library.openLoans) if (daysLeft(l, now) case >= 0 && <= 7) l];
    if (soon.isEmpty) return const SizedBox.shrink();
    final shown = _all ? soon : soon.take(_few).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SectionHead('Due within a week'),
      Resize(
        child: Column(children: [
          for (final l in shown)
            CampusRow(
              key: ValueKey(l.id),
              leading: BookThumb(library.book(l.bookId), height: 52),
              title: library.book(l.bookId).title,
              sub: '${people.byId(l.personId).name}, ${Fmt.dayIn(l.dueAt, now)}',
              rule: l != shown.last,
              onTap: () => context.openLink(AppLink(LinkKind.loan, l.id)),
            ),
        ]),
      ),
      if (soon.length > _few) CampusButton(_all ? 'Show the next $_few' : 'Show all ${soon.length}', small: true, tone: Tone.ghost, onTap: () => setState(() => _all = !_all)),
    ]);
  }
}
