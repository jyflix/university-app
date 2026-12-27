import '../../../core/core.dart';
import '../../shared/requests/repairs/job_form.dart';
import 'crew_scene.dart';
import 'give_page.dart';
import 'job_card.dart';
import 'job_deck.dart';

/// Repairs of the house: new cards to give out, the ones being worked on, and
/// how the finished ones were rated. The other buildings come last.
class RepairsPage extends StatefulWidget {
  const RepairsPage({super.key});

  @override
  State<RepairsPage> createState() => _RepairsPageState();
}

class _RepairsPageState extends State<RepairsPage> {
  final _scene = GlobalKey();
  int? _over;

  @override
  Widget build(BuildContext context) {
    final jobs = context.watch<JobStore>();
    final crew = crewOf(context.campus);
    final raised = toGive(jobs);
    final house = [
      for (final j in jobs.all)
        if (inHouse(j)) j,
    ];
    final going = [
      for (final j in house)
        if (j.status == JobStatus.assigned || j.status == JobStatus.started) j,
    ];
    final fixed = [
      for (final j in house)
        if (j.status == JobStatus.done) j,
    ];
    final n = raised.length;
    final headline = SceneTitle(
      switch (n) {
        0 => 'All given out',
        1 => 'One new card',
        _ => '$n new cards',
      },
      above: 'Repairs',
      below: switch (n) {
        0 =>
          going.isEmpty
              ? 'Nothing is broken in the house'
              : '${going.length} being worked on in the house',
        1 => 'Pull it up to whoever should fix it',
        _ => 'Pull a card up to whoever should fix it',
      },
      ink: Colors.white,
      oneLine: true,
    );
    final children = [
      const SizedBox(height: 16),
      Resize(
        child: Swap(
          child: n > 0
              ? JobDeck(
                  jobs: raised,
                  crew: crew,
                  over: (at) => _layout(context, headline, crew.length)?.at(_local(at)),
                  onOver: (i) => setState(() => _over = i),
                  handOf: (i) => _global(_layout(context, headline, crew.length)!.hand(i)),
                  nailOf: (i) => _global(_layout(context, headline, crew.length)!.sheet(i)),
                  onGive: (job, to, urgent) => _give(context, job, to, urgent),
                )
              : Text(
                  'No new repairs. When someone asks for one, the card lies here.',
                  style: T.body.size(16.5).tint(context.hues.inkSoft),
                ),
        ),
      ),
      SlipList(LinkKind.job, title: 'Being fixed', [
        for (final j in going) (j.id, JobSlip(j, compact: true)),
      ]),
      SlipList(LinkKind.job, title: 'Fixed, not checked yet', [
        for (final j in fixed) (j.id, JobSlip(j, compact: true)),
      ]),
      const SectionHead('The crew'),
      for (final (i, p) in crew.indexed) _CrewRow(p, rule: i < crew.length - 1),
      _Elsewhere([
        for (final j in jobs.all)
          if (!inHouse(j) && j.status != JobStatus.raised && j.status != JobStatus.confirmed) j,
      ]),
      _Rated([
        for (final j in house)
          if (j.rating != null) j,
      ]),
      const SizedBox(height: 26),
      Builder(
        builder: (sheet) => CampusButton(
          'Ask for a repair',
          icon: Icons.handyman_rounded,
          tone: Tone.quiet,
          onTap: () => sheet.pushPaper(const JobForm(after: GivePage.new), paper: Paper.buff),
        ),
      ),
    ];
    return SceneHome(
      title: 'Repairs',
      headline: headline,
      edge: SceneEdge.flat,
      // Card and buttons fit below it on a normal phone.
      height: 400,
      scene: KeyedSubtree(
        key: _scene,
        child: CrewScene(crew: crew, clear: SceneTitle.clearOf(context, headline), reaching: _over),
      ),
      children: children,
    );
  }

