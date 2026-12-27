import '../../../core/core.dart';
import '../plan/plan_ink.dart';
import 'bench.dart';
import 'parts_used.dart';

/// One repair, seen by the person who does it: what is broken, who asked, the
/// parts it takes, and the bolt that finishes it.
class JobPage extends StatefulWidget {
  const JobPage(this.id, {super.key});
  final String id;

  @override
  State<JobPage> createState() => _JobPageState();
}

class _JobPageState extends State<JobPage> {
  final _bench = GlobalKey<BenchState>();
  final _scroll = PageScroll();

  /// Keys for the buttons that call and write to whoever asked. With them a
  /// button survives when the row around it is rebuilt under a thumb.
  final _call = GlobalKey(), _write = GlobalKey();
  final _note = TextEditingController();
  final _used = <String, int>{};

  /// Whether the spanner is turning by itself, after a tap on the button.
  bool _turning = false;

  JobStore get _store => context.campus.jobs;

  @override
  void dispose() {
    _note.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _finish(Job job) {
    if (!job.open) return;
    FocusScope.of(context).unfocus();
    setState(() => _turning = false);
    _store.finish(
      job.id,
      note: _note.text.trim(),
      used: {
        for (final MapEntry(:key, :value) in _used.entries)
          if (value > 0) key: value,
      },
    );
  }

  /// Scrolls up to the bolt and tightens it. The job is finished once it seats.
  void _done() {
    setState(() => _turning = true);
    context.calm
        ? _scroll.jumpTo(0)
        : _scroll.animateTo(0, duration: Moves.brisk, curve: Moves.ease);
    _bench.currentState?.tighten();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<JobStore>();
    final job = store.all.where((j) => j.id == widget.id).firstOrNull;
    if (job == null) {
      return const GonePage(
        title: 'Job card',
        line: 'This card is not in the box any more.',
        action: 'See all jobs',
        link: AppLink(LinkKind.job),
      );
    }
    final now = context.watchNow();
    final people = context.campus.people;
    final asker = people.byId(job.raisedBy);
    final mine = job.assigneeId == context.me.id;
    final ink = PlanInk.of(context);
    final (line, below) = switch (job.status) {
      JobStatus.raised => (job.title, 'Free to pick up'),
      _ when !mine && job.open => (job.title, jobLine(job, people)),
      JobStatus.assigned when job.cameBack => (job.title, 'Still broken, ${asker.first} tried it'),
      JobStatus.assigned => (
        job.title,
        job.detail.isEmpty ? 'Asked ${Fmt.ago(job.raisedAt, now)}' : job.detail,
      ),
      JobStatus.started => ('Turn the bolt', 'Note the parts first, then tighten it.'),
      JobStatus.done => ('It works again', '${asker.first} tries it now'),
      JobStatus.confirmed => ('It works again', '${asker.first} has tried it'),
    };
    final headline = SceneTitle(
      line,
      above: '${job.urgent && job.open ? 'Urgent, ' : ''}${job.place}',
      below: below,
      ink: ink.line,
      size: 30,
    );
    return ScenePage(
      title: job.title,
      headline: headline,
      ink: ink.line,
      edge: SceneEdge.torn,
      height: 424,
      picture: 236,
      controller: _scroll,
      scene: (context, clear) =>
          Bench(key: _bench, clear: clear, job: job, mine: mine, onTight: () => _finish(job)),
      footer: switch (job.status) {
        JobStatus.raised => CampusButton(
          'Take it',
          icon: Icons.front_hand_rounded,
          onTap: () => store.take(job.id, context.me.id),
        ),
        JobStatus.assigned when mine => CampusButton(
          'Start',
          icon: Icons.handyman_rounded,
          onTap: () {
            Buzz.tap(context);
            store.start(job.id);
          },
        ),
        JobStatus.started when mine => CampusButton(
          'Done',
          icon: Icons.check_rounded,
          onTap: _turning ? null : _done,
        ),
        _ => null,
      },
      children: [
        const SizedBox(height: 16),
        SlipHero(id: '${LinkKind.job}-${job.id}', child: JobSlip(job)),
        Resize(
          child: Swap(
            child: Column(
              key: ValueKey(job.status),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (mine && job.status == JobStatus.started) ...[
                  const SectionHead('Parts from the store'),
                  PartsUsed(
                    kind: job.kind,
                    stock: store.parts,
                    used: _used,
                    onChanged: (part, n) => setState(() => _used[part] = n),
                  ),
                  const SectionHead('A note for the card'),
                  _Notes(kind: job.kind, note: _note),
                ],
                if (mine && !job.open) ..._after(job, asker),
              ],
            ),
          ),
        ),
        const SectionHead('Who asked'),
        CampusRow(
          title: asker.name,
          sub: '${job.place}, ${Fmt.ago(job.raisedAt, now)}',
          leading: FaceAvatar.of(asker, size: 48),
          rule: false,
          onTap: () => context.showPerson(asker),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              RoundButton(
                Icons.call_rounded,
                key: _call,
                label: 'Call ${asker.first}',
                onTap: () => context.call(asker),
              ),
              const SizedBox(width: 8),
              RoundButton(
                Icons.edit_rounded,
                key: _write,
                label: 'Write to ${asker.first}',
                onTap: () => context.writeTo(asker),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// What a finished job shows: the petals it was given, or who has to try the
  /// repair first.
  List<Widget> _after(Job job, Person asker) {
    final h = context.hues;
    if (job.rating case final petals?) {
      return [
        const SizedBox(height: 26),
        Row(
          children: [
            PetalRating(value: petals, size: 92),
            const SizedBox(width: 18),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(PetalRating.words[petals], style: T.title.size(23)),
                  Text(
                    '${Fmt.plural(petals, 'petal')} out of 5 from ${asker.first}',
                    style: T.body.tint(h.inkSoft),
                  ),
                ],
              ),
            ),
          ],
        ),
      ];
    }
    final role = Cast.roleOf(asker.id);
    return [
      const SizedBox(height: 22),
      if (role != null)
        Handoff(to: role, doing: 'to try it', link: AppLink(LinkKind.job, job.id))
      else
        Text(
          '${asker.first} has a message to try it. The petals come back to this card.',
          style: T.body.tint(h.inkSoft),
        ),
    ];
  }
}

/// The note on what was done: ready sentences to tap, and a field for your own.
class _Notes extends StatelessWidget {
  const _Notes({required this.kind, required this.note});
  final JobKind kind;
  final TextEditingController note;

  static const _ready = {
    JobKind.water: ['New washer.', 'Pipe cleaned.', 'Thermostat reset.'],
    JobKind.power: ['New tube.', 'New capacitor.', 'Loose wire fixed.'],
    JobKind.furniture: ['New bolt.', 'Glued and clamped.', 'Swapped for a good one.'],
    JobKind.network: ['New cable.', 'Router restarted.', 'Moved the router.'],
    JobKind.cleaning: ['Swept and washed.', 'Bin emptied.', 'Cobwebs gone.'],
    JobKind.other: ['Oiled.', 'New hinge.', 'Tightened.'],
    JobKind.bus: ['New one fitted.', 'Filled up.', 'Tightened.'],
    JobKind.grounds: ['New board.', 'New bulb.', 'Set in cement.'],
  };

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: note,
    builder: (context, _) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ChoiceWrap(
          options: {for (final s in _ready[kind]!) s: s},
          isOn: (s) => note.text.contains(s),
          onTap: (s) {
            Buzz.tick(context);
            final rest = note.text.replaceFirst(s, '').replaceAll('  ', ' ').trim();
            note.text = note.text.contains(s) ? rest : '$rest $s'.trim();
          },
        ),
        const SizedBox(height: 14),
        CampusField(
          label: 'In your own words',
          controller: note,
          lines: 2,
          hint: 'What was wrong, what you did',
        ),
      ],
    ),
  );
}
