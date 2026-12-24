import 'dart:math' as math;

import '../../../core/core.dart';
import '../scene/desk_job.dart';

/// Books that should come back within a week, in the order they are due.
class DueSoon extends StatelessWidget {
  const DueSoon({super.key, required this.library});
  final LibraryStore library;

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final people = context.campus.people;
    final soon = [for (final l in library.openLoans) if (daysLeft(l, now) case >= 0 && <= 7) l];
    if (soon.isEmpty) return const SizedBox.shrink();
    final shown = soon.take(math.min(4, soon.length)).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SectionHead('Due within a week'),
      for (final l in shown)
        CampusRow(
          leading: BookThumb(library.book(l.bookId), height: 52),
          title: library.book(l.bookId).title,
          sub: '${people.byId(l.personId).name}, ${Fmt.dayIn(l.dueAt, now)}',
          rule: l != shown.last || soon.length > shown.length,
          onTap: () => context.openLink(AppLink(LinkKind.loan, l.id)),
        ),
      if (soon.length > shown.length) Padding(padding: const EdgeInsets.only(top: 12), child: Text('And ${soon.length - shown.length} more after that.', style: T.small.tint(context.hues.inkSoft))),
    ]);
  }
}
