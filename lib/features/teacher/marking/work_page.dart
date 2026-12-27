import '../../../core/core.dart';
import '../people/student_page.dart';
import 'pile_page.dart';
import 'spread.dart';

/// One piece of work a class was given: the task as they see it, who has
/// handed in, and how it went.
class WorkPage extends StatelessWidget {
  const WorkPage(this.id, {super.key});
  final String id;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final now = context.watchNow();
    final store = context.watch<WorkStore>();
    if (!context.campus.has(AppLink(LinkKind.work, id))) {
      return const GonePage(
        title: 'Work',
        line: 'This work is not on the pile any more.',
        action: 'See all work',
        link: AppLink(LinkKind.work),
      );
    }
    final a = store.byId(id);
    final people = context.campus.people.section(a.section);
    final subs = store.submissions(id);
    final waiting = store.unmarked(id).length;
    final marked = [
      for (final s in subs)
        if (s.marked) s,
    ]..sort((x, y) => y.score!.compareTo(x.score!));
    final missing = [
      for (final p in people)
        if (store.submission(id, p.id) == null) p,
    ];
    final closed = a.shut.isBefore(now);
    return CampusPage(
      title: a.title,
      footer: waiting == 0
          ? null
          : CampusButton(
              'Mark ${Fmt.plural(waiting, 'sheet')}',
              icon: Icons.edit_rounded,
              onTap: () => context.push(PilePage(id)),
            ),
      children: [
        const SizedBox(height: 6),
        Slip(
          paper: Paper.white,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SlipHead(
                title: context.campus.timetable.course(a.code).name,
                issuer: a.section,
                number: '${a.points} marks',
              ),
              const SizedBox(height: 10),
              Text(a.brief, style: T.body.size(16).tint(Hues.slipInk)),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: SlipField('Set', Fmt.day(a.postedAt, now))),
                  const SizedBox(width: 16),
                  Expanded(child: SlipField('Due', Fmt.dayTime(a.due, now))),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        Text('${subs.length} of ${people.length} handed in', style: T.title.size(23)),
        const SizedBox(height: 10),
        MeterBar(
          subs.length / people.length,
          thick: 12,
          label: '${subs.length} of ${people.length} handed in',
        ),
        if (missing.any((p) => p.id == Cast.student) && !closed) ...[
          const SizedBox(height: 16),
          Handoff(to: Role.student, doing: 'to hand it in', link: AppLink(LinkKind.work, id)),
        ],
        if (marked.isNotEmpty) ...[const SectionHead('How it went'), Spread(a, marked)],
        if (missing.isNotEmpty) ...[
          SectionHead(
            closed ? 'Never came in' : (a.due.isBefore(now) ? 'Late' : 'Still to come'),
            trailing: Text('${missing.length}', style: T.figureSmall.size(17).tint(h.inkSoft)),
          ),
          const SizedBox(height: 4),
          Wrap(spacing: 6, runSpacing: 12, children: [for (final p in missing) _Face(p)]),
        ],
        if (marked.isNotEmpty) ...[
          const SectionHead('Marks'),
          for (final (i, s) in marked.indexed)
            CampusRow(
              key: ValueKey(s.studentId),
              leading: FaceAvatar.of(context.campus.people.byId(s.studentId), size: 40),
              title: context.campus.people.byId(s.studentId).name,
              sub: s.feedback,
              trailing: Text('${s.score}', style: T.figure.tint(h.dark ? h.bad : Hues.stampRed)),
              onTap: () => context.push(PilePage(id, only: s.studentId)),
              rule: i < marked.length - 1,
              pad: 9,
            ),
        ],
      ],
    );
  }
}

class _Face extends StatelessWidget {
  const _Face(this.person);
  final Person person;

  @override
  Widget build(BuildContext context) => Press(
    onTap: () => context.push(StudentPage(person.id)),
    give: .92,
    label: person.name,
    child: ExcludeSemantics(
      child: SizedBox(
        width: 64,
        child: Column(
          children: [
            FaceAvatar.of(person, size: 46),
            const SizedBox(height: 4),
            Text(
              person.first,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: T.tiny.tint(context.hues.inkSoft),
            ),
          ],
        ),
      ),
    ),
  );
}
