import '../../../core/core.dart';
import '../marking/pile_page.dart';
import 'sections.dart';

/// One student, the way their teacher needs to see them: are they coming, are
/// they handing in, and how to reach them.
class StudentPage extends StatelessWidget {
  const StudentPage(this.id, {super.key});
  final String id;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final c = context.campus;
    final now = context.watchNow();
    final p = c.people.byId(id);
    final guardian = c.people.find(p.guardianId);
    final store = context.watch<AttendanceStore>();
    final mine = taughtBy(c.timetable, context.me.id)[p.section];
    final tallies = [...store.tallies(id).entries]
      ..sort((a, b) => (a.key == mine?.code ? 0 : 1) - (b.key == mine?.code ? 0 : 1));
    final here = mine == null ? null : store.tally(id, mine.code);
    final work = context.watch<WorkStore>();
    final tasks = [
      for (final a in work.byTeacher(context.me.id))
        if (a.section == p.section) a,
    ];
    return CampusPage(
      title: p.name,
      footer: Row(
        children: [
          Expanded(
            child: CampusButton(
              'Write to ${p.first}',
              icon: Icons.chat_rounded,
              onTap: () => context.writeTo(p),
            ),
          ),
          if (guardian != null) ...[
            const SizedBox(width: 10),
            Expanded(
              child: CampusButton(
                'Write to ${guardian.first}',
                tone: Tone.quiet,
                onTap: () => context.writeTo(guardian),
              ),
            ),
          ],
        ],
      ),
      children: [
        const SizedBox(height: 6),
        Row(
          children: [
            FaceAvatar.of(p, size: 96, radius: 30),
            const SizedBox(width: 18),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Roll ${p.roll}, ${p.section}', style: T.lead),
                  const SizedBox(height: 3),
                  Text(
                    p.room == null
                        ? 'Comes in from town'
                        : 'Lives in ${University.hostel}, room\u00A0${p.room}',
                    style: T.small.tint(h.inkSoft),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    guardian == null ? 'No guardian in the app yet' : 'Guardian: ${guardian.name}',
                    style: T.small.tint(h.inkSoft),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (mine != null && here != null) ...[
          const SizedBox(height: 22),
          Text(
            '${Fmt.percent(here.rate)} in your class',
            style: T.title.size(24).tint(here.rate < University.attendanceBar ? h.bad : h.ink),
          ),
          const SizedBox(height: 3),
          Text(
            'Came to ${here.present} of ${here.held}. ${attendanceLine(here)}.',
            style: T.body.tint(h.inkSoft),
          ),
        ],
        const SizedBox(height: 14),
        for (final (i, t) in tallies.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (i > 0) ...[
                  Row(
                    children: [
                      Expanded(
                        child: Text(c.timetable.course(t.key).name, style: T.small.tint(h.inkSoft)),
                      ),
                      Text(Fmt.percent(t.value.rate), style: T.figureSmall.tint(h.inkSoft)),
                    ],
                  ),
                  const SizedBox(height: 6),
                ],
                MeterBar(
                  t.value.rate,
                  goal: University.attendanceBar,
                  goalLabel: i == 0 ? '75% needed' : null,
                  thick: i == 0 ? 12 : 7,
                  color: i == 0 ? null : h.tone(c.timetable.course(t.key).tone),
                  label: '${c.timetable.course(t.key).name}, ${Fmt.percent(t.value.rate)}',
                ),
              ],
            ),
          ),
        const SectionHead('Day by day', top: 14),
        DayGrid(
          values: store.dayLog(id),
          end: now,
          name: 'Attendance of ${p.first}',
          legend: const ('Missed', 'All classes'),
        ),
        const SectionHead('Work for you'),
        if (tasks.isEmpty) Text('Nothing set for ${p.section} yet.', style: T.body.tint(h.inkSoft)),
        for (final (i, a) in tasks.indexed)
          _TaskRow(a, p, now, key: ValueKey(a.id), last: i == tasks.length - 1),
        const SizedBox(height: 8),
      ],
    );
  }
}

class _TaskRow extends StatelessWidget {
  const _TaskRow(this.a, this.person, this.now, {super.key, required this.last});
  final Assignment a;
  final Person person;
  final DateTime now;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final work = context.campus.work;
    final sub = work.submission(a.id, person.id);
    return CampusRow(
      title: a.title,
      sub: sub == null ? 'Due ${Fmt.dayTimeIn(a.due, now)}' : 'Handed in ${Fmt.ago(sub.at, now)}',
      trailing: switch (work.stateOf(a, person.id)) {
        WorkState.marked => Text(
          '${sub!.score}/${a.points}',
          style: T.figure.size(21).tint(context.hues.dark ? context.hues.bad : Hues.stampRed),
        ),
        WorkState.submitted => const Pill('To mark', tone: PillTone.bloom),
        WorkState.late || WorkState.missed => const Pill('Not handed in', tone: PillTone.bad),
        WorkState.open => const Pill('Not yet'),
      },
      onTap: sub == null ? null : () => context.push(PilePage(a.id, only: person.id)),
      rule: !last,
    );
  }
}
