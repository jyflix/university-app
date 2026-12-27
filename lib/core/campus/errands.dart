import 'dart:math' as math;

import 'admissions.dart';
import 'campus.dart';
import 'gate.dart';
import 'inbox.dart';
import 'jobs.dart';
import 'link.dart';
import 'outpass.dart';
import 'papers.dart';
import 'people.dart';
import 'store.dart';

/// Makes new work for the role that is signed in, as part of the live campus.
/// It comes from people of the directory nobody can sign in as: a guest at the
/// gate, a request for a certificate, a patient.
///
/// Everything goes through the actions of the stores, as if somebody had done
/// it in the app. For most kinds, nothing new comes while three are waiting, so
/// that there is always something to do and it never piles up.
class Errands {
  Errands(this.campus, this._dice);

  final Campus campus;
  final math.Random _dice;

  static const _enough = 3, _class = 'CS-2A';

  DateTime get _now => campus.clock.now;
  T? _pick<T>(List<T> from) => from.isEmpty ? null : from[_dice.nextInt(from.length)];

  /// Brings something new to [role], if there is something that fits. By night
  /// only the doctor gets any.
  void bring(Role role) {
    if (role == Role.health) return _patient();
    if (campus.clock.night) return;
    switch (role) {
      case Role.student:
        // A question, homework or marks: that is enough. Everything else the
        // student does without being asked.
        if (!_question() && !_homework()) _marks();
      case Role.guardian:
        _marks();
      case Role.teacher:
        // There is no limit of three for homework, so it comes less often.
        if (_dice.nextInt(3) == 0) _sheet();
      case Role.security:
        _guest();
      case Role.warden:
        _dice.nextBool() ? _pass() : _repair();
      case Role.facilities:
        _repair();
      case Role.admin:
        _dice.nextInt(3) == 0 ? _leave() : _paper();
      case Role.admissions:
        _enquiry();
      case Role.librarian:
        _reader();
      case _:
    }
  }

  /// Students who live in the hostel, without the one you can sign in as.
  List<Person> get _residents => [
    for (final p in campus.hostel.residents)
      if (p.id != Cast.student) p,
  ];

  /// Another teacher asks the class a question.
  bool _question() {
    if (campus.timetable.sectionDay(_class, _now).isEmpty ||
        campus.polls.forSection(_class).any((p) => p.byId != Cast.teacher)) {
      return false;
    }
    campus.polls.ask(
      byId: 'p-nalini',
      section: _class,
      question: 'Shall we go over Bayes once more in the next class?',
      options: const ['Yes, all of it', 'Only the last question', 'No, go on'],
    );
    return true;
  }

  bool _homework() {
    const title = 'Problem set 6: Random variables';
    if (campus.work.all.any((a) => a.title == title)) return false;
    campus.work.post(
      code: 'MA202',
      section: _class,
      title: title,
      brief: 'Questions 1 to 6. Say in words what every expected value means.',
      due: dayPlus(_now, 7, 23 * 60 + 59),
      points: 10,
    );
    return true;
  }

  /// Work that the student handed in comes back with marks, if it is for a
  /// teacher nobody can sign in as.
  void _marks() {
    final work = campus.work;
    for (final a in work.forSection(_class)) {
      final sheet = work.submission(a.id, Cast.student);
      if (sheet == null ||
          sheet.marked ||
          campus.timetable.course(a.code).teacherId == Cast.teacher ||
          _now.difference(sheet.at).inMinutes < 3) {
        continue;
      }
      final score = (a.points * (.72 + _dice.nextDouble() * .22)).round();
      return work.grade(
        a.id,
        Cast.student,
        score: score,
        feedback: _pick(const [
          'Clear from the first line to the last.',
          'Good. Write down one more step next time.',
          'The idea is right. Read the end once more.',
        ]),
      );
    }
  }

  /// A classmate hands in what is due next.
  void _sheet() {
    final work = campus.work;
    final (a, p) =
        _pick([
          for (final a in work.byTeacher(Cast.teacher))
            if (a.due.isAfter(_now))
              for (final p in campus.people.section(a.section))
                if (p.id != Cast.student && work.submission(a.id, p.id) == null) (a, p),
        ]) ??
        (null, null);
    if (a != null && p != null) {
      work.submit(a.id, p.id, fileName: '${p.first.toLowerCase()}_${p.roll}.pdf');
    }
  }

