import '../../../core/core.dart';
import '../desk/note.dart';

/// Every certificate students asked for: what waits for the seal, and what
/// was decided.
class PapersPage extends StatelessWidget {
  const PapersPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<PaperStore>();
    final now = context.watchNow();
    final people = context.campus.people;
    final waiting = [...store.pending]..sort((a, b) => a.at.compareTo(b.at));
    final done = [
      for (final p in store.all)
        if (p.status != PaperStatus.asked) p,
    ]..sort((a, b) => b.decidedAt!.compareTo(a.decidedAt!));
    return CampusPage(
      title: 'Papers to seal',
      children: [
        if (waiting.isEmpty)
          const EmptyState(
            title: 'Nothing to seal',
            line: 'When a student asks for a certificate, it lands here.',
            compact: true,
          )
        else
          for (final (i, p) in waiting.indexed)
            Padding(
              key: ValueKey(p.id),
              padding: const EdgeInsets.only(top: 12),
              child: Appear(
                index: i,
                child: PaperNote(
                  p,
                  onTap: (sheet) => sheet.openLink(AppLink(LinkKind.paper, p.id)),
                ),
              ),
            ),
        if (done.isNotEmpty) const SectionHead('Decided'),
        for (final (i, p) in done.take(20).indexed)
          CampusRow(
            key: ValueKey(p.id),
            leading: FaceAvatar.of(people.byId(p.studentId)),
            title: people.byId(p.studentId).name,
            sub: '${p.kind.label}, ${Fmt.dayIn(p.decidedAt!, now)}',
            trailing: p.status == PaperStatus.sealed
                ? const GoldSeal(size: 40, ribbons: false)
                : const Pill('Declined', tone: PillTone.bad, icon: Icons.close_rounded),
            rule: i < done.length - 1,
            onTap: () => context.openLink(AppLink(LinkKind.paper, p.id)),
          ),
      ],
    );
  }
}
