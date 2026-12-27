import '../../../../core/core.dart';
import 'job_form.dart';
import 'room_scene.dart';

/// Everything I asked to have repaired, as a room where it is still broken.
class MyRepairs extends StatelessWidget {
  const MyRepairs({super.key});

  @override
  Widget build(BuildContext context) {
    final people = context.campus.people;
    final mine = context.watch<JobStore>().raisedBy(context.me.id);
    final going = [
      for (final j in mine)
        if (j.status != JobStatus.confirmed) j,
    ];
    final over = [
      for (final j in mine)
        if (j.status == JobStatus.confirmed) j,
    ];
    // Something to check comes before something to wait for.
    final onThings = <JobKind, Job>{};
    for (final j in going) {
      if (j.kind.outdoors) continue;
      if (onThings[j.kind] == null || j.status == JobStatus.done) onThings[j.kind] = j;
    }
    final check = going.where((j) => j.status == JobStatus.done).firstOrNull;
    final fixer = people.find((check ?? going.firstOrNull)?.assigneeId)?.first ?? 'Someone';
    final (line, below) = switch ((check, going)) {
      (final done?, _) => ('$fixer is finished', '${done.title}. See if it works.'),
      (_, [final one]) =>
        one.status == JobStatus.started
            ? ('$fixer is on it', '${one.title}, ${one.place}.')
            : ('One thing is broken', '${one.title}. ${jobLine(one, people)}.'),
      (_, []) => ('What is broken?', 'Touch it, and it goes on a job card.'),
      _ => ('${going.length} things are broken', 'Touch one to see who has it.'),
    };
    final ink = IndoorLight.of(context).ink;
    return ScenePage(
      title: 'Repairs',
      edge: SceneEdge.flat,
      ink: ink,
      headline: SceneTitle(line, above: 'Repairs', below: below, ink: ink),
      scene: (context, clear) => RepairRoom(
        clear: clear,
        jobs: onThings,
        onThing: (thing, kind) {
          final job = onThings[kind];
          job == null
              ? thing.push(JobForm(kind: kind))
              : thing.openLink(AppLink(LinkKind.job, job.id));
        },
      ),
      footer: Builder(
        builder: (button) => CampusButton(
          'Ask for a repair',
          icon: Icons.handyman_rounded,
          onTap: () => button.pushPaper(const JobForm(), paper: Paper.buff),
        ),
      ),
      children: [
        SlipList(LinkKind.job, title: 'Being looked after', top: 22, [
          for (final j in going) (j.id, JobSlip(j, compact: true)),
        ]),
        SlipList(LinkKind.job, title: 'Fixed', top: going.isEmpty ? 22 : Gap.section, [
          for (final j in over) (j.id, JobSlip(j, compact: true)),
        ]),
        if (mine.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 26),
            child: Text(
              'No repairs yet. Touch the thing that gives you trouble, or fill in a job card below. ${people.persona(Role.warden).first} finds someone to fix it.',
              style: T.body.size(16.5).tint(context.hues.inkSoft),
            ),
          ),
      ],
    );
  }
}