  RenderBox? get _box => _scene.currentContext?.findRenderObject() as RenderBox?;
  Offset _local(Offset at) => _box?.globalToLocal(at) ?? Offset.zero;
  Offset _global(Offset at) => _box?.localToGlobal(at) ?? Offset.zero;
  CrewLayout? _layout(BuildContext context, Widget headline, int crew) => switch (_box?.size) {
    final size? => CrewLayout(size, SceneTitle.clearOf(context, headline), crew),
    _ => null,
  };

  void _give(BuildContext context, Job job, Person to, bool urgent) {
    context.campus.jobs.assign(job.id, to.id, urgent: urgent);
    say(
      context,
      '${to.first} has the card for ${job.place}',
      icon: Icons.handyman_rounded,
      paper: Paper.buff,
    );
  }
}

class _CrewRow extends StatelessWidget {
  const _CrewRow(this.person, {required this.rule});
  final Person person;
  final bool rule;

  @override
  Widget build(BuildContext context) {
    final mine = context.campus.jobs.assignedTo(person.id);
    final open = mine.where((j) => j.open).length;
    final marks = [for (final j in mine) ?j.rating];
    final mean = marks.isEmpty ? null : marks.reduce((a, b) => a + b) / marks.length;
    return CampusRow(
      leading: FaceAvatar.of(person, size: 46),
      title: person.name,
      sub: '${person.title}. ${open == 0 ? 'Free now' : Fmt.plural(open, 'open card')}',
      trailing: mean == null
          ? null
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(mean.toStringAsFixed(mean == mean.roundToDouble() ? 0 : 1), style: T.figure),
                const SizedBox(width: 3),
                Text('of 5', style: T.small.tint(context.hues.inkSoft)),
              ],
            ),
      onTap: () => context.showPerson(person),
      rule: rule,
    );
  }
}

/// What the crew does in the other buildings, so that the warden sees who is
/// busy already.
class _Elsewhere extends StatelessWidget {
  const _Elsewhere(this.jobs);
  final List<Job> jobs;

  @override
  Widget build(BuildContext context) {
    if (jobs.isEmpty) return const SizedBox.shrink();
    String who(Job j) => context.campus.people.find(j.assigneeId)?.first ?? 'The crew';
    return GlideColumn(
      children: [
        const SectionHead('Elsewhere on campus'),
        for (final (i, j) in jobs.indexed)
          CampusRow(
            key: ValueKey(j.id),
            leading: SizedBox(
              width: 56,
              child: Center(child: ThingPicture(j, height: j.kind.wide > 120 ? 36 : 44)),
            ),
            title: j.title,
            sub:
                '${j.place}. ${switch (j.status) {
                  JobStatus.started => '${who(j)} is on it',
                  JobStatus.done => '${who(j)} fixed it',
                  _ => '${who(j)} has the card',
                }}',
            trailing: Icon(Icons.chevron_right_rounded, color: context.hues.inkFaint),
            onTap: () => context.openLink(AppLink(LinkKind.job, j.id)),
            rule: i < jobs.length - 1,
          ),
      ],
    );
  }
}

/// Finished repairs with the rating from whoever reported them, five at most.
class _Rated extends StatelessWidget {
  const _Rated(this.jobs);
  final List<Job> jobs;

  @override
  Widget build(BuildContext context) {
    if (jobs.isEmpty) return const SizedBox.shrink();
    final people = context.campus.people;
    return GlideColumn(
      children: [
        const SectionHead('What people thought'),
        for (final (i, j) in jobs.take(5).indexed)
          CampusRow(
            key: ValueKey(j.id),
            leading: SizedBox(
              width: 56,
              child: Center(child: ThingPicture(j, height: j.kind.wide > 120 ? 36 : 44)),
            ),
            title: '${j.title}, ${j.place}',
            sub:
                '${PetalRating.words[j.rating!]}, says ${people.byId(j.raisedBy).first} about ${people.find(j.assigneeId)?.first ?? 'the crew'}',
            trailing: SizedBox.square(
              dimension: 48,
              child: FittedBox(child: PetalRating(value: j.rating!, size: 60)),
            ),
            onTap: () => context.openLink(AppLink(LinkKind.job, j.id)),
            rule: i < jobs.length - 1 && i < 4,
          ),
      ],
    );
  }
}
