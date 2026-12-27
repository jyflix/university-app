import '../../../core/core.dart';

/// The six parts of the university that turn in the clock room, in the order
/// their wheels mesh.
enum Part {
  classes('Classes'),
  hostel('Hostel'),
  library('Library'),
  kitchen('Kitchen'),
  fees('Fees'),
  repairs('Repairs');

  const Part(this.label);
  final String label;
}

/// How one part of the university is doing: a number, how much of its wheel is
/// polished, and a sentence that says the same.
@immutable
class Reading {
  const Reading({
    required this.figure,
    this.of,
    required this.line,
    required this.below,
    required this.open,
    this.share,
    this.teeth,
  });

  /// The number on the enamel plate: `22`, `58%`.
  final String figure;

  /// Below the figure when the name of the part does not say enough:
  /// `Classes, today`.
  final String? of;

  /// The headline while its wheel is in front.
  final String line;
  final String below;

  /// What the button on the wheel says.
  final String open;

  /// Part of the wheel that is polished, 0 to 1.
  final double? share;

  /// How many teeth are polished, for parts that count things and have no
  /// [share].
  final int? teeth;

  /// How much of a wheel with [count] teeth is polished, 0 to 1.
  double polished(int count) => (share ?? (teeth ?? 0) / count).clamp(0, 1);

  @override
  bool operator ==(Object other) =>
      other is Reading &&
      other.figure == figure &&
      other.of == of &&
      other.line == line &&
      other.below == below &&
      other.share == share &&
      other.teeth == teeth;

  @override
  int get hashCode => Object.hash(figure, of, line, below, share, teeth);
}

/// [line] with its last two words held together, so that a headline over two
/// lines never leaves one short word alone on the second.
String paired(String line) {
  final i = line.lastIndexOf(' ');
  return i < 0 ? line : line.replaceRange(i, i + 1, '\u00A0');
}

/// What the registers closed today add up to: how many students came, late ones
/// included, how many should have come, and how many registers that is. Null
/// while none is closed.
({int came, int asked, int closed})? cameToday(Campus c) {
  var came = 0, asked = 0, closed = 0;
  for (final s in classesOn(c, c.clock.now)) {
    if (s.cancelled || s.start.isAfter(c.clock.now)) continue;
    final r = c.attendance.registerById(s.id);
    if (r == null || !r.submitted) continue;
    closed++;
    came += r.count(Mark.present) + r.count(Mark.late);
    asked += r.marks.length - r.count(Mark.excused);
  }
  return closed == 0 ? null : (came: came, asked: asked, closed: closed);
}

/// Every section that has classes.
final sections = [
  ...{for (final s in TimetableStore.slots) s.section},
];

/// Every class of the university on [day], in time order.
List<ClassSession> classesOn(Campus c, DateTime day) =>
    [for (final s in sections) ...c.timetable.sectionDay(s, day)]
      ..sort((a, b) => a.start.compareTo(b.start));

/// The average attendance of [people] this term, all courses together, 0 to 1.
double termRate(Campus c, Iterable<Person> people) {
  final list = [
    for (final p in people)
      if (c.attendance.tallies(p.id).isNotEmpty) c.attendance.overall(p.id),
  ];
  return list.isEmpty ? 0 : list.reduce((a, b) => a + b) / list.length;
}

/// Repairs that have been open for a day or longer, oldest first.
List<Job> oldJobs(Campus c) => [
  for (final j in c.jobs.openJobs)
    if (c.clock.now.difference(j.raisedAt).inHours >= 24) j,
]..sort((a, b) => a.raisedAt.compareTo(b.raisedAt));

