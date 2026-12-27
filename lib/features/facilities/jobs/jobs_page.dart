import '../../../core/core.dart';
import '../mains/mains_page.dart';
import '../plan/blueprint.dart';
import '../plan/glyphs.dart';
import '../plan/plan_ink.dart';
import 'order.dart';

/// The technician's home screen: the campus as a blueprint with a pin for every
/// open job, and below it the jobs, sorted by [inOrder].
class JobsPage extends StatefulWidget {
  const JobsPage({super.key});

  @override
  State<JobsPage> createState() => _JobsPageState();
}

class _JobsPageState extends State<JobsPage> {
  final _scroll = PageScroll();
  String? _picked;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _open(Job j) => context.openLink(AppLink(LinkKind.job, j.id));

  void _take(Job j) {
    Buzz.thud(context);
    context.campus.jobs.take(j.id, context.me.id);
    // Taken from the list, the job is also shown on the plan.
    if (_picked != j.id) _pick(j);
  }

  void _pick(Job? j) {
    setState(() => _picked = j?.id);
    // A pin can only be tapped while it shows, but a row can be far below.
    if (j != null && _scroll.hasClients && _scroll.offset > 0) {
      _scroll.animateTo(0, duration: const Duration(milliseconds: 400), curve: Moves.ease);
    }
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
    final done = [
      for (final j in store.assignedTo(me))
        if (!j.open) j,
    ]..sort((a, b) => (b.doneAt ?? b.raisedAt).compareTo(a.doneAt ?? a.raisedAt));
    final today = [
      for (final j in done)
        if (j.doneAt != null && DateUtils.isSameDay(j.doneAt, now)) j,
    ];
    // You are already at the job you have begun, so the way leads to another.
    final next = mine.where((j) => j.status != JobStatus.started).firstOrNull;
    final first = mine.firstOrNull;
    final picked = open.where((j) => j.id == _picked).firstOrNull;
    final shown = picked ?? first;
    final ink = PlanInk.of(context);
    // A short phone goes without the line below the headline, to leave more
    // room for the drawing.
    final short = MediaQuery.sizeOf(context).height < 740;
    final title = shown == null
        ? SceneTitle(
            free.isEmpty ? 'Nothing is broken' : 'Nothing on your list',
            above: 'Jobs',
            below: free.isEmpty
                ? 'As far as anyone has said'
                : '${Fmt.plural(free.length, 'job')} free to pick up',
            ink: ink.line,
            size: 32,
          )
        : SceneTitle(
            shown.title,
            above:
                '${picked != null ? '' : (shown.status == JobStatus.started ? 'In your hands, ' : 'First, ')}${shown.place}',
            below: short
                ? null
                : '${shown.urgent ? 'Urgent, asked' : 'Asked'} ${Fmt.ago(shown.raisedAt, now)} by ${context.campus.people.byId(shown.raisedBy).name}',
            ink: ink.line,
            size: short ? 27 : 32,
          );
    return SceneHome(
      title: 'Jobs',
      height: 470,
      picture: 240,
      ink: ink.line,
      edge: SceneEdge.torn,
      actions: [
        if (picked != null)
          SceneAction(Icons.zoom_out_map_rounded, 'Whole campus', () => _pick(null)),
      ],
      controller: _scroll,
      // The old headline leaves upwards as the next one comes in.
      headline: SceneHeadline(
        like: title,
        child: Swap(
          child: KeyedSubtree(key: ValueKey('${title.above}${title.line}'), child: title),
        ),
      ),
      scene: TweenAnimationBuilder(
        tween: Tween(end: SceneTitle.clearOf(context, title)),
        duration: context.motion(Moves.brisk),
        curve: Moves.ease,
        builder: (context, clear, _) => Blueprint(
          clear: clear,
          jobs: [...others, ...free, ...mine.reversed],
          next: next,
          here: here,
          picked: picked,
          onPick: _pick,
        ),
      ),
      children: [
        Resize(
          child: Swap(
            up: 60,
            child: picked == null
                ? const SizedBox(width: double.infinity)
                : Padding(
                    key: ValueKey(picked.id),
                    padding: const EdgeInsets.only(top: 12),
                    child: _Card(picked, onOpen: () => _open(picked), onTake: () => _take(picked)),
                  ),
          ),
        ),
        if (mine.isEmpty && free.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 30),
            child: EmptyState(
              title: 'No open jobs',
              line: 'When someone asks for a repair, its pin drops onto the plan.',
            ),
          )
        else ...[
          SectionHead(mine.isEmpty ? 'Yours' : 'Yours, in this order', top: 20),
          if (mine.isEmpty)
            Text('You have none. Pick one up below.', style: T.body.tint(context.hues.inkSoft)),
          for (final (i, j) in mine.indexed)
            _JobRow(
              j,
              key: ValueKey(j.id),
              now: now,
              rule: i < mine.length - 1,
              onTap: () => _open(j),
              onPin: () => _pick(j),
            ),
          if (free.isNotEmpty) ...[
            const SectionHead('Free to pick up'),
            for (final (i, j) in free.indexed)
              _JobRow(
                j,
                key: ValueKey(j.id),
                now: now,
                rule: i < free.length - 1,
                onTap: () => _open(j),
                onPin: () => _pick(j),
                onTake: () => _take(j),
              ),
          ],
        ],
        if (others.isNotEmpty) ...[
          const SectionHead('With someone else'),
          for (final (i, j) in others.indexed)
            _JobRow(
              j,
              key: ValueKey(j.id),
              now: now,
              rule: i < others.length - 1,
              onTap: () => _open(j),
              onPin: () => _pick(j),
            ),
        ],
        const _Mains(),
        if (done.isNotEmpty) ...[
          SectionHead(today.isEmpty ? 'Done lately' : 'Done today'),
          for (final (i, j) in (today.isEmpty ? done.take(4).toList() : today).indexed)
            _DoneRow(
              j,
              key: ValueKey(j.id),
              now: now,
              rule: i < (today.isEmpty ? done.take(4) : today).length - 1,
              onTap: () => _open(j),
            ),
        ],
      ],
    );
  }
}

