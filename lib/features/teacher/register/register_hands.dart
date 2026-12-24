import '../../../core/core.dart';
import '../hall/hall_rows.dart';
import '../people/student_page.dart';

/// What a finger does to a register: one set of rules for the hall and the
/// list.
class RegisterHands {
  const RegisterHands(this.session, this.people);
  final ClassSession session;
  final List<Person> people;

  /// A sweep only adds people. It never undoes a mark made on purpose.
  void sweep(BuildContext context, int i) {
    final store = context.campus.attendance;
    if (store.registerFor(session).marks.containsKey(people[i].id)) return;
    Buzz.tick(context);
    store.mark(session, people[i].id, Mark.present);
  }

  /// A tap goes round: here, late, absent, excused.
  void tap(BuildContext context, int i) {
    final store = context.campus.attendance;
    final now = store.registerFor(session).marks[people[i].id];
    Buzz.tap(context);
    store.mark(session, people[i].id, now == null ? Mark.present : Mark.values[(now.index + 1) % Mark.values.length]);
  }

  /// `Kabir, late`
  String tag(BuildContext context, int i) {
    final mark = context.campus.attendance.registerFor(session).marks[people[i].id];
    return mark == null ? people[i].first : '${people[i].first}, ${mark.label.toLowerCase()}';
  }

  void hold(BuildContext context, int i) => showCampusSheet<void>(
        context,
        title: people[i].name,
        lead: 'Roll ${people[i].roll}, ${people[i].section}',
        builder: (sheet) => _MarkSheet(session, people[i]),
      );
}

class _MarkSheet extends StatelessWidget {
  const _MarkSheet(this.session, this.person);
  final ClassSession session;
  final Person person;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AttendanceStore>();
    final register = store.registerFor(session);
    final mark = register.marks[person.id];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        FaceAvatar.of(person, size: 72),
        const SizedBox(width: 16),
        Expanded(child: Text('Came to ${Fmt.percent(store.tally(person.id, session.slot.code).rate)} of ${session.course.name} so far.', style: T.body.tint(context.hues.inkSoft))),
      ]),
      const SizedBox(height: 18),
      if (register.submitted)
        Text('Marked ${(mark ?? Mark.present).label.toLowerCase()}. The register is closed.', style: T.lead)
      else
        ChoiceWrap(
          options: {for (final m in Mark.values) m: m.label},
          icons: {for (final m in Mark.values) m: m.icon},
          isOn: (m) => m == mark,
          onTap: (m) {
            store.mark(session, person.id, m);
            Navigator.pop(context);
          },
        ),
      const SizedBox(height: 14),
      CampusButton(
        'See ${person.first}’s page',
        tone: Tone.quiet,
        onTap: () {
          final nav = Navigator.of(context)..pop();
          nav.push(MaterialPageRoute<void>(builder: (_) => StudentPage(person.id)));
        },
      ),
    ]);
  }
}
