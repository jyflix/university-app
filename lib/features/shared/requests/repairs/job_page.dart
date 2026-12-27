import '../../../../core/core.dart';
import '../others/item_page.dart';
import 'repair_scene.dart';

/// One repair, from the first complaint to the last bolt. When it is done you
/// try it yourself, right in the picture, before you sign it off.
class JobPage extends StatefulWidget {
  const JobPage(this.id, {super.key});
  final String id;

  @override
  State<JobPage> createState() => _JobPageState();
}

class _JobPageState extends State<JobPage> {
  final _scene = GlobalKey<RepairSceneState>();
  final _scroll = PageScroll();
  int _petals = 5;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Tries out the repaired thing. The page scrolls up first, because that
  /// happens in the picture.
  void _try() {
    if (_scroll.offset > 0) {
      context.calm
          ? _scroll.jumpTo(0)
          : _scroll.animateTo(0, duration: Moves.brisk, curve: Moves.ease);
    }
    _scene.currentState?.tryIt();
  }

  void _confirm(JobStore store, Job job) {
    Buzz.thud(context);
    store.confirm(job.id, _petals);
    if (_petals > 3) PetalBurst.fire(context, RoleLook.of(Role.facilities).flower);
  }

  void _reopen(JobStore store, Job job) {
    store.reopen(job.id);
    say(context, 'Sent back', icon: Icons.replay_rounded, paper: Paper.buff);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<JobStore>();
    final job = store.all.where((j) => j.id == widget.id).firstOrNull;
    if (job == null) return const DeadEnd(LinkKind.job);
    final now = context.watchNow();
    final people = context.campus.people;
    final mine = job.raisedBy == context.me.id;
    final fixer = people.find(job.assigneeId);
    final name = fixer?.first ?? 'Someone';
    final tone = SkyTone.at(now.hour + now.minute / 60, dim: context.hues.dark ? .22 : 0),
        room = IndoorLight.of(context).ink;
    final (ink, bar) = job.kind.outdoors ? (tone.ink, tone.barInk) : (room, room);
    final trying = mine && job.status == JobStatus.done;
    final (line, below) = switch (job.status) {
      JobStatus.raised => (
        job.title,
        'Asked ${Fmt.ago(job.raisedAt, now)}. ${people.persona(Role.warden).first} finds someone.',
      ),
      JobStatus.assigned => (
        '$name has the card',
        job.cameBack
            ? 'It is still broken, so it went back.'
            : 'Not started yet. Asked ${Fmt.ago(job.raisedAt, now)}.',
      ),
      JobStatus.started => (
        '$name is on it',
        'Since ${job.startedAt == null ? 'a moment' : Fmt.time(job.startedAt!)}, in ${job.place}.',
      ),
      JobStatus.done => (
        mine ? 'Does it work?' : 'Fixed',
        mine ? 'Touch it and see.' : 'Waiting for ${people.byId(job.raisedBy).first} to try it.',
      ),
      JobStatus.confirmed => ('It works again', job.fixed ?? job.place),
    };
    return ScenePage(
      title: job.title,
      edge: SceneEdge.flat,
      ink: bar,
      controller: _scroll,
      headline: SceneTitle(line, above: 'Repair in ${job.place}', below: below, ink: ink),
      scene: (context, clear) => RepairScene(key: _scene, clear: clear, job: job, fixer: fixer),
      footer: trying
          ? CampusButton(
              'It works',
              icon: Icons.thumb_up_alt_rounded,
              onTap: () => _confirm(store, job),
            )
          : null,
      children: [
        const SizedBox(height: 22),
        SlipHero(id: '${LinkKind.job}-${job.id}', child: JobSlip(job)),
        const SizedBox(height: 26),
        Swap(
          child: Column(
            key: ValueKey(job.status),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (trying) ...[
                Text('How did $name do?', style: T.title.size(23)),
                const SizedBox(height: 5),
                Text(
                  'Five petals to start with. Pull one off for anything that is not right.',
                  style: T.body.tint(context.hues.inkSoft),
                ),
                const SizedBox(height: 16),
                Center(
                  child: PetalRating(value: _petals, onChanged: (v) => setState(() => _petals = v)),
                ),
                const SizedBox(height: 8),
                Center(
                  child: Swap(
                    alignment: Alignment.center,
                    child: Text(
                      PetalRating.words[_petals],
                      key: ValueKey(_petals),
                      style: T.heading,
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: CampusButton(job.kind.tryIt, tone: Tone.quiet, onTap: _try),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: CampusButton(
                        'Still broken',
                        tone: Tone.quiet,
                        onTap: () => _reopen(store, job),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 26),
              ],
              if (mine || context.me.role == Role.warden)
                if (_next(job, mine: mine) case (final to, final doing)?) ...[
                  Handoff(to: to, doing: doing, link: AppLink(LinkKind.job, job.id)),
                  const SizedBox(height: 26),
                ],
            ],
          ),
        ),
        Trail(_steps(job, people, now, mine)),
        if (job.status == JobStatus.confirmed && job.rating != null) ...[
          const SizedBox(height: 26),
          Row(
            children: [
              PetalRating(value: job.rating!, size: 74),
              const SizedBox(width: 18),
              Expanded(
                child: Text(
                  '${PetalRating.words[job.rating!]}. ${job.rating} petals out of 5.',
                  style: T.lead,
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  /// The role that has to act now, and what it has to do. Null when that is
  /// nobody, or nobody you can be.
  (Role, String)? _next(Job job, {required bool mine}) => switch (job.status) {
    JobStatus.raised => (Role.warden, 'to give it to someone'),
    JobStatus.assigned ||
    JobStatus.started when job.assigneeId == Cast.fixer => (Role.facilities, 'to fix it'),
    JobStatus.done when !mine => switch (Cast.roleOf(job.raisedBy)) {
      final role? => (role, 'to try it'),
      _ => null,
    },
    _ => null,
  };

  List<TrailStep> _steps(Job job, PeopleStore people, DateTime now, bool mine) {
    final asker = people.byId(job.raisedBy);
    final warden = people.persona(Role.warden);
    final fixer = people.find(job.assigneeId);
    final name = fixer?.first ?? 'Someone';
    final given = job.status != JobStatus.raised;
    final started = job.startedAt != null || job.doneAt != null;
    return [
      TrailStep(
        mine ? 'You asked' : '${asker.first} asked',
        sub: Fmt.dayTime(job.raisedAt, now),
        done: true,
        who: asker,
      ),
      TrailStep(
        job.took
            ? '$name took it'
            : (given ? '${warden.first} gave it to $name' : '${warden.first} gives it to someone'),
        sub: !given
            ? 'Usually the same day'
            : (job.assignedAt == null
                  ? fixer?.title ?? 'Facilities office'
                  : Fmt.dayTime(job.assignedAt!, now)),
        done: given,
        who: job.took ? fixer : warden,
      ),
      TrailStep(
        started ? '$name started' : '$name starts',
        sub: job.startedAt == null ? 'Not yet' : Fmt.dayTime(job.startedAt!, now),
        done: started,
        who: fixer,
        icon: Icons.handyman_rounded,
      ),
      TrailStep(
        job.doneAt == null ? 'It is fixed' : '$name fixed it',
        sub: job.doneAt == null ? 'You get a message' : Fmt.dayTime(job.doneAt!, now),
        done: job.doneAt != null,
        who: fixer,
        icon: Icons.build_circle_rounded,
      ),
      TrailStep(
        mine ? 'You try it' : '${asker.first} tries it',
        sub: job.status != JobStatus.confirmed
            ? 'Then the card is closed'
            : (job.confirmedAt == null
                  ? 'It works'
                  : 'It works. ${Fmt.dayTime(job.confirmedAt!, now)}'),
        done: job.status == JobStatus.confirmed,
        who: asker,
      ),
    ];
  }
}