/// The card of the pin you tapped.
class _Card extends StatelessWidget {
  const _Card(this.job, {required this.onOpen, required this.onTake});
  final Job job;
  final VoidCallback onOpen, onTake;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Press(
        onTap: onOpen,
        give: .98,
        child: SlipHero(
          id: '${LinkKind.job}-${job.id}',
          child: JobSlip(job, compact: true, lift: 1.4),
        ),
      ),
      const SizedBox(height: 14),
      Swap(
        up: 0,
        child: job.assigneeId == null
            ? IntrinsicHeight(
                key: const ValueKey('free'),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: CampusButton('Take it', icon: Icons.front_hand_rounded, onTap: onTake),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: CampusButton('Open the card', tone: Tone.quiet, onTap: onOpen),
                    ),
                  ],
                ),
              )
            : CampusButton(
                job.assigneeId == context.me.id && job.status == JobStatus.started
                    ? 'Carry on'
                    : 'Open the card',
                key: const ValueKey('taken'),
                icon: Icons.arrow_forward_rounded,
                onTap: onOpen,
              ),
      ),
    ],
  );
}

/// One open job. The tile on the left shows it on the plan.
class _JobRow extends StatefulWidget {
  const _JobRow(
    this.job, {
    super.key,
    required this.now,
    required this.rule,
    required this.onTap,
    required this.onPin,
    this.onTake,
  });
  final Job job;
  final DateTime now;
  final bool rule;
  final VoidCallback onTap, onPin;
  final VoidCallback? onTake;

  @override
  State<_JobRow> createState() => _JobRowState();
}

class _JobRowState extends State<_JobRow> {
  /// Keys for the two buttons in the row. With them a button survives when the
  /// row around it is rebuilt under a thumb.
  final _tile = GlobalKey(), _take = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final job = widget.job, now = widget.now;
    final ink = PlanInk.of(context);
    final who = context.campus.people.find(job.assigneeId);
    final mine = who?.id == context.me.id;
    return CampusRow(
      title: job.title,
      sub:
          '${job.place}, ${mine || who == null ? 'asked ${Fmt.ago(job.raisedAt, now)}' : 'with ${who.first}'}',
      leading: Press(
        key: _tile,
        onTap: widget.onPin,
        give: .9,
        label: 'Show ${job.title} on the plan',
        child: JobTile(job.kind, paper: ink.paper, color: mine ? ink.mark : ink.line),
      ),
      trailing: widget.onTake != null
          ? CampusButton(
              'Take it',
              key: _take,
              small: true,
              wide: false,
              tone: Tone.quiet,
              onTap: widget.onTake,
            )
          : (job.status == JobStatus.started
                ? const Pill('Begun', tone: PillTone.bloom, icon: Icons.handyman_rounded)
                : (job.urgent
                      ? const Pill('Urgent', tone: PillTone.bad, icon: Icons.priority_high_rounded)
                      : null)),
      onTap: widget.onTap,
      rule: widget.rule,
    );
  }
}

/// One finished job, with the petals it was given, or an hourglass until
/// whoever asked has tried the repair.
class _DoneRow extends StatelessWidget {
  const _DoneRow(this.job, {super.key, required this.now, required this.rule, required this.onTap});
  final Job job;
  final DateTime now;
  final bool rule;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => CampusRow(
    title: job.title,
    sub:
        '${job.place}, ${job.doneAt == null ? 'done' : Fmt.dayIn(job.doneAt!, now)}. ${job.rating == null ? '${context.campus.people.byId(job.raisedBy).first} has not tried it yet' : PetalRating.words[job.rating!]}',
    leading: job.rating == null
        ? const SizedBox(
            width: 48,
            height: 48,
            child: Icon(Icons.hourglass_empty_rounded, size: 24),
          )
        : IgnorePointer(child: PetalRating(value: job.rating!, size: 48)),
    onTap: onTap,
    rule: rule,
  );
}

/// The water, power and Wi-Fi that is off or will be, and the way to the
/// switches.
class _Mains extends StatelessWidget {
  const _Mains();

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final open = context.watch<OutageStore>().open;
    void go(String? place) => context.push(MainsPage(place: place ?? 'kaveri'));
    return GlideColumn(
      children: [
        SectionHead('Water, power and Wi-Fi', action: 'Switches', onAction: () => go(null)),
        if (open.isEmpty)
          Text('Everything runs, in every building.', style: T.body.tint(context.hues.inkSoft)),
        for (final (i, o) in open.indexed)
          CampusRow(
            key: ValueKey(o.id),
            leading: GlyphDisc(
              o.supply.icon,
              fill: o.isOff(now) ? context.hues.warnWash : null,
              ink: o.isOff(now) ? context.hues.warn : null,
            ),
            title: '${o.supply.gone} in ${University.place(o.placeId).name}',
            sub: o.isOff(now)
                ? 'Until ${Fmt.time(o.until)}. ${o.why}'
                : '${Fmt.day(o.from, now)}, ${Fmt.timeShort(o.from)} to ${Fmt.time(o.until)}. ${o.why}',
            trailing: Icon(Icons.chevron_right_rounded, color: context.hues.inkFaint),
            onTap: () => go(o.placeId),
            rule: i < open.length - 1,
          ),
      ],
    );
  }
}
