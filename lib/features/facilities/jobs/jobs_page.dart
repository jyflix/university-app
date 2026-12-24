import '../../../core/core.dart';
import '../plan/blueprint.dart';
import '../plan/glyphs.dart';
import '../plan/plan_ink.dart';
import 'order.dart';

/// The day of a technician: the campus as a blueprint with a pin for every
/// open job, and the jobs in the order that makes sense. It is the first tab,
/// and with [pushed] the page behind a link to the list.
class JobsPage extends StatefulWidget {
  const JobsPage({super.key, this.pushed = false});
  final bool pushed;

  @override
  State<JobsPage> createState() => _JobsPageState();
}

class _JobsPageState extends State<JobsPage> {
  final _scroll = ScrollController();
  String? _picked;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _open(Job j) => context.openLink(AppLink(LinkKind.job, j.id));

  void _take(Job j) {
    Buzz.thud(context);
    context.campus.jobs.assign(j.id, context.me.id);
  }

  void _pick(Job? j) {
    setState(() => _picked = j?.id);
    // A pin can only be tapped while it shows, but a row can be far below.
    if (j != null && _scroll.hasClients && _scroll.offset > 0) _scroll.animateTo(0, duration: const Duration(milliseconds: 400), curve: Moves.ease);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<JobStore>();
    final now = context.watchNow();
    final me = context.me.id;
    final here = whereabouts(store, me, now);
    final open = store.openJobs;
    final mine = inOrder(open.where((j) => j.assigneeId == me), here);
    final free = inOrder(open.where((j) => j.assigneeId == null), here);
    final others = inOrder(open.where((j) => j.assigneeId != null && j.assigneeId != me), here);
    final done = [for (final j in store.assignedTo(me)) if (!j.open) j]..sort((a, b) => (b.doneAt ?? b.raisedAt).compareTo(a.doneAt ?? a.raisedAt));
    final today = [for (final j in done) if (j.doneAt != null && DateUtils.isSameDay(j.doneAt, now)) j];
    // The one in your hands is not a place to walk to.
    final next = mine.where((j) => j.status != JobStatus.started).firstOrNull;
    final first = mine.firstOrNull;
    final picked = open.where((j) => j.id == _picked).firstOrNull;
    final shown = picked ?? first;
    final ink = PlanInk.of(context);
    // On a short phone the drawing needs the line more than the headline does.
    final short = MediaQuery.sizeOf(context).height < 740;
    final title = shown == null
        ? SceneTitle(free.isEmpty ? 'Nothing is broken' : 'Nothing on your list', above: 'Jobs', below: free.isEmpty ? 'As far as anybody has said' : '${Fmt.plural(free.length, 'job')} free to pick up', ink: ink.line, size: 32)
        : SceneTitle(
            shown.title,
            above: '${picked != null ? '' : (shown.status == JobStatus.started ? 'In your hands, ' : 'First, ')}${shown.place}',
            below: short
                ? null
                : '${shown.urgent ? 'Urgent, asked' : 'Asked'} ${Fmt.ago(shown.raisedAt, now)} by ${context.campus.people.byId(shown.raisedBy).name}',
            ink: ink.line,
            size: short ? 27 : 32,
          );
    final actions = [if (picked != null) SceneAction(Icons.zoom_out_map_rounded, 'Whole campus', () => _pick(null))];
    final headline = _KeyedTitle(title);
    Widget scene(double clear) => TweenAnimationBuilder(
          tween: Tween(end: clear),
          duration: context.motion(Moves.brisk),
          curve: Moves.ease,
          builder: (context, clear, _) => Blueprint(clear: clear, jobs: [...others, ...free, ...mine.reversed], next: next, here: here, picked: picked, onPick: _pick),
        );
    final children = [
      Resize(
        child: Swap(
          up: 60,
          child: picked == null
              ? const SizedBox(width: double.infinity)
              : Padding(key: ValueKey(picked.id), padding: const EdgeInsets.only(top: 12), child: _Card(picked, onOpen: () => _open(picked), onTake: () => _take(picked))),
        ),
      ),
      if (mine.isEmpty && free.isEmpty)
        const Padding(padding: EdgeInsets.only(top: 30), child: EmptyState(title: 'No open jobs', line: 'When somebody asks for a repair, its pin drops onto the plan.'))
      else ...[
        SectionHead(mine.isEmpty ? 'Yours' : 'Yours, in this order', top: 20),
        if (mine.isEmpty) Text('You have none. Pick one up below.', style: T.body.tint(context.hues.inkSoft)),
        for (final (i, j) in mine.indexed) _JobRow(j, now: now, rule: i < mine.length - 1, onTap: () => _open(j), onPin: () => _pick(j)),
        if (free.isNotEmpty) ...[
          const SectionHead('Free to pick up'),
          for (final (i, j) in free.indexed) _JobRow(j, now: now, rule: i < free.length - 1, onTap: () => _open(j), onPin: () => _pick(j), onTake: () => _take(j)),
        ],
      ],
      if (others.isNotEmpty) ...[
        const SectionHead('With somebody else'),
        for (final (i, j) in others.indexed) _JobRow(j, now: now, rule: i < others.length - 1, onTap: () => _open(j), onPin: () => _pick(j)),
      ],
      if (done.isNotEmpty) ...[
        SectionHead(today.isEmpty ? 'Done lately' : 'Done today'),
        for (final (i, j) in (today.isEmpty ? done.take(4).toList() : today).indexed) _DoneRow(j, now: now, rule: i < (today.isEmpty ? done.take(4) : today).length - 1, onTap: () => _open(j)),
      ],
    ];
    if (widget.pushed) return ScenePage(title: 'Jobs', headline: headline.child, ink: ink.line, edge: SceneEdge.torn, height: 456, picture: 200, actions: actions, controller: _scroll, scene: (_, clear) => scene(clear), children: children);
    return SceneHome(title: 'Jobs', height: 456, ink: ink.line, edge: SceneEdge.torn, actions: actions, controller: _scroll, headline: headline, scene: scene(SceneTitle.clearOf(context, title)), children: children);
  }
}

