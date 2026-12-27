import '../../../core/core.dart';
import '../kite/ward_day.dart';

/// The page of one visit to the doctor: when it is or was, and what the doctor
/// wrote afterwards.
class DoctorPage extends StatelessWidget {
  const DoctorPage(this.id, {super.key});
  final String id;

  @override
  Widget build(BuildContext context) {
    final health = context.watch<HealthStore>();
    if (!context.campus.has(AppLink(LinkKind.visit, id))) {
      return const GonePage(
        title: 'Visit',
        line: 'This visit is not on the list any more.',
        action: 'See all visits',
        link: AppLink(LinkKind.visit),
      );
    }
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
          Text(
            v.restDays > 0 ? 'Resting until ${Fmt.dayIn(v.restUntil, now)}' : 'No rest needed',
            style: T.heading,
          ),
          const SizedBox(height: 4),
          Text(
            [
              if (v.temperature case final t?) 'Temperature ${t.toStringAsFixed(1)} °C.',
              if (v.medicines.isEmpty) 'No medicine given.',
              if (v.restDays > 0)
                '${warden.first} knows, and the registers say excused until then.',
            ].join(' '),
            style: T.body.tint(context.hues.inkSoft),
          ),
        ] else ...[
          SlipNote(
            paper: Paper.mint,
            icon: Icons.medical_services_rounded,
            title: University.clinic,
            line: '${v.reason}. ${Fmt.dayTime(v.at, now)}',
            figure: '${v.token}',
          ),
          const SizedBox(height: 20),
          Text(
            v.status == VisitStatus.cancelled
                ? 'Nothing was written down.'
                : '${doctor.styled} writes a note after the visit. It opens here.',
            style: T.body.size(16.5),
          ),
        ],
        const SizedBox(height: 24),
        CampusButton(
          'Write to $name',
          icon: Icons.chat_bubble_rounded,
          onTap: () => context.writeTo(context.ward),
        ),
        const SizedBox(height: 10),
        CampusButton(
          'Write to ${warden.styled}',
          tone: Tone.quiet,
          onTap: () => context.writeTo(warden),
        ),
      ],
    );
  }
}

/// How the student is, as far as the health centre knows, in one sentence.
String healthLine(HealthStore health, Person ward, DateTime now) {
  final visits = health.of(ward.id)..sort((a, b) => b.at.compareTo(a.at));
  final ahead = visits
      .where((v) => v.status != VisitStatus.done && v.status != VisitStatus.cancelled)
      .lastOrNull;
  final last = visits.where((v) => v.status == VisitStatus.done).firstOrNull;
  final rest = health.restNote(ward.id, now);
  return switch (ahead?.status) {
    VisitStatus.inRoom => '${ward.first} is with the doctor now.',
    VisitStatus.waiting => '${ward.first} is waiting for the doctor, token ${ahead!.token}.',
    VisitStatus.booked => '${ward.first} sees the doctor ${Fmt.dayTimeIn(ahead!.at, now)}.',
    _ when rest != null => 'Resting until ${Fmt.dayIn(rest.restUntil, now)}.',
    _ =>
      last == null
          ? 'Never been to the doctor here.'
          : 'Well, as far as ${University.clinic} knows. The last visit was ${Fmt.dayIn(last.at, now)}.',
  };
}

/// What every doctor has to know about the student, and every visit, newest
/// first.
class DoctorList extends StatelessWidget {
  const DoctorList({super.key});

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final now = context.watchNow();
    final ward = context.ward, name = ward.first;
    final health = context.watch<HealthStore>();
    final visits = health.of(ward.id)..sort((a, b) => b.at.compareTo(a.at));
    final doctor = context.campus.people.persona(Role.health);
    return CampusPage(
      title: '$name’s health',
      lead: healthLine(health, ward, now),
      footer: CampusButton(
        'Write to ${doctor.styled}',
        icon: Icons.chat_bubble_rounded,
        onTap: () => context.writeTo(doctor),
      ),
      children: [
        if (ward.blood case final blood?)
          CampusRow(
            leading: SizedBox(
              width: 46,
              child: Center(child: Text(blood, style: T.figure.size(28).tint(h.bad))),
            ),
            title: 'Blood group',
            sub: 'It is on the card too, for emergencies',
          ),
        CampusRow(
          leading: SizedBox(
            width: 46,
            child: Icon(
              ward.allergies.isEmpty ? Icons.check_circle_rounded : Icons.warning_amber_rounded,
              size: 28,
              color: ward.allergies.isEmpty ? h.good : h.warn,
            ),
          ),
          title: ward.allergies.isEmpty
              ? 'No allergies on file'
              : 'Allergic to ${Fmt.list([for (final a in ward.allergies) a.toLowerCase()])}',
          sub: ward.allergies.isEmpty
              ? 'If you know of one, tell the doctor'
              : 'The doctor sees it first, and the canteen warns $name',
          rule: false,
        ),
        const SectionHead('Visits to the doctor'),
        if (visits.isEmpty)
          Text('If $name sees the doctor, the note opens here.', style: T.body.tint(h.inkSoft))
        else
          for (final v in visits)
            Padding(
              key: ValueKey(v.id),
              padding: const EdgeInsets.only(bottom: 12),
              child: Press(
                onTap: () => context.openLink(AppLink(LinkKind.visit, v.id)),
                give: .98,
                child: SlipNote(
                  paper: Paper.mint,
                  icon: Icons.medical_services_rounded,
                  title: v.reason,
                  line: v.note ?? Fmt.dayTime(v.at, now),
                  figure: Fmt.dayMonth(v.at),
                ),
              ),
            ),
      ],
    );
  }
}
