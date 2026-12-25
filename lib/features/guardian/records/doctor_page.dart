import '../../../core/core.dart';
import '../kite/ward_day.dart';

/// What the doctor wrote after one visit.
class DoctorPage extends StatelessWidget {
  const DoctorPage(this.id, {super.key});
  final String id;

  @override
  Widget build(BuildContext context) {
    final health = context.watch<HealthStore>();
    if (!context.campus.has(AppLink(LinkKind.visit, id))) return const GonePage(title: 'Visit', line: 'This visit is not on the list any more.', action: 'See all visits', link: AppLink(LinkKind.visit));
    final v = health.visit(id);
    final now = context.watchNow();
    final name = context.ward.first;
    final warden = context.campus.people.persona(Role.warden);
    final doctor = context.campus.people.persona(Role.health);
    final done = v.status == VisitStatus.done;
    return CampusPage(
      title: switch (v.status) {
        VisitStatus.booked => '$name will see the doctor',
        VisitStatus.waiting => '$name is waiting',
        VisitStatus.inRoom => 'With the doctor now',
        VisitStatus.done => v.restDays > 0 ? '$name needs rest' : '$name saw the doctor',
        VisitStatus.cancelled => 'Visit cancelled',
      },
      children: [
        const SizedBox(height: 8),
        if (done) ...[
          Unfold(child: RestSlip(v)),
          const SizedBox(height: 22),
          Text(v.restDays > 0 ? 'Resting until ${Fmt.dayIn(DateTime(v.seenAt!.year, v.seenAt!.month, v.seenAt!.day + v.restDays), now)}' : 'No rest needed', style: T.heading),
          const SizedBox(height: 4),
          Text(
            [
              if (v.temperature case final t?) 'Temperature ${t.toStringAsFixed(1)} °C.',
              if (v.medicines.isEmpty) 'No medicine given.',
              if (v.restDays > 0) 'The teachers and ${warden.first} can see this note.',
            ].join(' '),
            style: T.body.tint(context.hues.inkSoft),
          ),
        ] else ...[
          SlipNote(paper: Paper.mint, icon: Icons.medical_services_rounded, title: University.clinic, line: '${v.reason}. ${Fmt.dayTime(v.at, now)}', figure: '${v.token}'),
          const SizedBox(height: 20),
          Text(v.status == VisitStatus.cancelled ? 'Nothing was written down.' : '${doctor.styled} writes a note after the visit. It opens here.', style: T.body.size(16.5)),
        ],
        const SizedBox(height: 24),
        CampusButton('Write to $name', icon: Icons.chat_bubble_rounded, onTap: () => context.writeTo(context.ward)),
        const SizedBox(height: 10),
        CampusButton('Write to ${warden.styled}', tone: Tone.quiet, onTap: () => context.writeTo(warden)),
      ],
    );
  }
}

/// Every visit to the clinic, newest first.
class DoctorList extends StatelessWidget {
  const DoctorList({super.key});

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final visits = context.watch<HealthStore>().of(context.ward.id)..sort((a, b) => b.at.compareTo(a.at));
    return CampusPage(title: 'Visits to the doctor', children: [
      if (visits.isEmpty)
        EmptyState(title: 'No visits', line: 'If ${context.ward.first} sees the doctor, the note opens here.')
      else
        for (final v in visits)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Press(
              onTap: () => context.openLink(AppLink(LinkKind.visit, v.id)),
              give: .98,
              child: SlipNote(paper: Paper.mint, icon: Icons.medical_services_rounded, title: v.reason, line: v.note ?? Fmt.dayTime(v.at, now), figure: Fmt.dayMonth(v.at)),
            ),
          ),
    ]);
  }
}