/// A headline that passes upwards into the next one.
class _KeyedTitle extends StatelessWidget {
  const _KeyedTitle(this.child);
  final SceneTitle child;

  @override
  Widget build(BuildContext context) => IgnorePointer(child: Swap(child: KeyedSubtree(key: ValueKey('${child.above}${child.line}'), child: child)));
}

/// The card of the pin you tapped.
class _Card extends StatelessWidget {
  const _Card(this.job, {required this.onOpen, required this.onTake});
  final Job job;
  final VoidCallback onOpen, onTake;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Press(onTap: onOpen, give: .98, child: SlipHero(id: '${LinkKind.job}-${job.id}', child: JobSlip(job, compact: true, lift: 1.4))),
        const SizedBox(height: 14),
        if (job.assigneeId == null)
          IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(child: CampusButton('Take it', icon: Icons.front_hand_rounded, onTap: onTake)),
            const SizedBox(width: 10),
            Expanded(child: CampusButton('Open the card', tone: Tone.quiet, onTap: onOpen)),
          ]))
        else
          CampusButton(job.assigneeId == context.me.id && job.status == JobStatus.started ? 'Carry on' : 'Open the card', icon: Icons.arrow_forward_rounded, onTap: onOpen),
      ]);
}

/// One open job. The tile on the left shows it on the plan.
class _JobRow extends StatelessWidget {
  const _JobRow(this.job, {required this.now, required this.rule, required this.onTap, required this.onPin, this.onTake});
  final Job job;
  final DateTime now;
  final bool rule;
  final VoidCallback onTap, onPin;
  final VoidCallback? onTake;

  @override
  Widget build(BuildContext context) {
    final ink = PlanInk.of(context);
    final who = context.campus.people.find(job.assigneeId);
    final mine = who?.id == context.me.id;
    return CampusRow(
      title: job.title,
      sub: '${job.place}, ${mine || who == null ? 'asked ${Fmt.ago(job.raisedAt, now)}' : 'with ${who.first}'}',
      leading: Press(onTap: onPin, give: .9, label: 'Show ${job.title} on the plan', child: JobTile(job.kind, paper: ink.paper, color: mine ? ink.mark : ink.line)),
      trailing: onTake != null
          ? CampusButton('Take it', small: true, wide: false, tone: Tone.quiet, onTap: onTake)
          : (job.status == JobStatus.started ? const Pill('Begun', tone: PillTone.bloom, icon: Icons.handyman_rounded) : (job.urgent ? const Pill('Urgent', tone: PillTone.bad, icon: Icons.priority_high_rounded) : null)),
      onTap: onTap,
      rule: rule,
    );
  }
}

/// One that is behind you, with the petals it earned.
class _DoneRow extends StatelessWidget {
  const _DoneRow(this.job, {required this.now, required this.rule, required this.onTap});
  final Job job;
  final DateTime now;
  final bool rule;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => CampusRow(
        title: job.title,
        sub: '${job.place}, ${job.doneAt == null ? 'done' : Fmt.day(job.doneAt!, now).toLowerCase()}. ${job.rating == null ? '${context.campus.people.byId(job.raisedBy).first} has not tried it yet' : PetalRating.words[job.rating!]}',
        leading: job.rating == null ? const SizedBox(width: 48, height: 48, child: Icon(Icons.hourglass_empty_rounded, size: 24)) : IgnorePointer(child: PetalRating(value: job.rating!, size: 48)),
        onTap: onTap,
        rule: rule,
      );
}
