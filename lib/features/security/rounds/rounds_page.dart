import '../../../core/core.dart';
import '../../shared/requests/repairs/job_form.dart';
import '../../shared/requests/repairs/job_page.dart';
import '../alerts/alert_view.dart';
import '../alerts/broadcast_page.dart';
import 'report_form.dart';
import 'torch_walk.dart';

/// The Rounds tab: the round across campus, or an SOS for as long as one is
/// open.
class RoundsPage extends StatelessWidget {
  const RoundsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final safety = context.watch<SafetyStore>();
    final alert = safety.openAlerts.firstOrNull;
    if (alert != null) return AlertHome(alert, more: safety.openAlerts.length - 1);
    return const _Round();
  }
}

class _Round extends StatelessWidget {
  const _Round();
  static const _ink = Color(0xFFFFF4E2);

  @override
  Widget build(BuildContext context) {
    final safety = context.watch<SafetyStore>();
    final now = context.watchNow();
    final h = context.hues;
    final next = safety.patrol.where((c) => c.taggedAt == null).firstOrNull;
    final short = MediaQuery.sizeOf(context).height < 740;
    final headline = SceneTitle(
      next == null
          ? 'The round is done'
          : safety.missed(next)
          ? '${next.name} was missed'
          : '${next.name} next',
      above: short
          ? null
          : (next == null
                ? 'Rounds'
                : 'Round, ${safety.patrolDone} of ${safety.patrol.length} done'),
      below: next == null
          ? 'The campus is quiet. Tea is allowed.'
          : 'Shine on a place and hold to tag it',
      ink: _ink,
      size: 28,
    );
    return SceneHome(
      title: 'Rounds',
      height: 455,
      ink: _ink,
      headline: headline,
      scene: TorchWalk(
        clear: SceneTitle.clearOf(context, headline),
        patrol: safety.patrol,
        onTag: (c) => _tag(context, c),
      ),
      children: [
        const SizedBox(height: 12),
        if (next != null)
          CampusButton(
            'Tag ${next.name}',
            icon: Icons.flashlight_on_rounded,
            onTap: () => _tag(context, next),
          )
        else
          CampusButton(
            'Start a new round',
            icon: Icons.restart_alt_rounded,
            onTap: () {
              Buzz.tap(context);
              safety.newPatrol();
            },
          ),
        const SizedBox(height: 12),
        for (final (i, c) in safety.patrol.indexed)
          _Stop(
            c,
            i + 1,
            isNext: c == next,
            missed: safety.missed(c),
            rule: i < safety.patrol.length - 1,
          ),
        if (safety.lastRound case final last?) ...[
          const SizedBox(height: 10),
          Text(
            'The last round was done ${Fmt.dayTimeIn(last, now)}.',
            style: T.small.tint(h.inkSoft),
          ),
        ],
        SectionHead(
          'Incidents',
          action: 'Report one',
          onAction: () => context.push(const ReportForm()),
        ),
        if (safety.incidents.isEmpty)
          Text('Nothing to report. That is a good week.', style: T.body.tint(h.inkSoft)),
        for (final (i, x) in safety.incidents.indexed)
          _IncidentRow(x, key: ValueKey(x.id), now: now, rule: i < safety.incidents.length - 1),
        const SectionHead('If it is serious'),
        CampusRow(
          leading: SizedBox.square(
            dimension: 44,
            child: DecoratedBox(
              decoration: ShapeDecoration(color: h.badWash, shape: Corners.soft(15)),
              child: Icon(Icons.campaign_rounded, color: h.bad),
            ),
          ),
          title: safety.emergency == null ? 'Ring the alarm' : 'The alarm is on',
          sub: safety.emergency?.message ?? 'One message on every phone at once',
          trailing: Icon(Icons.chevron_right_rounded, color: h.inkFaint),
          onTap: () => context.push(const BroadcastPage()),
          rule: false,
        ),
      ],
    );
  }