  /// Somebody on the campus expects a visitor within half an hour.
  void _guest() {
    if (campus.gate.visitorsWith(VisitorStatus.expected).length >= _enough) return;
    final next = _pick([
      for (final g in const [
        (
          name: 'Anil Deshmukh',
          phone: '12221 55504',
          why: 'A talk about the lab project',
          host: 'p-arvind',
        ),
        (
          name: 'Rachana Shetye',
          phone: '12672 55531',
          why: 'Exam papers from the printer',
          host: 'p-nalini',
        ),
        (
          name: 'Peter Mathew',
          phone: '14470 55562',
          why: 'A guest for the economics class',
          host: 'p-thomas',
        ),
        (
          name: 'Vaishali Kamat',
          phone: '12901 55518',
          why: 'Rehearsal with the drama club',
          host: 'p-anjali',
        ),
        (name: 'Mohan Lal', phone: '12112 55543', why: 'New lamps for the stairs', host: 'p-vinay'),
        (
          name: 'Asha Rathod',
          phone: '13631 55527',
          why: 'Looks at a room for her daughter',
          host: 'p-nisha',
        ),
        (
          name: 'Dr. Gopal Nair',
          phone: '12470 55538',
          why: 'Speaks in the systems class',
          host: 'p-arvind',
        ),
        (
          name: 'Sudha Menon',
          phone: '14950 55546',
          why: 'Poems for the reading evening',
          host: 'p-anjali',
        ),
        (
          name: 'Harish Gowda',
          phone: '12863 55509',
          why: 'Spare parts for the lift',
          host: 'p-vinay',
        ),
        (
          name: 'Mahesh Gaikwad',
          phone: '12190 55557',
          why: 'Fresh milk and curd',
          host: 'p-devika',
        ),
      ])
        if (campus.gate.visitors.every((v) => v.name != g.name || v.status == VisitorStatus.left))
          g,
    ]);
    if (next == null) return;
    campus.gate.invite(
      name: next.name,
      phone: next.phone,
      purpose: next.why,
      hostId: next.host,
      expectedAt: _now.add(Duration(minutes: 5 + _dice.nextInt(20))),
      by: next.host,
    );
  }

  /// A resident asks for an out-pass that their guardian has signed already.
  void _pass() {
    if (campus.outpass.toStamp.length >= _enough) return;
    final p = _pick([
      for (final p in _residents)
        if (campus.outpass.activeOf(p.id) == null) p,
    ]);
    final (reason, to) = _pick(const [
      ('Dentist', 'Civil Lines'),
      ('Lunch with my parents', 'Old Town, Vanagiri'),
      ('New glasses', 'City Centre'),
      ('Bank account', 'Civil Lines'),
      ('Cricket boots', 'Old Town, Vanagiri'),
      ('Meeting my sister at the train', 'Vanagiri Station'),
    ])!;
    if (p == null) return;
    // For today while enough of the day is left, else for tomorrow.
    final today = _now.hour >= 7 && _now.hour < 15;
    DateTime at(int hour) => dayPlus(_now, today ? 0 : 1, hour * 60);
    final pass = campus.outpass.request(
      studentId: p.id,
      kind: PassKind.outing,
      reason: reason,
      destination: to,
      leaveAt: at(today ? _now.hour + 2 : 10),
      backBy: at(today ? 20 : 17),
    );
    campus.outpass.consent(pass.id);
  }

  /// Something is broken in a room.
  void _repair() {
    if (campus.jobs.withStatus(JobStatus.raised).length >= _enough) return;
    final p = _pick(_residents);
    final fault = _pick([
      for (final f in const [
        (JobKind.water, 'Leaking tap', 'It drips into the bucket all night.'),
        (JobKind.water, 'Drain is blocked', 'The water stands to the ankles.'),
        (JobKind.power, 'Dead socket', 'The one next to the bed. The other one works.'),
        (JobKind.power, 'Light does not come on', 'We changed the tube. It is not the tube.'),
        (JobKind.furniture, 'Loose chair leg', 'It holds for as long as nobody laughs.'),
        (JobKind.network, 'Weak Wi-Fi signal', 'Two bars at the door, none at the desk.'),
        (JobKind.cleaning, 'Cobwebs in the corner', 'Above the wardrobe, out of reach.'),
        (JobKind.other, 'Window does not close', 'It rains in on the desk.'),
        (JobKind.other, 'Lock is stuck', 'It takes both of us to turn the key.'),
      ])
        if (!campus.jobs.openJobs.any((j) => j.title == f.$2)) f,
    ]);
    if (p != null && fault != null) {
      campus.jobs.raise(
        kind: fault.$1,
        title: fault.$2,
        detail: fault.$3,
        place: 'Kaveri ${p.room}',
        by: p.id,
      );
    }
  }

