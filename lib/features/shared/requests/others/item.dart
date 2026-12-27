import '../../../../core/core.dart';
import 'plain_slips.dart';

/// One thing on campus, such as an outpass or an order, as it is shown to
/// people it does not belong to.
class Item {
  const Item({
    required this.what,
    required this.slip,
    required this.line,
    this.whose,
    this.face,
    this.name,
    this.next,
    this.doing = '',
    this.owner,
    this.sealed = false,
  });

  /// What it is called, such as `outpass`. It follows `Ira’s` or `Your`.
  final String what;
  final Widget slip;

  /// Where things stand, in one sentence.
  final String line;
  final Person? whose;

  /// Face and name of its owner, when that is somebody who is not on campus yet
  /// and so has no [Person] for [whose].
  final Face? face;
  final String? name;

  /// The role that acts next, and in [doing] what it has to do, such as `to sign
  /// it`. Null when there is nothing to do, or nobody you can be to do it.
  final Role? next;
  final String doing;

  /// A role that gets to see more of it, offered when nobody has to act. Mostly
  /// that of its owner.
  final Role? owner;

  /// Whether the slip shows only that the thing exists, and not what is in it.
  final bool sealed;

  /// Finds what a link to [kind] and [id] points at. Null when it is not there any more.
  static Item? of(BuildContext context, String kind, String id) {
    final campus = context.campus;
    final people = campus.people;
    final now = context.watchNow();
    return switch (kind) {
      LinkKind.outpass => _in(
        context.watch<OutpassStore>().all,
        (p) => p.id == id,
        (p) => Item(
          what: 'outpass',
          whose: people.byId(p.studentId),
          slip: OutpassSlip(p),
          line: switch (p.status) {
            PassStatus.requested => 'A guardian signs it first.',
            PassStatus.consented => 'It is signed. Now it needs a stamp.',
            PassStatus.approved => 'It is stamped and good for one trip.',
            PassStatus.out => 'They are out until ${Fmt.dayTimeIn(p.backBy, now)}.',
            PassStatus.returned => 'They are back.',
            PassStatus.declined => 'It was declined.',
            PassStatus.cancelled => 'It was cancelled.',
          },
          // Ira is the only student whose guardian is one of the roles.
          next: p.waitingOn == Role.guardian && p.studentId != Cast.student ? null : p.waitingOn,
          doing: switch (p.waitingOn) {
            Role.guardian => 'to sign it',
            Role.warden => 'to stamp it',
            _ => p.status == PassStatus.out ? 'to let them back in' : 'to let them out',
          },
          owner: Cast.roleOf(p.studentId),
        ),
      ),
      LinkKind.order => _in(
        context.watch<CanteenStore>().orders,
        (o) => o.id == id,
        (o) => Item(
          what: 'canteen token',
          whose: people.byId(o.personId),
          slip: TokenSlip(o, showName: true),
          line: switch (o.status) {
            OrderStatus.placed => 'The kitchen has it on the rail.',
            OrderStatus.cooking => 'It is on the stove.',
            OrderStatus.ready => 'It waits at the counter.',
            OrderStatus.collected => 'Eaten by now.',
            OrderStatus.cancelled => 'It was cancelled, and the money went back.',
          },
          next: o.live ? Role.cafeteria : null,
          doing: switch (o.status) {
            OrderStatus.placed => 'to cook it',
            OrderStatus.cooking => 'to finish it',
            _ => 'to hand it over',
          },
          owner: Cast.roleOf(o.personId),
        ),
      ),
      LinkKind.invoice => _in(
        context.watch<FinanceStore>().all,
        (i) => i.id == id,
        (i) => Item(
          what: 'bill',
          whose: people.byId(i.studentId),
          slip: InvoiceSlip(i, showName: true),
          line: switch (i.status) {
            InvoiceStatus.due =>
              i.overdue(now)
                  ? 'It should have been paid ${Fmt.onDay(i.due, now)}.'
                  : 'It is due ${Fmt.onDay(i.due, now)}.',
            InvoiceStatus.paid => 'It is paid.',
            InvoiceStatus.waived => 'Nobody has to pay it.',
          },
          next: i.status != InvoiceStatus.due
              ? null
              : (i.studentId == Cast.student ? Role.guardian : Role.accounts),
          doing: i.studentId == Cast.student ? 'to pay it' : 'to follow it up',
          owner: Role.accounts,
        ),
      ),
      LinkKind.loan => _in(
        context.watch<LibraryStore>().loans,
        (l) => l.id == id,
        (l) => Item(
          what: 'library slip',
          whose: people.byId(l.personId),
          slip: LoanSlip(l, showName: true),
          line: !l.out
              ? 'The book is back on its shelf.'
              : (l.daysLate(now) > 0
                    ? '${Fmt.plural(l.daysLate(now), 'day')} late. The fine is ${Fmt.rupees(l.fine(now))} so far.'
                    : 'The book is due ${Fmt.onDay(l.dueAt, now)}.'),
          next: l.out ? Role.librarian : null,
          doing: 'to take it back',
          owner: Cast.roleOf(l.personId),
        ),
      ),
      LinkKind.paper => _in(
        context.watch<PaperStore>().all,
        (p) => p.id == id,
        (p) => Item(
          what: Fmt.inside(p.kind.label),
          whose: people.byId(p.studentId),
          // A whole page of text. Any larger, and the seal at its foot is far out of sight.
          slip: MediaQuery.withClampedTextScaling(maxScaleFactor: 1.12, child: PaperSlip(p)),
          line: switch (p.status) {
            PaperStatus.asked => 'It is not sealed yet, so it proves nothing.',
            PaperStatus.sealed => 'It is sealed and valid.',
            PaperStatus.refused => 'It was declined.',
          },
          next: p.status == PaperStatus.asked ? Role.admin : null,
          doing: 'to seal it',
          owner: Cast.roleOf(p.studentId),
        ),
      ),
      LinkKind.leave => _in(
        context.watch<LeaveStore>().all,
        (l) => l.id == id,
        (l) => Item(
          what: 'leave request',
          whose: people.byId(l.personId),
          slip: LeaveSlip(l),
          line: switch (l.status) {
            LeaveStatus.pending => 'It is not decided yet.',
            LeaveStatus.approved => 'It was granted.',
            LeaveStatus.declined => 'It was declined.',
          },
          next: l.status == LeaveStatus.pending ? Role.admin : null,
          doing: 'to decide',
          owner: Cast.roleOf(l.personId),
        ),
      ),
      LinkKind.visitor => _in(
        context.watch<GateStore>().visitors,
        (v) => v.id == id,
        (v) => Item(
          what: 'visitor',
          whose: people.find(v.hostId),
          slip: VisitorSlip(v),
          line: switch (v.status) {
            VisitorStatus.expected => 'Expected ${Fmt.dayTimeIn(v.expectedAt, now)}.',
            VisitorStatus.inside => 'On campus right now.',
            VisitorStatus.left => 'They went home.',
            VisitorStatus.turnedAway => 'The gate did not let them in.',
          },
          next: v.status == VisitorStatus.expected || v.status == VisitorStatus.inside
              ? Role.security
              : null,
          doing: v.status == VisitorStatus.expected
              ? (v.welcome == false ? 'to turn them away' : 'to let them in')
              : 'to see them out',
          owner: Cast.roleOf(v.hostId),
        ),
      ),
      LinkKind.parcel => _in(
        context.watch<GateStore>().parcels,
        (p) => p.id == id,
        (p) => Item(
          what: 'parcel',
          whose: people.byId(p.personId),
          slip: ParcelSlip(p),
          line: p.waiting
              ? 'It waits at ${University.mainGate}. The code is only shown to ${people.byId(p.personId).first}.'
              : 'It was collected.',
          next: p.waiting ? Role.security : null,
          doing: 'to hand it over',
          owner: Cast.roleOf(p.personId),
        ),
      ),
      LinkKind.visit => _in(
        context.watch<HealthStore>().visits,
        (v) => v.id == id,
        (v) => Item(
          what: 'visit to the doctor',
          whose: people.byId(v.personId),
          slip: SlipNote(
            paper: Paper.mint,
            icon: Icons.lock_rounded,
            title: v.restDays > 0
                ? 'Rest for ${Fmt.plural(v.restDays, 'day')}'
                : 'Token ${v.token}',
            line: '${University.clinic}, ${Fmt.dayTimeIn(v.seenAt ?? v.at, now)}',
          ),
          sealed: true,
          line:
              '${v.restDays > 0 ? 'Rest until ${Fmt.dayIn(v.restUntil, now)}. ' : ''}What it is about stays between ${people.byId(v.personId).first} and ${people.persona(Role.health).styled}.',
          next: v.status == VisitStatus.waiting || v.status == VisitStatus.inRoom
              ? Role.health
              : null,
          doing: 'to see them',
          owner: Cast.roleOf(v.personId),
        ),
      ),
      LinkKind.applicant => _in(
        context.watch<AdmissionStore>().all,
        (a) => a.id == id,
        (a) => Item(
          what: 'application',
          face: a.face,
          name: a.name,
          slip: ApplicantFile(a, programme: campus.admissions.programme(a.programmeId).name),
          line: a.withdrawn
              ? 'They withdrew it.'
              : (a.stage == Stage.enrolled
                    ? 'They have a place.'
                    : 'The admissions office is reading it.'),
          next: a.withdrawn || a.stage == Stage.enrolled ? null : Role.admissions,
          doing: 'to move it on',
          owner: Role.admissions,
        ),
      ),
      LinkKind.work => _in(context.watch<WorkStore>().all, (a) => a.id == id, (a) {
        final course = campus.timetable.course(a.code);
        final teacher = people.byId(course.teacherId);
        return Item(
          what: 'assignment',
          whose: teacher,
          slip: WorkSheet(
            a,
            course: course,
            handedIn: campus.work.submissions(a.id).length,
            of: people.section(a.section).length,
          ),
          line: a.due.isAfter(now)
              ? 'Section ${a.section} hands it in ${Fmt.dayTimeIn(a.due, now)}.'
              : 'It was due ${Fmt.dayTimeIn(a.due, now)}.',
          next: teacher.id == Cast.teacher && campus.work.unmarked(a.id).isNotEmpty
              ? Role.teacher
              : null,
          doing: 'to mark it',
          owner: a.section == 'CS-2A' ? Role.student : null,
        );
      }),
      LinkKind.poll => _in(
        context.watch<PollStore>().all,
        (p) => p.id == id,
        (p) => Item(
          what: 'question to ${p.section}',
          whose: people.byId(p.byId),
          slip: PollSheet(p),
          line: p.open ? 'The class is still answering.' : 'The answers are in.',
          next: p.open && p.section == 'CS-2A' && !p.votes.containsKey(Cast.student)
              ? Role.student
              : null,
          doing: 'to answer',
          owner: Cast.roleOf(p.byId),
        ),
      ),
      LinkKind.register => _register(context, id, now),
      LinkKind.result => _in(
        ExamStore.terms,
        (t) => t.id == id,
        (t) => Item(
          what: 'results',
          whose: people.byId(Cast.student),
          slip: SlipNote(
            paper: Paper.white,
            icon: Icons.lock_rounded,
            title: t.name,
            line: '${Fmt.plural(t.grades.length, 'course')}, ${t.credits} credits',
          ),
          sealed: true,
          line: 'Grades are between ${people.byId(Cast.student).first} and their guardian.',
          owner: Role.student,
        ),
      ),
      _ => null,
    };
  }

