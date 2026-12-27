import '../../../core/core.dart';
import 'paper_pile.dart';
import 'post_form.dart';

/// Sheets waiting for a red pen, and everything set so far.
class MarkingTab extends StatelessWidget {
  const MarkingTab({super.key});

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final now = context.watchNow();
    final work = context.watch<WorkStore>();
    final all = work.byTeacher(context.me.id);
    final waiting = [
      for (final a in all)
        if (work.unmarked(a.id).isNotEmpty) a,
    ]..sort((a, b) => work.unmarked(b.id).length.compareTo(work.unmarked(a.id).length));
    final sheets = waiting.fold(0, (s, a) => s + work.unmarked(a.id).length);
    return CampusPage(
      title: 'Marking',
      children: [
        const SizedBox(height: 2),
        if (sheets == 0)
          const EmptyState(
            title: 'No sheets on the desk',
            line: 'They pile up here as people hand in.',
            compact: true,
          )
        else ...[
          Text(
            '${Fmt.plural(sheets, 'sheet')} in ${Fmt.plural(waiting.length, 'pile')}',
            style: T.title.size(23),
          ),
          const SizedBox(height: 6),
          _Desk(waiting),
        ],
        const SectionHead('Work you have set'),
        for (final (i, a) in all.indexed)
          CampusRow(
            key: ValueKey(a.id),
            title: a.title,
            sub:
                '${a.section}. ${work.submissions(a.id).length} of ${context.campus.people.section(a.section).length} in${_unmarked(work, a)}',
            trailing: a.due.isAfter(now)
                ? Pill(
                    'Due ${Fmt.dayIn(a.due, now)}',
                    tone: a.due.difference(now).inHours < 48 ? PillTone.warn : PillTone.plain,
                  )
                : Text('Closed', style: T.small.tint(h.inkSoft)),
            faint: !a.due.isAfter(now) && work.unmarked(a.id).isEmpty,
            onTap: () => context.openLink(AppLink(LinkKind.work, a.id)),
            rule: i < all.length - 1,
          ),
        const SizedBox(height: 16),
        Builder(
          builder: (button) => CampusButton(
            'Set new work',
            icon: Icons.post_add_rounded,
            tone: Tone.quiet,
            onTap: () => button.pushPaper(const PostWorkForm(), paper: Paper.white),
          ),
        ),
      ],
    );
  }

  static String _unmarked(WorkStore work, Assignment a) {
    final n = work.unmarked(a.id).length, all = work.submissions(a.id).length;
    return all == 0
        ? ''
        : (n == 0 ? ', all marked' : (n == all ? ', none marked' : ', $n to mark'));
  }
}

/// The piles side by side on the desk, the highest first.
class _Desk extends StatelessWidget {
  const _Desk(this.waiting);
  final List<Assignment> waiting;

  @override
  Widget build(BuildContext context) {
    final work = context.campus.work;
    return SizedBox(
      height: 178 + 66 * MediaQuery.textScalerOf(context).scale(1),
      child: OverflowBox(
        maxWidth: MediaQuery.sizeOf(context).width,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: Gap.page),
          itemCount: waiting.length,
          separatorBuilder: (_, _) => const SizedBox(width: 18),
          itemBuilder: (context, i) {
            final a = waiting[i];
            final n = work.unmarked(a.id).length;
            return Press(
              onTap: () => context.openLink(AppLink(LinkKind.work, a.id)),
              give: .96,
              child: SizedBox(
                width: 158 * (MediaQuery.textScalerOf(context).scale(10) / 10).clamp(1, 1.3),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ExcludeSemantics(child: PaperPile(n)),
                    Text(a.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.lead),
                    const SizedBox(height: 1),
                    Text(
                      '${a.section}, ${Fmt.plural(n, 'sheet')}',
                      style: T.small.tint(context.hues.inkSoft),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
