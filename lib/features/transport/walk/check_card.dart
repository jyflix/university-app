import '../../../core/core.dart';
import '../big_button.dart';
import 'checks.dart';

/// The question about one part of the bus, with the answers fine and not fine.
/// While the part waits for a repair, the card shows how far that is.
class CheckCard extends StatelessWidget {
  const CheckCard({
    super.key,
    required this.check,
    required this.state,
    required this.repair,
    required this.onFine,
    required this.onWrong,
  });
  final Check check;

  /// Whether the part is fine, or null while nobody has looked.
  final bool? state;

  /// The repair job for this part, if one was asked for.
  final Job? repair;
  final VoidCallback onFine;
  final ValueChanged<String> onWrong;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final job = repair;
    if (state == false && job != null) {
      final link = AppLink(LinkKind.job, job.id);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            job.open ? 'The bus waits for this' : 'Repaired. See if it works.',
            style: T.title.size(26),
          ),
          const SizedBox(height: 14),
          Press(onTap: () => context.openLink(link), give: .98, child: JobSlip(job, compact: true)),
          const SizedBox(height: 14),
          switch (job.status) {
            JobStatus.raised => Handoff(
              to: Role.warden,
              doing: 'to give it to someone',
              link: link,
            ),
            JobStatus.assigned || JobStatus.started when job.assigneeId == Cast.fixer => Handoff(
              to: Role.facilities,
              doing: 'to fix it',
              link: link,
            ),
            JobStatus.assigned || JobStatus.started => Text(
              jobLine(job, context.campus.people),
              style: T.body.size(17).tint(h.inkSoft),
            ),
            _ => BigButton(
              'Try it',
              icon: Icons.touch_app_rounded,
              onTap: () => context.openLink(link),
            ),
          },
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text(check.name, style: T.title.size(28))),
            if (state == true)
              const Pill('Looked at', tone: PillTone.good, icon: Icons.check_rounded),
          ],
        ),
        const SizedBox(height: 4),
        Text(check.question, style: T.body.size(18).tint(h.inkSoft)),
        const SizedBox(height: 14),
        BigButton('Fine', icon: Icons.check_rounded, onTap: onFine),
        const SizedBox(height: 10),
        CampusButton(
          'Something is wrong',
          icon: Icons.build_rounded,
          tone: Tone.quiet,
          onTap: () => _ask(context),
        ),
      ],
    );
  }

  Future<void> _ask(BuildContext context) async {
    final fault = await showCampusSheet<String>(
      context,
      title: 'What is wrong with it?',
      lead: 'This asks for a repair. The bus stays here until it is done.',
      builder: (sheet) => Column(
        children: [
          for (final (i, (said, title)) in check.faults.indexed)
            CampusRow(
              title: said,
              pad: 19,
              rule: i < check.faults.length - 1,
              trailing: Icon(Icons.chevron_right_rounded, color: sheet.hues.inkFaint),
              onTap: () => Navigator.pop(sheet, title),
            ),
        ],
      ),
    );
    if (fault != null) onWrong(fault);
  }
}