  static Item? _in<V>(Iterable<V> all, bool Function(V) test, Item Function(V) make) {
    final found = all.where(test).firstOrNull;
    return found == null ? null : make(found);
  }

  static Item? _register(BuildContext context, String id, DateTime now) {
    final campus = context.campus;
    final table = context.watch<TimetableStore>();
    final attendance = context.watch<AttendanceStore>();
    final slot = id.split('@').first;
    if (!RegExp(r'@\d+-\d+-\d+$').hasMatch(id) || !TimetableStore.slots.any((s) => s.id == slot)) {
      return null;
    }
    final s = table.sessionById(id);
    if (s == null) return null;
    final teacher = campus.people.byId(s.teacherId);
    final r = attendance.registerFor(s);
    return Item(
      what: 'register',
      whose: teacher,
      slip: RegisterSheet(s, r, of: campus.people.section(s.slot.section).length),
      line: r.submitted
          ? 'It is closed.'
          : (s.cancelled
                ? 'The class did not take place.'
                : (s.start.isAfter(now) ? 'The class has not started.' : 'It is still open.')),
      next: !r.submitted && !s.cancelled && !s.start.isAfter(now) && teacher.id == Cast.teacher
          ? Role.teacher
          : null,
      doing: 'to close it',
      owner: teacher.id == Cast.teacher ? Role.teacher : null,
    );
  }
}
