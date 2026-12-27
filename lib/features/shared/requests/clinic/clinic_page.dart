import '../../../../core/core.dart';
import '../others/item_page.dart';
import 'bench_scene.dart';
import 'visit_form.dart';

/// Neem House, seen from the bench. With [id] it follows one visit, from the
/// token to the doctor's note. Without, it shows the visit that is on, or how
/// full the bench is.
class ClinicPage extends StatefulWidget {
  const ClinicPage({super.key, this.id});
  final String? id;

  @override
  State<ClinicPage> createState() => _ClinicPageState();
}

class _ClinicPageState extends State<ClinicPage> {
  /// The visit on show. It stays when the visit ends, so that the doctor's note
  /// can be read here.
  late String? _id = widget.id;

  @override
  Widget build(BuildContext context) {
    final health = context.watch<HealthStore>();
    final now = context.watchNow();
    final mine = health.of(context.me.id);
    _id ??= mine.where((v) => v.open).firstOrNull?.id;
    final visit = _id == null ? null : health.visits.where((v) => v.id == _id).firstOrNull;
    if (visit == null && widget.id != null) return const DeadEnd(LinkKind.visit);
    final past = [
      for (final v in mine)
        if (!v.open && v.id != visit?.id) v,
    ];
    final doctor = context.campus.people.persona(Role.health);
    final ink = IndoorLight.of(context).ink;
    final (line, below) = _say(visit, health, doctor, now);
    final canSit = visit != null && visit.status == VisitStatus.booked && sameDay(visit.at, now);
    void sit() => health.arrive(visit!.id);
    return ScenePage(
      title: University.clinic,
      edge: SceneEdge.flat,
      height: 440,
      picture: 212,
      ink: ink,
      headline: SceneTitle(line, above: University.clinic, below: below, ink: ink, oneLine: true),
      scene: (context, clear) => BenchScene(
        clear: clear,
        mine: visit != null && visit.open ? visit : null,
        onSit: canSit ? sit : null,
      ),
      footer: switch (visit) {
        null || Visit(status: VisitStatus.cancelled) => Builder(
          builder: (button) => CampusButton(
            'See the doctor',
            icon: Icons.medical_services_rounded,
            onTap: () => button.pushPaper(const VisitForm(), paper: Paper.mint),
          ),
        ),
        _ when canSit => CampusButton(
          'I am here',
          icon: Icons.event_seat_rounded,
          onTap: () {
            Buzz.thud(context);
            sit();
          },
        ),
        _ => null,
      },
      children: [
        const SizedBox(height: 22),
        if (visit != null)
          Swap(
            child: Column(
              key: ValueKey(visit.status == VisitStatus.done),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: visit.status == VisitStatus.done
                  ? _note(context, visit, doctor, now)
                  : _token(context, visit, health, now),
            ),
          ),
        if (visit == null && past.isEmpty)
          Text(
            'No visits so far. Point at what hurts on the slip, get a token, and ${doctor.styled} calls you in.',
            style: T.body.size(16.5).tint(context.hues.inkSoft),
          ),
        if (past.isNotEmpty) ...[
          SectionHead('Earlier', top: visit == null ? 0 : Gap.section),
          for (final (i, v) in past.indexed)
            Padding(
              key: ValueKey(v.id),
              padding: EdgeInsets.only(bottom: i == past.length - 1 ? 0 : 12),
              child: Press(
                onTap: () => context.openLink(AppLink(LinkKind.visit, v.id)),
                give: .98,
                child: SlipNote(
                  paper: Paper.mint,
                  icon: Icons.medical_services_rounded,
                  title: v.reason,
                  line: v.status == VisitStatus.cancelled
                      ? 'Cancelled'
                      : '${Fmt.day(v.at, now)}. ${v.note ?? ''}',
                  lift: .5,
                ),
              ),
            ),
        ],
      ],
    );
  }

  (String, String) _say(Visit? visit, HealthStore health, Person doctor, DateTime now) {
    final waiting = health.queue;
    if (visit == null) {
      final n = waiting.length;
      return n == 0
          ? ('The bench is empty', '${doctor.styled} can see you right away.')
          : (n == 1 ? 'One person waiting' : '$n people waiting', 'You would sit down after them.');
    }
    final ahead = waiting.where((v) => v.token < visit.token).length;
    return switch (visit.status) {
      VisitStatus.booked when !sameDay(visit.at, now) => (
        'Come ${Fmt.dayIn(visit.at, now)}',
        'At ${Fmt.time(visit.at)}, with token ${visit.token}.',
      ),
      VisitStatus.booked => (
        'Token ${visit.token} is yours',
        visit.at.difference(now).inMinutes > 5
            ? 'Come at ${Fmt.time(visit.at)}. Then drag yourself to the bench.'
            : 'Walk over, then drag yourself to the bench.',
      ),
      VisitStatus.waiting => (
        ahead == 0 ? 'You are next' : '${Fmt.plural(ahead, 'person', 'people')} before you',
        health.inRoom == null
            ? 'Listen for token ${visit.token}.'
            : 'Token ${health.inRoom!.token} is inside now.',
      ),
      VisitStatus.inRoom => ('Go in, room 1', '${doctor.styled} is ready for you.'),
      VisitStatus.done =>
        visit.restDays > 0
            ? (
                'Rest for ${Fmt.plural(visit.restDays, 'day')}',
                'Seen by ${doctor.styled}, ${Fmt.dayIn(visit.seenAt ?? visit.at, now)}.',
              )
            : (
                'Go easy today',
                'Seen by ${doctor.styled}, ${Fmt.dayIn(visit.seenAt ?? visit.at, now)}.',
              ),
      VisitStatus.cancelled => ('Cancelled', 'Token ${visit.token} went to nobody.'),
    };
  }