  static void _tag(BuildContext context, Checkpoint c) {
    final safety = context.campus.safety..tag(c.id);
    if (safety.patrolDone < safety.patrol.length) return;
    PetalBurst.fire(
      context,
      RoleLook.of(Role.security).flower,
      at: Offset(MediaQuery.sizeOf(context).width / 2, 300),
      count: 30,
    );
  }
}

class _Stop extends StatelessWidget {
  const _Stop(
    this.stop,
    this.number, {
    required this.isNext,
    required this.missed,
    required this.rule,
  });
  final Checkpoint stop;
  final int number;
  final bool isNext;
  final bool missed;
  final bool rule;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final done = stop.taggedAt != null;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: rule ? Border(bottom: BorderSide(color: h.line)) : null,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 46),
        child: Row(
          children: [
            SizedBox(
              width: 34,
              child: Text(
                '$number',
                style: T.figureSmall.size(17).tint(done ? h.inkFaint : h.bloomText),
              ),
            ),
            Expanded(
              child: Text(
                stop.name,
                style: T.body.size(16.5).weight(isNext ? 700 : 520).tint(done ? h.inkSoft : h.ink),
              ),
            ),
            const SizedBox(width: 10),
            Swap(
              child: Text(
                done ? Fmt.time(stop.taggedAt!) : (missed ? 'Missed' : (isNext ? 'Next' : '')),
                key: ValueKey(stop.taggedAt ?? (missed, isNext)),
                style: done
                    ? T.figureSmall.size(15).tint(h.inkSoft)
                    : T.label.tint(missed ? h.bad : h.bloomText),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _IncidentRow extends StatelessWidget {
  const _IncidentRow(this.incident, {super.key, required this.now, required this.rule});
  final Incident incident;
  final DateTime now;
  final bool rule;

  @override
  Widget build(BuildContext context) {
    final by = context.campus.people.byId(incident.byId);
    return CampusRow(
      leading: FaceAvatar.of(by),
      title: incident.title,
      sub: '${incident.place}, ${Fmt.ago(incident.at, now)}',
      onTap: () => _open(context, by),
      rule: rule,
    );
  }

  /// Whether a repair could help. Nobody mends a noise, a dog or an argument.
  bool get _broken => !const {'Noise at night', 'Stray dog', 'Argument'}.contains(incident.title);

  Future<void> _open(BuildContext context, Person by) async {
    final campus = context.campus;
    final job = campus.jobs.all.where((j) => j.id == incident.jobId).firstOrNull;
    final on = await showCampusSheet<bool>(
      context,
      title: incident.title,
      lead: '${incident.place}, ${Fmt.dayTimeIn(incident.at, now)}',
      builder: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (incident.detail.isNotEmpty) Text(incident.detail, style: T.body.size(17)),
          const SizedBox(height: 10),
          CampusRow(
            leading: FaceAvatar.of(by),
            title: by.id == context.me.id ? 'You wrote this down' : '${by.styled} wrote this down',
            sub: by.title,
            rule: false,
          ),
          if (job != null) ...[
            const SizedBox(height: 10),
            Press(
              onTap: () => Navigator.pop(context, true),
              give: .98,
              child: JobSlip(job, compact: true),
            ),
          ] else if (_broken) ...[
            const SizedBox(height: 14),
            CampusButton(
              'Ask for a repair',
              icon: Icons.handyman_rounded,
              tone: Tone.quiet,
              onTap: () => Navigator.pop(context, true),
            ),
          ],
        ],
      ),
    );
    if (on != true || !context.mounted) return;
    if (job != null) return context.openLink(AppLink(LinkKind.job, job.id));
    await context.pushPaper<void>(
      JobForm(
        kind: const ['light', 'fence'].any(incident.title.toLowerCase().contains)
            ? JobKind.grounds
            : JobKind.other,
        title: incident.title,
        place: incident.place,
        after: (id) {
          campus.safety.mend(incident.id, id);
          return JobPage(id);
        },
      ),
      paper: Paper.buff,
    );
  }
}
