import '../../../core/core.dart';
import 'crew_scene.dart';
import 'job_card.dart';
import 'job_deck.dart';

/// The page of one repair nobody has started on. The warden gives the card to
/// one of the crew, or takes it back and gives it to somebody else.
class GivePage extends StatefulWidget {
  const GivePage(this.id, {super.key});
  final String id;

  @override
  State<GivePage> createState() => _GivePageState();
}

class _GivePageState extends State<GivePage> {
  final _scene = GlobalKey();
  int? _over;

  /// Whether the card was taken back to give it to somebody else.
  bool _again = false;

  @override
  Widget build(BuildContext context) {
    final job = context.watch<JobStore>().all.where((j) => j.id == widget.id).firstOrNull;
    if (job == null) {
      return const GonePage(
        title: 'Job card',
        line: 'This card is not in the box any more.',
        action: 'See all repairs',
        link: AppLink(LinkKind.job),
      );
    }
    final c = context.campus;
    final crew = crewOf(c);
    final by = c.people.byId(job.raisedBy), who = c.people.find(job.assigneeId);
    final asks = job.status == JobStatus.raised || _again;
    final headline = SceneTitle(
      switch (job.status) {
        _ when asks => 'Who fixes it?',
        JobStatus.assigned => '${who?.first ?? 'Someone'} has it',
        JobStatus.started => '${who?.first ?? 'Someone'} is on it',
        _ => 'It is fixed',
      },
      above: job.place,
      below: asks
          ? 'Pull the card up to one of them'
          : '${job.title}${job.urgent ? ', urgent' : ''}',
      ink: Colors.white,
      size: 30,
    );
    CrewLayout? layout() => switch (_scene.currentContext?.findRenderObject()) {
      final RenderBox box => CrewLayout(
        box.size,
        SceneTitle.clearOf(context, headline),
        crew.length,
      ),
      _ => null,
    };
    RenderBox box() => _scene.currentContext!.findRenderObject()! as RenderBox;
    return ScenePage(
      title: job.title,
      headline: headline,
      edge: SceneEdge.flat,
      scene: (_, clear) => KeyedSubtree(
        key: _scene,
        child: CrewScene(crew: crew, clear: clear, reaching: _over),
      ),
      children: [
        const SizedBox(height: 16),
        Resize(
          child: Swap(
            alignment: Alignment.topCenter,
            child: asks
                ? JobDeck(
                    jobs: [job],
                    crew: crew,
                    over: (at) => layout()?.at(box().globalToLocal(at)),
                    onOver: (i) => setState(() => _over = i),
                    handOf: (i) => box().localToGlobal(layout()!.hand(i)),
                    nailOf: (i) => box().localToGlobal(layout()!.sheet(i)),
                    onGive: (job, to, urgent) {
                      context.campus.jobs.assign(job.id, to.id, urgent: urgent);
                      setState(() => _again = false);
                    },
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SlipHero(
                        id: '${LinkKind.job}-${job.id}',
                        child: JobCard(job, urgent: job.urgent),
                      ),
                      const SizedBox(height: 22),
                      Hands([
                        Hand(by, 'Asked', job.raisedAt),
                        if (!job.took) Hand(context.me, 'Gave it out', job.assignedAt),
                        if (who != null) Hand(who, 'Fixes it', job.doneAt),
                      ]),
                      const SizedBox(height: 18),
                      if (job.open && job.assigneeId == Cast.fixer)
                        Handoff(
                          to: Role.facilities,
                          doing: 'to fix it',
                          link: AppLink(LinkKind.job, job.id),
                        ),
                      if (job.status == JobStatus.assigned) ...[
                        const SizedBox(height: 8),
                        CampusButton(
                          'Give it to someone else',
                          tone: Tone.ghost,
                          onTap: () => setState(() => _again = true),
                        ),
                      ],
                    ],
                  ),
          ),
        ),
        const SizedBox(height: 14),
        CampusRow(
          leading: FaceAvatar.of(by, size: 44),
          title: by.name,
          sub: 'Asked ${Fmt.dayTimeIn(job.raisedAt, context.watchNow())}',
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              RoundButton(
                Icons.call_rounded,
                label: 'Call ${by.first}',
                onTap: () => context.call(by),
              ),
              const SizedBox(width: 8),
              RoundButton(
                Icons.chat_bubble_rounded,
                label: 'Write to ${by.first}',
                onTap: () => context.writeTo(by),
              ),
            ],
          ),
          onTap: () => context.showPerson(by),
          rule: false,
        ),
      ],
    );
  }
}
