import '../../../core/core.dart';
import '../../shared/applicants/words.dart';

/// The file of the plant you have picked: who it is, where it stands, and the
/// one thing to do next.
class InHand extends StatelessWidget {
  const InHand(
    this.a, {
    super.key,
    required this.onMoveOn,
    required this.onRemind,
    required this.onTalked,
    required this.onOpen,
  });
  final Applicant a;
  final VoidCallback onMoveOn;
  final VoidCallback onRemind;
  final VoidCallback onTalked;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final now = context.watchNow();
    final programme = context.campus.admissions.programme(a.programmeId);
    final flower = a.stage == Stage.enrolled;
    final waits = a.need != null;
    final reminded = waits && a.remindedToday(now), talks = a.talksLater(now);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Press(
          onTap: onOpen,
          give: .985,
          hint: 'Opens the file',
          child: Swap(
            child: Row(
              key: ValueKey(a.id),
              children: [
                FaceAvatar(a.face, size: 54, seed: stableHash(a.id)),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        a.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: T.heading.size(20),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        programme.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: T.small.tint(h.inkSoft),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        flower ? 'Admission number ${a.admissionNo}' : a.line(now),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: T.small.weight(560).tint(h.ink),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              flex: 3,
              child: Swap(
                child: KeyedSubtree(
                  key: ValueKey((a.stage, waits, reminded, talks, a.atRegistrar)),
                  child: flower
                      ? CampusButton('Open the file', tone: Tone.quiet, onTap: onOpen)
                      : a.atRegistrar
                      ? CampusButton(
                          'Read the letter',
                          tone: Tone.quiet,
                          icon: Icons.mail_rounded,
                          onTap: onMoveOn,
                        )
                      : waits
                      ? CampusButton(
                          reminded ? 'Reminded today' : 'Remind ${a.first}',
                          icon: reminded ? Icons.check_rounded : Icons.water_drop_rounded,
                          onTap: reminded ? null : onRemind,
                        )
                      : talks
                      ? CampusButton('We have talked', icon: Icons.forum_rounded, onTap: onTalked)
                      : CampusButton(a.moveOn, icon: Icons.arrow_upward_rounded, onTap: onMoveOn),
                ),
              ),
            ),
            if (!flower) ...[
              const SizedBox(width: 10),
              CampusButton('File', tone: Tone.quiet, wide: false, onTap: onOpen),
            ],
          ],
        ),
      ],
    );
  }
}