/// The present [Reading] of every part. Rebuilds the caller when one changes.
Map<Part, Reading> readParts(BuildContext context) {
  context.watchNow();
  context.watch<OutpassStore>();
  final c = context.campus;
  final attendance = context.watch<AttendanceStore>();
  final hostel = context.watch<HostelStore>();
  final library = context.watch<LibraryStore>();
  final canteen = context.watch<CanteenStore>();
  final finance = context.watch<FinanceStore>();
  final jobs = context.watch<JobStore>();

  final today = cameToday(c);
  final term = termRate(c, c.people.students);
  final lessons = classesOn(c, c.clock.now);
  final open = [
    for (final s in lessons)
      if (!s.cancelled &&
          !s.start.isAfter(c.clock.now) &&
          !(attendance.registerById(s.id)?.submitted ?? false))
        s,
  ].length;
  final classes = today == null || today.asked == 0
      ? Reading(
          figure: Fmt.percent(term),
          of: 'Classes',
          share: term,
          line: '${Fmt.percent(term)} come to class this semester',
          below: lessons.isEmpty
              ? 'There are no classes today.'
              : (open == 0 ? 'No class has begun today.' : 'Today’s registers are still open.'),
          open: 'See today’s classes',
        )
      : Reading(
          figure: Fmt.percent(today.came / today.asked),
          of: 'Classes, today',
          share: today.came / today.asked,
          line: '${today.came} of ${today.asked} came to class today',
          below: open == 0
              ? 'Every register is closed.'
              : '${Fmt.plural(open, 'register')} still open.',
          open: 'See today’s classes',
        );

  // Only those in their rooms count as in, as on the warden's own screens.
  final beds = hostel.residents.length,
      inside = hostel.countOf(Presence.room),
      about = hostel.countOf(Presence.campus);
  final late = hostel.countOf(Presence.late), out = hostel.countOf(Presence.out) + late;
  final away = [
    if (about > 0) '$about elsewhere on campus',
    if (out > 0) '$out out on a pass',
    if (late > 0) '$late of them late',
  ];
  return {
    Part.classes: classes,
    Part.hostel: Reading(
      figure: '$inside',
      share: beds == 0 ? 0 : inside / beds,
      line: '$inside of $beds at ${University.hostel} are in',
      below: away.isEmpty ? 'Nobody is missing.' : '${away.join(', ')}.',
      open: out == 0 ? 'Open the hostel' : 'See who is out',
    ),
    Part.library: Reading(
      figure: '${library.seatsTaken}',
      share: library.seatsTaken / library.seatsTotal,
      line: '${library.seatsTaken} of ${library.seatsTotal} seats taken at ${University.library}',
      below: library.overdue.isEmpty
          ? 'No book is late.'
          : '${Fmt.plural(library.overdue.length, 'book')} late.',
      open: 'Look into the library',
    ),
    Part.kitchen: Reading(
      figure: '${canteen.rail.length}',
      teeth: canteen.rail.length,
      line: canteen.rail.isEmpty
          ? 'The kitchen is quiet'
          : '${Fmt.plural(canteen.rail.length, 'order')} on the rail at Annapurna',
      below: 'One bright tooth each. A new one takes ${canteen.waitMinutes} min.',
      open: 'See the rail',
    ),
    Part.fees: Reading(
      figure: Fmt.percent(finance.collectedShare),
      share: finance.collectedShare,
      line: '${Fmt.percent(finance.collectedShare)} of fees are in',
      below: '${Fmt.rupeesShort(finance.collected)} of ${Fmt.rupeesShort(finance.billed)} billed.',
      open: 'See what is late',
    ),
    Part.repairs: Reading(
      figure: '${jobs.openJobs.length}',
      teeth: jobs.openJobs.length,
      line: jobs.openJobs.isEmpty
          ? 'Nothing is broken'
          : '${Fmt.plural(jobs.openJobs.length, 'repair')} still open',
      below: oldJobs(c).isEmpty
          ? 'None older than a day.'
          : '${oldJobs(c).length} waited more than a day.',
      open: 'See the job cards',
    ),
  };
}

/// Something that only the registrar can decide: a leave letter, a certificate
/// or an offer. Two are equal when they link to the same thing.
@immutable
class Decision {
  const Decision({
    required this.link,
    required this.paper,
    required this.face,
    required this.name,
    required this.what,
    required this.at,
  });
  final AppLink link;
  final Paper paper;

  /// The face and name of whoever it is about. Not a [Person], because an
  /// applicant is not one yet.
  final Face face;
  final String name;

  /// `Leave, 2 days`, `Transcript`.
  final String what;
  final DateTime at;

  @override
  bool operator ==(Object other) => other is Decision && other.link == link;

  @override
  int get hashCode => link.hashCode;
}

/// Everything waiting for the registrar, longest wait first. Rebuilds the
/// caller when that changes, unless [listen] is false.
List<Decision> decisions(BuildContext context, {bool listen = true}) {
  final leave = listen ? context.watch<LeaveStore>() : context.read<LeaveStore>();
  final papers = listen ? context.watch<PaperStore>() : context.read<PaperStore>();
  final admissions = listen ? context.watch<AdmissionStore>() : context.read<AdmissionStore>();
  final people = context.campus.people;
  return [
    for (final l in leave.pending)
      if (people.byId(l.personId) case final who)
        Decision(
          link: AppLink(LinkKind.leave, l.id),
          paper: Paper.buff,
          face: who.face,
          name: who.styled,
          what: 'Leave, ${Fmt.plural(l.days, 'day')}',
          at: l.askedAt,
        ),
    for (final p in papers.pending)
      if (people.byId(p.studentId) case final who)
        Decision(
          link: AppLink(LinkKind.paper, p.id),
          paper: Paper.white,
          face: who.face,
          name: who.styled,
          what: p.kind.label,
          at: p.at,
        ),
    for (final a in admissions.toSeal)
      Decision(
        link: AppLink(LinkKind.applicant, a.id),
        paper: Paper.white,
        face: a.face,
        name: a.name,
        what: 'Offer',
        at: a.signedAt!,
      ),
  ]..sort((a, b) => a.at.compareTo(b.at));
}
