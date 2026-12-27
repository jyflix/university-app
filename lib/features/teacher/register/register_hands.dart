import '../../../core/core.dart';
import '../hall/hall_rows.dart';
import '../people/student_page.dart';

/// A reason why [p] may be missing from [s]: a note from the doctor, or a pass
/// they are out on. Null when there is neither.
String? absence(BuildContext context, Person p, ClassSession s) {
  final c = context.campus, now = c.clock.now;
  final note = c.health.restNote(p.id, s.date);
  if (note != null) return 'Doctor’s note, rest until ${Fmt.dayIn(note.restUntil, now)}';
  final pass = c.outpass.all
      .where(
        (o) =>
            o.studentId == p.id &&
            o.outAt != null &&
            o.outAt!.isBefore(s.end) &&
            (o.inAt ?? now).isAfter(s.start),
      )
      .firstOrNull;
  return pass == null ? null : 'Out on a pass, ${pass.destination}';
}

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

  /// A tap goes to the next mark: here, late, absent, excused, and here again.
  void tap(BuildContext context, int i) {
    final store = context.campus.attendance;
    final now = store.registerFor(session).marks[people[i].id];
    Buzz.tap(context);
    store.mark(
      session,
      people[i].id,
      now == null ? Mark.present : Mark.values[(now.index + 1) % Mark.values.length],
    );
  }

  /// The label over a touched face: the first name and the mark, such as
  /// `Kartik, late`.
  String tag(BuildContext context, int i) {
    final mark = context.campus.attendance.registerFor(session).marks[people[i].id];
    return mark == null ? people[i].first : '${people[i].first}, ${mark.label.toLowerCase()}';
  }

  void hold(BuildContext context, int i) => showMark(context, session, people[i]);
}

/// Opens a sheet about one person in one class, where their mark can be changed.
/// That also works after the register is closed, when a student says that the
/// mark is wrong.
Future<void> showMark(BuildContext context, ClassSession session, Person person) =>
    showCampusSheet<void>(
      context,
      title: person.name,
      lead: 'Roll ${person.roll}, ${person.section}',
      builder: (_) => _MarkSheet(session, person, page: context),
    );

class _MarkSheet extends StatefulWidget {
  const _MarkSheet(this.session, this.person, {required this.page});
  final ClassSession session;
  final Person person;

  /// The page under the sheet. It shows the message after the sheet has closed.
  final BuildContext page;

  @override
  State<_MarkSheet> createState() => _MarkSheetState();
}

class _MarkSheetState extends State<_MarkSheet> {
  /// Whether the teacher wants the mark to stay. The reasons to choose from are
  /// open then.
  bool _staying = false;

  static const _reasons = [
    'You came after I had closed it.',
    'I counted twice. Your seat was empty.',
    'Nobody I asked saw you.',
  ];

  void _correct(Mark to) {
    final person = widget.person, page = widget.page;
    Navigator.pop(context);
    Buzz.thud(page);
    page.campus.attendance.correct(widget.session, person.id, to);
    say(page, '${person.first} is marked ${to.name} now', icon: to.icon, paper: Paper.buff);
  }

  void _uphold(String why) {
    final person = widget.person, page = widget.page;
    Navigator.pop(context);
    page.campus.attendance.uphold(widget.session, person.id, why);
    say(
      page,
      '${person.first} knows that it stays',
      icon: Icons.fact_check_rounded,
      paper: Paper.buff,
    );
  }

  /// Shown when the student says that the mark is wrong: their words, and buttons
  /// to correct it or to let it stay.
  List<Widget> _asked(BuildContext context, MarkQuery query, Mark mark) => [
    Text('“${query.why}”', style: T.lead.size(18)),
    const SizedBox(height: 3),
    Text(
      'Marked ${mark.label.toLowerCase()} in ${widget.session.course.name}, ${Fmt.dayTimeIn(widget.session.start, context.watchNow())}.',
      style: T.body.tint(context.hues.inkSoft),
    ),
    const SizedBox(height: 16),
    CampusButton(
      mark == Mark.late ? 'They were on time' : 'They were there',
      icon: Icons.check_rounded,
      onTap: () => _correct(Mark.present),
    ),
    const SizedBox(height: 10),
    CampusButton('It stays', tone: Tone.quiet, onTap: () => setState(() => _staying = !_staying)),
    Fold(
      open: _staying,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 14),
          Text('Tell ${widget.person.first} why', style: T.label.tint(context.hues.inkSoft)),
          for (final (i, why) in _reasons.indexed)
            CampusRow(
              title: why,
              onTap: () => _uphold(why),
              trailing: Icon(Icons.send_rounded, size: 20, color: context.hues.bloomText),
              rule: i < _reasons.length - 1,
            ),
        ],
      ),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final session = widget.session, person = widget.person;
    final store = context.watch<AttendanceStore>();
    final register = store.registerFor(session);
    final mark = register.marks[person.id];
    final query = register.queries[person.id];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            FaceAvatar.of(person, size: 72),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                'Came to ${Fmt.percent(store.tally(person.id, session.slot.code).rate)} of ${session.course.name} so far.',
                style: T.body.tint(context.hues.inkSoft),
              ),
            ),
          ],
        ),
        if (absence(context, person, session) case final why?) ...[
          const SizedBox(height: 12),
          Text('$why.', style: T.lead),
        ],
        const SizedBox(height: 18),
        if (query != null && query.open)
          ..._asked(context, query, mark ?? Mark.present)
        else ...[
          if (register.submitted)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                'The register is closed. ${person.first} hears about a new mark.',
                style: T.body.tint(context.hues.inkSoft),
              ),
            ),
          ChoiceWrap(
            options: {for (final m in Mark.values) m: m.label},
            icons: {for (final m in Mark.values) m: m.icon},
            isOn: (m) => m == (register.submitted ? mark ?? Mark.present : mark),
            onTap: (m) {
              if (register.submitted) {
                return m == (mark ?? Mark.present) ? Navigator.pop(context) : _correct(m);
              }
              store.mark(session, person.id, m);
              Navigator.pop(context);
            },
          ),
        ],
        const SizedBox(height: 14),
        CampusButton(
          'See ${person.first}’s page',
          tone: Tone.quiet,
          onTap: () {
            final nav = Navigator.of(context)..pop();
            nav.push(MaterialPageRoute<void>(builder: (_) => StudentPage(person.id)));
          },
        ),
      ],
    );
  }
}