  /// A student asks the registrar for a document.
  void _paper() {
    final papers = campus.papers;
    if (papers.pending.length >= _enough) return;
    final p = _pick([
      for (final p in campus.people.students)
        if (p.id != Cast.student && papers.of(p.id).isEmpty) p,
    ]);
    final (kind, why) = _pick(const [
      (PaperKind.bonafide, 'Opening a bank account'),
      (PaperKind.bonafide, 'Passport application'),
      (PaperKind.bonafide, 'Scholarship from the state'),
      (PaperKind.transcript, 'A summer internship'),
      (PaperKind.transcript, 'Applying for an exchange semester'),
      (PaperKind.idCard, 'Left it on the Station bus'),
      (PaperKind.idCard, 'It went through the wash'),
    ])!;
    if (p != null) papers.ask(p.id, kind, why);
  }

  /// A member of the staff asks for a day of leave in the coming week.
  void _leave() {
    final leave = campus.leave;
    if (leave.pending.length >= _enough) return;
    final p = _pick([
      for (final p in campus.people.staff)
        if (!Cast.byRole.containsValue(p.id) && leave.of(p.id).isEmpty) p,
    ]);
    var day = dayPlus(_now, 2 + _dice.nextInt(5));
    if (day.weekday == DateTime.sunday) day = dayPlus(day, 1);
    final why = _pick(const [
      'A wedding in the family',
      'Moving house',
      'Medical check-up',
      'A parents’ meeting at school',
    ])!;
    if (p != null) leave.ask(personId: p.id, from: day, to: day, reason: why);
  }

  /// Somebody reserves a book of which a copy is on the shelf.
  void _reader() {
    final library = campus.library;
    if (library.holds.where(library.kept).length >= _enough) return;
    final book = _pick([
      for (final b in library.books)
        if (library.available(b.id) > library.holds.where((h) => h.bookId == b.id).length) b,
    ]);
    final p = _pick([
      for (final p in campus.people.students)
        if (p.id != Cast.student &&
            library.openLoansOf(p.id).isEmpty &&
            !library.holds.any((h) => h.personId == p.id))
          p,
    ]);
    if (book != null && p != null) library.reserve(book.id, p.id);
  }

  void _enquiry() {
    final admissions = campus.admissions;
    if (admissions.count(Stage.enquiry) >= 14) return;
    final next = _pick([
      for (final n in const [
        ('Asmi Rana', 'Leh'),
        ('Rudra Shinde', 'Pune'),
        ('Heena Lal', 'Bhopal'),
        ('Kelvin Thomas', 'Vizag'),
        ('Shreya Basu', 'Ranchi'),
        ('Akash Hiremath', 'Dharwad'), //
        ('Pavitra Iyer', 'Madurai'),
        ('Tashi Namgyal', 'Leh'),
        ('Nikhil Menon', 'Kochi'),
        ('Zeel Sheth', 'Surat'),
        ('Gagan Bedi', 'Jaipur'),
        ('Mrunal Jadhav', 'Nashik'), //
      ])
        if (!admissions.all.any((a) => a.name == n.$1)) n,
    ]);
    if (next == null) return;
    final a = admissions.enquire(
      name: next.$1,
      programmeId: _pick(AdmissionStore.programmes)!.id,
      city: next.$2,
      phone: '13${10 + _dice.nextInt(80)}0 555${10 + _dice.nextInt(80)}',
      source: _pick(const ['Website', 'Phone call', 'Friend'])!,
      score: 55 + _dice.nextInt(42),
    );
    campus.inbox.sendRole(
      Role.admissions,
      glyph: InboxGlyph.admission,
      title: 'New enquiry from ${a.city}',
      body: '${a.name}, ${admissions.programme(a.programmeId).name}.',
      link: AppLink(LinkKind.applicant, a.id),
    );
  }

  /// Somebody walks into the clinic without a booking. This happens at night too.
  void _patient() {
    final health = campus.health;
    if (health.queue.length >= _enough) return;
    final p = _pick([
      for (final p in campus.people.students)
        if (p.id != Cast.student && !health.of(p.id).any((v) => sameDay(v.at, _now))) p,
    ]);
    if (p == null) return;
    final reason = _pick(const [
      'Cold and cough',
      'Cut on the hand',
      'Dizzy after practice',
      'Back pain',
      'Follow-up visit',
    ])!;
    health.book(personId: p.id, reason: reason, at: _now, here: true);
  }
}
