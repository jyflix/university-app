import '../../../core/core.dart';
import '../queue/patient_file.dart';
import '../queue/waited.dart';
import 'note_form.dart';
import 'receivers.dart';

/// The page of one visit. What it shows depends on the status: whoever is still
/// to come, the form for the note, or the finished note.
class VisitPage extends StatelessWidget {
  const VisitPage(this.id, {super.key});
  final String id;

  @override
  Widget build(BuildContext context) {
    final visit = context.watch<HealthStore>().visits.where((v) => v.id == id).firstOrNull;
    if (visit == null) {
      return const GonePage(
        title: 'That visit is gone',
        line: 'It is not on the list any more.',
        action: 'See the queue',
        link: AppLink(LinkKind.visit),
      );
    }
    return switch (visit.status) {
      VisitStatus.inRoom => NoteForm(visit),
      VisitStatus.done => _Written(visit),
      _ => _Coming(visit),
    };
  }
}

/// A visit that is booked, waiting on the bench, or cancelled.
class _Coming extends StatelessWidget {
  const _Coming(this.visit);
  final Visit visit;

  @override
  Widget build(BuildContext context) {
    final health = context.watch<HealthStore>();
    final now = context.watchNow();
    final who = context.campus.people.byId(visit.personId);
    final inside = health.inRoom;
    final waiting = visit.status == VisitStatus.waiting,
        booked = visit.status == VisitStatus.booked;
    return CampusPage(
      title: waiting ? 'Token ${visit.token}' : (booked ? 'Booked' : 'Cancelled'),
      lead: waiting
          ? '${who.first} is on the bench, ${waitedLine(visit, now)}.'
          : (booked
                ? '${who.first} comes ${Fmt.dayTimeIn(visit.at, now)}.'
                : '${who.first} is not coming after all.'),
      footer: !waiting && !booked
          ? null
          : booked
          ? CampusButton(
              'They are here',
              icon: Icons.event_seat_rounded,
              onTap: () => context.campus.health.arrive(visit.id),
            )
          : inside == null
          ? CampusButton(
              'Call ${who.first} in',
              icon: Icons.meeting_room_rounded,
              onTap: () {
                context.campus.health.callNext(visit.id);
                Navigator.of(context).popUntil((r) => r.isFirst);
              },
            )
          : CampusButton(
              'Finish ${context.campus.people.byId(inside.personId).first}’s note first',
              tone: Tone.quiet,
              onTap: () => context.openLink(AppLink(LinkKind.visit, inside.id)),
            ),
      children: [
        const SizedBox(height: 6),
        PatientFile(visit),
        if (waiting || booked) ...[
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: CampusButton(
                  'Write',
                  icon: Icons.chat_bubble_outline_rounded,
                  small: true,
                  tone: Tone.quiet,
                  onTap: () => context.writeTo(who),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: CampusButton(
                  'Take off the list',
                  small: true,
                  tone: Tone.quiet,
                  onTap: () {
                    context.campus.health.cancel(visit.id, by: context.me.id);
                    say(context, '${who.first} is off the list, and knows it');
                  },
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// The note as it was signed, and who got it.
class _Written extends StatelessWidget {
  const _Written(this.visit);
  final Visit visit;

  @override
  Widget build(BuildContext context) {
    final health = context.watch<HealthStore>();
    final people = context.campus.people;
    final who = people.byId(visit.personId);
    final next = health.queue.firstOrNull;
    final names = [
      for (final r in receiversOf(context.campus, who, restDays: visit.restDays)) r.who.first,
    ];
    return CampusPage(
      title: '${who.first}’s note',
      lead: '${Fmt.list(names)} ${names.length == 1 ? 'has' : 'have'} it.',
      footer: health.inRoom == null && next != null && sameDay(visit.seenAt!, context.watchNow())
          ? CampusButton(
              'Next, please',
              icon: Icons.meeting_room_rounded,
              onTap: () {
                context.campus.health.callNext();
                Navigator.of(context).popUntil((r) => r.isFirst);
              },
            )
          : null,
      children: [
        const SizedBox(height: 6),
        SlipHero(id: '${LinkKind.visit}-${visit.id}', child: RestSlip(visit)),
        if (visit.temperature case final t?) ...[
          const SizedBox(height: 16),
          Fact('Temperature', '${t.toStringAsFixed(1)} °C'),
        ],
        if (visit.personId == Cast.student) ...[
          const SizedBox(height: 16),
          Handoff(to: Role.student, doing: 'to rest', link: AppLink(LinkKind.visit, visit.id)),
        ],
      ],
    );
  }
}
