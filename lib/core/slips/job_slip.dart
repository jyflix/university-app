import 'package:material_ui/material_ui.dart';

import '../campus/jobs.dart';
import '../campus/people.dart';
import '../design/hues.dart';
import '../design/theme.dart';
import '../design/type.dart';
import '../fmt.dart';
import 'slip.dart';
import 'stamps.dart';

/// The buff job card for a repair.
class JobSlip extends StatelessWidget {
  const JobSlip(this.job, {super.key, this.compact = false, this.lift = 1});
  final Job job;
  final bool compact;
  final double lift;

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final people = context.campus.people;
    final fixer = people.find(job.assigneeId);
    return Stamped(
      down: job.doneAt != null,
      at: Alignment(.86, compact ? 0 : -.3),
      stamp: RubberStamp('FIXED', size: compact ? 19 : 25, angle: -.14),
      child: Slip(
        paper: Paper.buff,
        lift: lift,
        padding: compact ? Slip.small : const EdgeInsets.fromLTRB(18, 14, 18, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!compact) ...[
              const SlipHead(title: 'Job card', issuer: 'Facilities office'),
              const SizedBox(height: 12),
            ],
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(job.kind.icon, size: 22, color: Hues.slipInk),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        job.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: T.lead.weight(700),
                      ),
                      Text(
                        '${job.place}, ${Fmt.ago(job.raisedAt, now)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: T.small.weight(540).tint(Hues.slipInkSoft),
                      ),
                    ],
                  ),
                ),
                if (job.urgent && job.open) Text('Urgent', style: T.label.tint(Hues.stampRed)),
                // Room for the stamp.
                if (job.doneAt != null) SizedBox(width: compact ? 74 : 92),
              ],
            ),
            if (!compact) ...[
              if (job.detail.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(job.detail, style: T.body),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: SlipField('Asked by', people.byId(job.raisedBy).name)),
                  const SizedBox(width: 18),
                  Expanded(child: SlipField('Given to', fixer?.name ?? 'Nobody yet')),
                ],
              ),
              if (job.fixed case final done?) ...[
                const SizedBox(height: 10),
                SlipField('What was done', done, maxLines: 5),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

/// The icon for each kind of repair.
extension JobKindLook on JobKind {
  IconData get icon => switch (this) {
    JobKind.water => Icons.water_drop_rounded,
    JobKind.power => Icons.bolt_rounded,
    JobKind.furniture => Icons.chair_rounded,
    JobKind.network => Icons.wifi_rounded,
    JobKind.cleaning => Icons.cleaning_services_rounded,
    JobKind.other => Icons.handyman_rounded,
    JobKind.bus => Icons.directions_bus_rounded,
    JobKind.grounds => Icons.fence_rounded,
  };
}

/// One line on where a repair stands.
String jobLine(Job j, PeopleStore people) => switch (j.status) {
  JobStatus.raised => 'Waiting to be picked up',
  JobStatus.assigned => 'Given to ${people.find(j.assigneeId)?.first ?? 'a technician'}',
  JobStatus.started => '${people.find(j.assigneeId)?.first ?? 'A technician'} is on it',
  JobStatus.done => 'Fixed. Waiting for a thumbs up',
  JobStatus.confirmed => 'Fixed and confirmed',
};