  List<Widget> _token(BuildContext context, Visit visit, HealthStore health, DateTime now) {
    final people = context.campus.people;
    final doctor = people.persona(Role.health);
    final sat = visit.status == VisitStatus.waiting || visit.status == VisitStatus.inRoom;
    return [
      SlipHero(
        id: '${LinkKind.visit}-${visit.id}',
        child: Slip(
          paper: Paper.mint,
          top: SlipEdge.cut,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${visit.token}', style: T.figureLarge.size(70).tint(Hues.slipInk)),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SlipHead(title: 'Token', issuer: University.clinic),
                    const SizedBox(height: 10),
                    SlipField('Comes in with', visit.reason),
                    const SizedBox(height: 8),
                    SlipField('When', Fmt.dayTime(visit.at, now)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      if (visit.status != VisitStatus.cancelled) ...[
        const SizedBox(height: 26),
        Trail([
          TrailStep(
            'You sit down',
            sub: sat ? 'You are on the bench' : 'Say it here when you arrive',
            done: sat,
            who: people.byId(visit.personId),
          ),
          TrailStep(
            visit.status == VisitStatus.inRoom
                ? '${doctor.styled} called you in'
                : '${doctor.styled} calls you in',
            sub: 'Room 1',
            done: visit.status == VisitStatus.inRoom,
            who: doctor,
          ),
          TrailStep(
            'You get a note',
            sub: 'What it is, what to take, how long to rest',
            done: false,
            who: doctor,
          ),
        ]),
        if (sat) ...[
          const SizedBox(height: 24),
          Handoff(
            to: Role.health,
            doing: visit.status == VisitStatus.inRoom ? 'to write the note' : 'to call you in',
            link: AppLink(LinkKind.visit, visit.id),
          ),
        ],
        if (visit.status != VisitStatus.inRoom) ...[
          const SizedBox(height: 12),
          CampusButton(
            'Cancel the visit',
            tone: Tone.ghost,
            onTap: () async {
              if (await confirm(
                context,
                title: 'Cancel this visit?',
                line: 'Token ${visit.token} is given up. You can book again at any time.',
                yes: 'Cancel it',
              )) {
                health.cancel(visit.id);
              }
            },
          ),
        ],
      ],
    ];
  }

  List<Widget> _note(BuildContext context, Visit visit, Person doctor, DateTime now) {
    final people = context.campus.people;
    final me = context.me;
    final guardian = people.find(me.guardianId);
    final fresh = now.difference(visit.seenAt ?? visit.at).inHours < 1;
    final slip = RestSlip(visit);
    final excused =
        visit.restDays > 0 &&
        me.section != null &&
        context.campus.timetable.teaches(Cast.teacher, me.section!);
    final told = [
      if (guardian != null) guardian.first,
      if (excused) people.persona(Role.teacher).styled,
      if (visit.restDays > 0 && me.room != null) people.persona(Role.warden).first,
    ];
    return [
      fresh ? Unfold(child: slip) : slip,
      const SizedBox(height: 20),
      if (visit.temperature != null)
        Fact('Temperature', '${visit.temperature!.toStringAsFixed(1)} °C'),
      if (visit.restDays > 0) Fact('Rest until', Fmt.day(visit.restUntil, now)),
      if (told.isNotEmpty) ...[
        const SizedBox(height: 10),
        Text(
          '${Fmt.list(told)} got a message about this.${excused ? ' Your registers say excused until then.' : ''}',
          style: T.body.tint(context.hues.inkSoft),
        ),
      ],
      if (fresh) ...[
        const SizedBox(height: 18),
        CampusButton(
          'Write to ${doctor.styled}',
          icon: Icons.chat_bubble_rounded,
          tone: Tone.quiet,
          onTap: () => context.openLink(
            AppLink(LinkKind.thread, context.campus.chat.between(me.id, doctor.id).id),
          ),
        ),
      ],
    ];
  }
}
