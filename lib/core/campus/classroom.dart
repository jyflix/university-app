import 'dart:math' as math;

import 'inbox.dart';
import 'link.dart';
import 'people.dart';
import 'store.dart';
import 'timetable.dart';
import 'university.dart';

enum Mark { present, late, absent, excused }

/// How often one student came to one course.
class Tally {
  Tally(this.held, this.present);
  int held;
  int present;

  double get rate => held == 0 ? 1 : present / held;

  /// Classes that can still be missed without dropping under the bar.
  int get canMiss => math.max(0, (present / University.attendanceBar - held).floor());

  /// Classes in a row needed to climb back over the bar.
  int get mustAttend => rate >= University.attendanceBar
      ? 0
      : ((University.attendanceBar * held - present) / (1 - University.attendanceBar)).ceil();
}

/// The register for one class on one day.
class Register {
  Register({required this.sessionId, required this.section, required this.code, Map<String, Mark>? marks, this.submittedAt})
      : marks = marks ?? {};
  final String sessionId;
  final String section;
  final String code;
  final Map<String, Mark> marks;
  DateTime? submittedAt;

  bool get submitted => submittedAt != null;
  int count(Mark m) => marks.values.where((v) => v == m).length;
}

class AttendanceStore extends CampusStore {
  @override
  String get key => 'attendance';

  final Map<String, Map<String, Tally>> _tallies = {};
  final Map<String, Register> _registers = {};

  Map<String, Tally> tallies(String studentId) => _tallies[studentId] ?? const {};

  Tally tally(String studentId, String code) =>
      _tallies.putIfAbsent(studentId, () => {}).putIfAbsent(code, () => Tally(0, 0));

  double overall(String studentId) {
    final t = tallies(studentId).values;
    final held = t.fold(0, (s, x) => s + x.held);
    return held == 0 ? 1 : t.fold(0, (s, x) => s + x.present) / held;
  }

  /// Average attendance of a section in one course.
  double sectionRate(String section, String code) {
    final list = campus.people.section(section);
    if (list.isEmpty) return 0;
    return list.fold(0.0, (s, p) => s + tally(p.id, code).rate) / list.length;
  }

  /// Share of classes attended per day for the last [days] days, oldest first.
  /// Null on days without classes.
  List<double?> dayLog(String studentId, {int days = 84}) {
    final rate = overall(studentId);
    final today = campus.clock.today;
    return [
      for (var i = days - 1; i >= 0; i--)
        () {
          final d = DateTime(today.year, today.month, today.day - i);
          if (d.weekday == DateTime.sunday || i == 0) return null;
          final dice = Dice(stableHash('$studentId ${d.year}-${d.month}-${d.day}'));
          final roll = dice.unit();
          if (roll < (1 - rate) * .55) return 0.0;
          if (roll < (1 - rate) * 1.6) return .5;
          return 1.0;
        }(),
    ];
  }

  Register registerFor(ClassSession s) => _registers.putIfAbsent(
      s.id, () => Register(sessionId: s.id, section: s.slot.section, code: s.slot.code));

  Register? registerById(String sessionId) {
    final s = campus.timetable.sessionById(sessionId);
    return s == null ? null : registerFor(s);
  }

  /// Classes that have started but whose register is still open, newest first.
  List<ClassSession> openRegisters(String teacherId) {
    final out = <ClassSession>[];
    for (var d = 0; d < 7 && out.length < 6; d++) {
      final day = DateTime(now.year, now.month, now.day - d);
      for (final s in campus.timetable.teacherDay(teacherId, day).reversed) {
        if (s.cancelled || s.start.isAfter(now)) continue;
        final r = _registers[s.id];
        if (r != null && !r.submitted) out.add(s);
      }
    }
    return out;
  }

  Mark? markOf(String studentId, ClassSession s) {
    final r = _registers[s.id];
    return r == null || !r.submitted ? null : r.marks[studentId];
  }

  void mark(ClassSession s, String studentId, Mark m) {
    final r = registerFor(s);
    if (r.submitted) return;
    r.marks[studentId] = m;
    commit();
  }

  void unmark(ClassSession s, String studentId) {
    final r = registerFor(s);
    if (r.submitted) return;
    r.marks.remove(studentId);
    commit();
  }

  void markRest(ClassSession s, Mark m) {
    final r = registerFor(s);
    if (r.submitted) return;
    for (final p in campus.people.section(s.slot.section)) {
      r.marks.putIfAbsent(p.id, () => m);
    }
    commit();
  }

  /// Closes the register, updates every tally and tells guardians of anyone absent.
  void submit(ClassSession s) {
    final r = registerFor(s);
    if (r.submitted) return;
    r.submittedAt = now;
    for (final p in campus.people.section(s.slot.section)) {
      final m = r.marks.putIfAbsent(p.id, () => Mark.present);
      if (m == Mark.excused) continue;
      final t = tally(p.id, s.slot.code);
      t.held++;
      if (m != Mark.absent) t.present++;
      if (m == Mark.absent) {
        campus.inbox.send(
          to: p.id,
          glyph: InboxGlyph.classes,
          title: 'Marked absent in ${s.course.name}',
          body: 'You are at ${(t.rate * 100).round()}% in this course.',
          link: AppLink(LinkKind.register, s.id),
        );
        if (p.guardianId != null) {
          campus.inbox.send(
            to: p.guardianId!,
            glyph: InboxGlyph.classes,
            title: '${p.first} missed ${s.course.name}',
            body: 'Attendance in this course is now ${(t.rate * 100).round()}%.',
            link: AppLink(LinkKind.register, s.id),
          );
        }
      }
    }
    commit();
  }

  @override
  void seed() {
    _tallies.clear();
    _registers.clear();
    const mine = {
      'CS201': (31, 28),
      'CS203': (30, 23),
      'CS205': (24, 21),
      'MA202': (32, 24),
      'HS204': (22, 15),
    };
    for (final p in campus.people.students) {
      if (p.section == null) continue;
      final codes = switch (p.section) {
        'CS-2A' => TimetableStore.attended,
        'CS-2B' => const ['CS201'],
        _ => const ['CS401'],
      };
      final d = Dice(stableHash(p.id));
      final habit = d.chance(.16) ? .58 + d.unit() * .14 : .78 + d.unit() * .2;
      _tallies[p.id] = {
        for (final c in codes)
          c: () {
            if (p.id == Cast.student) return Tally(mine[c]!.$1, mine[c]!.$2);
            final held = mine[c]?.$1 ?? 29;
            return Tally(held, (held * (habit + d.unit() * .08 - .04)).round().clamp(0, held));
          }(),
      };
    }
    // Every class already taught today is open. So is the last one of the
    // previous teaching day, so a teacher always has a register to finish.
    for (final p in campus.people.ofRole(Role.teacher)) {
      for (final s in campus.timetable.teacherDay(p.id, now)) {
        if (!s.start.isAfter(now)) registerFor(s);
      }
      for (var d = 1; d < 7; d++) {
        final day = campus.timetable.teacherDay(p.id, DateTime(now.year, now.month, now.day - d));
        if (day.isEmpty) continue;
        registerFor(day.last);
        break;
      }
    }
    notifyListeners();
  }

  @override
  Json toJson() => {
        'tallies': {
          for (final e in _tallies.entries)
            e.key: {for (final t in e.value.entries) t.key: [t.value.held, t.value.present]},
        },
        'registers': [
          for (final r in _registers.values)
            {
              'id': r.sessionId,
              'sec': r.section,
              'code': r.code,
              'marks': {for (final m in r.marks.entries) m.key: m.value.name},
              'at': toMs(r.submittedAt),
            },
        ],
      };

  @override
  void fromJson(Json json) {
    _tallies.clear();
    _registers.clear();
    (json['tallies'] as Map).forEach((id, courses) {
      _tallies[id as String] = {
        for (final e in (courses as Map).entries)
          e.key as String: Tally((e.value as List)[0] as int, (e.value as List)[1] as int),
      };
    });
    for (final r in listOf(
        json['registers'],
        (j) => Register(
              sessionId: j['id'] as String,
              section: j['sec'] as String,
              code: j['code'] as String,
              marks: {
                for (final e in (j['marks'] as Map).entries)
                  e.key as String: enumOf(Mark.values, e.value, Mark.present),
              },
              submittedAt: fromMs(j['at']),
            ))) {
      _registers[r.sessionId] = r;
    }
    notifyListeners();
  }
}

class Assignment {
  Assignment({
    required this.id,
    required this.code,
    required this.title,
    required this.brief,
    required this.due,
    required this.points,
    required this.postedAt,
    this.section = 'CS-2A',
  });
  final String id;
  final String code;
  final String section;
  final String title;
  final String brief;
  final DateTime due;
  final int points;
  final DateTime postedAt;
}

class Submission {
  Submission({
    required this.assignmentId,
    required this.studentId,
    required this.at,
    required this.fileName,
    this.note = '',
    this.score,
    this.feedback,
  });
  final String assignmentId;
  final String studentId;
  final DateTime at;
  final String fileName;
  final String note;
  int? score;
  String? feedback;

  bool get marked => score != null;
}

enum WorkState { open, submitted, marked, missed }

class WorkStore extends CampusStore {
  @override
  String get key => 'work';

  final List<Assignment> all = [];
  final List<Submission> _subs = [];

  Assignment byId(String id) => all.firstWhere((a) => a.id == id);

  List<Assignment> forSection(String section) =>
      [for (final a in all) if (a.section == section) a]..sort((a, b) => a.due.compareTo(b.due));

  List<Assignment> byTeacher(String teacherId) =>
      [for (final a in all) if (campus.timetable.course(a.code).teacherId == teacherId) a]
        ..sort((a, b) => b.due.compareTo(a.due));

  Submission? submission(String assignmentId, String studentId) {
    for (final s in _subs) {
      if (s.assignmentId == assignmentId && s.studentId == studentId) return s;
    }
    return null;
  }

  List<Submission> submissions(String assignmentId) =>
      [for (final s in _subs) if (s.assignmentId == assignmentId) s];

  List<Submission> unmarked(String assignmentId) =>
      [for (final s in _subs) if (s.assignmentId == assignmentId && !s.marked) s];

  WorkState stateOf(Assignment a, String studentId) {
    final s = submission(a.id, studentId);
    if (s != null) return s.marked ? WorkState.marked : WorkState.submitted;
    return a.due.isBefore(now) ? WorkState.missed : WorkState.open;
  }

  Assignment post({
    required String code,
    required String section,
    required String title,
    required String brief,
    required DateTime due,
    required int points,
  }) {
    final a = Assignment(
      id: campus.nextId('w'),
      code: code,
      section: section,
      title: title,
      brief: brief,
      due: due,
      points: points,
      postedAt: now,
    );
    all.add(a);
    if (section == 'CS-2A') {
      campus.inbox.send(
        to: Cast.student,
        glyph: InboxGlyph.work,
        title: 'New work in ${campus.timetable.course(code).name}',
        body: title,
        link: AppLink(LinkKind.work, a.id),
      );
    }
    commit();
    return a;
  }

  void submit(String assignmentId, String studentId, {required String fileName, String note = ''}) {
    if (submission(assignmentId, studentId) != null) return;
    final a = byId(assignmentId);
    _subs.add(Submission(assignmentId: assignmentId, studentId: studentId, at: now, fileName: fileName, note: note));
    campus.inbox.send(
      to: campus.timetable.course(a.code).teacherId,
      glyph: InboxGlyph.work,
      title: '${campus.people.byId(studentId).name} handed in ${a.title}',
      body: fileName,
      link: AppLink(LinkKind.work, a.id),
    );
    commit();
  }

  /// Takes work back while it is unmarked and before the deadline.
  void withdraw(String assignmentId, String studentId) {
    _subs.removeWhere((s) => s.assignmentId == assignmentId && s.studentId == studentId && !s.marked);
    commit();
  }

  void grade(String assignmentId, String studentId, {required int score, String? feedback}) {
    final s = submission(assignmentId, studentId);
    if (s == null) return;
    s
      ..score = score
      ..feedback = feedback;
    final a = byId(assignmentId);
    final p = campus.people.byId(studentId);
    campus.inbox.send(
      to: studentId,
      glyph: InboxGlyph.work,
      title: '${a.title}: $score out of ${a.points}',
      body: feedback == null || feedback.isEmpty ? 'Marked.' : feedback,
      link: AppLink(LinkKind.work, a.id),
    );
    if (p.guardianId != null) {
      campus.inbox.send(
        to: p.guardianId!,
        glyph: InboxGlyph.work,
        title: '${p.first} scored $score out of ${a.points}',
        body: '${a.title}, ${campus.timetable.course(a.code).name}',
        link: AppLink(LinkKind.work, a.id),
      );
    }
    commit();
  }

  @override
  void seed() {
    final t = campus.clock.today;
    DateTime due(int days, [int hour = 23, int minute = 59]) => DateTime(t.year, t.month, t.day + days, hour, minute);
    all
      ..clear()
      ..addAll([
        Assignment(id: 'w-1', code: 'CS201', title: 'Linked list toolkit', brief: 'Write insert, delete and reverse for a singly linked list. Give the cost of each in one line.', due: due(-3), points: 20, postedAt: due(-12, 10)),
        Assignment(id: 'w-2', code: 'CS201', title: 'Stack machine', brief: 'Evaluate postfix expressions with a stack you wrote yourself. Handle divide by zero without crashing.', due: due(1), points: 20, postedAt: due(-6, 10)),
        Assignment(id: 'w-3', code: 'CS201', title: 'Binary search tree', brief: 'Insert, delete and in-order walk. Draw the tree after each of the ten operations in the sheet.', due: due(6), points: 30, postedAt: due(-1, 10)),
        Assignment(id: 'w-4', code: 'MA202', title: 'Problem set 5: Bayes', brief: 'Questions 1 to 8. Show the prior and the posterior for each one.', due: due(0), points: 10, postedAt: due(-7, 10)),
        Assignment(id: 'w-5', code: 'CS203', title: 'Pipeline hazards', brief: 'Find every hazard in the listing and say how you would remove it.', due: due(3), points: 15, postedAt: due(-4, 10)),
        Assignment(id: 'w-6', code: 'HS204', title: 'Price the canteen', brief: 'An op-ed of 600 words: should the thali cost more? Use one real number from campus.', due: due(8), points: 25, postedAt: due(-2, 10)),
        Assignment(id: 'w-7', code: 'CS205', title: 'Graph colouring proof', brief: 'Prove that every planar graph on this sheet can be coloured with four colours.', due: due(-6), points: 10, postedAt: due(-14, 10)),
        Assignment(id: 'w-8', code: 'CS401', section: 'CS-4A', title: 'Interval scheduling', brief: 'Give a greedy algorithm, then prove that it is optimal.', due: due(2), points: 25, postedAt: due(-5, 10)),
      ]);
    _subs.clear();
    void hand(String a, String who, int minutesAgo, String file, [int? score, String? feedback]) => _subs.add(Submission(
          assignmentId: a,
          studentId: who,
          at: now.subtract(Duration(minutes: minutesAgo)),
          fileName: file,
          score: score,
          feedback: feedback,
        ));
    hand('w-1', Cast.student, 5200, 'ira_list_toolkit.pdf', 17, 'Clean reverse. Say why inserting at the tail is linear here.');
    hand('w-5', Cast.student, 900, 'hazards_ira.pdf');
    hand('w-7', Cast.student, 9200, 'colouring.pdf', 9, 'Nice case split.');
    final sec = campus.people.section('CS-2A').where((p) => p.id != Cast.student).toList();
    for (final (i, p) in sec.indexed) {
      final d = Dice(stableHash(p.id) + 3);
      final file = '${p.first.toLowerCase()}_${p.roll}.pdf';
      hand('w-1', p.id, 5000 + d.next(4000), file, 11 + d.next(9), null);
      if (i < 21) hand('w-2', p.id, 20 + i * 47 + d.next(40), file);
    }
    for (final (i, p) in campus.people.section('CS-4A').indexed) {
      if (i < 9) hand('w-8', p.id, 60 + i * 130, '${p.first.toLowerCase()}_greedy.pdf');
    }
    notifyListeners();
  }

  @override
  Json toJson() => {
        'all': [
          for (final a in all)
            {'id': a.id, 'c': a.code, 's': a.section, 't': a.title, 'b': a.brief, 'd': toMs(a.due), 'p': a.points, 'at': toMs(a.postedAt)},
        ],
        'subs': [
          for (final s in _subs)
            {'a': s.assignmentId, 'who': s.studentId, 'at': toMs(s.at), 'f': s.fileName, 'n': s.note, 'sc': s.score, 'fb': s.feedback},
        ],
      };

  @override
  void fromJson(Json json) {
    all
      ..clear()
      ..addAll(listOf(
          json['all'],
          (j) => Assignment(
                id: j['id'] as String,
                code: j['c'] as String,
                section: j['s'] as String,
                title: j['t'] as String,
                brief: j['b'] as String,
                due: fromMs(j['d'])!,
                points: j['p'] as int,
                postedAt: fromMs(j['at'])!,
              )));
    _subs
      ..clear()
      ..addAll(listOf(
          json['subs'],
          (j) => Submission(
                assignmentId: j['a'] as String,
                studentId: j['who'] as String,
                at: fromMs(j['at'])!,
                fileName: j['f'] as String,
                note: j['n'] as String? ?? '',
                score: j['sc'] as int?,
                feedback: j['fb'] as String?,
              )));
    notifyListeners();
  }
}

class CourseGrade {
  const CourseGrade(this.code, this.name, this.credits, this.marks);
  final String code;
  final String name;
  final int credits;
  final int marks;

  int get points => switch (marks) {
        >= 90 => 10,
        >= 80 => 9,
        >= 70 => 8,
        >= 60 => 7,
        >= 50 => 6,
        >= 40 => 5,
        _ => 0,
      };
  String get letter => switch (points) { 10 => 'O', 9 => 'A+', 8 => 'A', 7 => 'B+', 6 => 'B', 5 => 'C', _ => 'F' };
}

class Term {
  const Term(this.id, this.name, this.grades);
  final String id;
  final String name;
  final List<CourseGrade> grades;

  int get credits => grades.fold(0, (s, g) => s + g.credits);
  double get sgpa => grades.fold(0, (s, g) => s + g.credits * g.points) / credits;
}

class Exam {
  const Exam({required this.code, required this.start, required this.minutes, required this.hall, required this.seat});
  final String code;
  final DateTime start;
  final int minutes;
  final String hall;
  final String seat;
}

/// Exams ahead and results behind, for the signed-in student.
class ExamStore extends CampusStore {
  @override
  String get key => 'exams';

  static const terms = [
    Term('t1', 'Semester 1', [
      CourseGrade('CS101', 'Programming in C', 4, 84),
      CourseGrade('MA101', 'Calculus', 4, 71),
      CourseGrade('PH101', 'Physics', 4, 76),
      CourseGrade('EN101', 'English', 2, 88),
      CourseGrade('ME101', 'Engineering Drawing', 3, 81),
    ]),
    Term('t2', 'Semester 2', [
      CourseGrade('CS102', 'Object-Oriented Programming', 4, 87),
      CourseGrade('MA102', 'Linear Algebra', 4, 79),
      CourseGrade('EE101', 'Basic Electronics', 4, 74),
      CourseGrade('CH101', 'Chemistry', 3, 82),
      CourseGrade('HS101', 'Design Thinking', 2, 93),
    ]),
    Term('t3', 'Semester 3', [
      CourseGrade('CS103', 'Digital Logic', 4, 91),
      CourseGrade('MA201', 'Differential Equations', 4, 78),
      CourseGrade('CS105', 'Python Workshop', 2, 95),
      CourseGrade('CS107', 'Data Handling', 4, 86),
      CourseGrade('HS102', 'Ethics', 2, 83),
    ]),
  ];

  final Set<String> _opened = {};
  List<Exam> _exams = [];

  List<Exam> get exams => _exams;
  bool opened(String termId) => _opened.contains(termId);
  Term term(String id) => terms.firstWhere((t) => t.id == id);

  /// Grade average across every term that has been opened.
  double get cgpa {
    final seen = [for (final t in terms) if (opened(t.id)) ...t.grades];
    if (seen.isEmpty) return 0;
    return seen.fold(0, (s, g) => s + g.credits * g.points) / seen.fold(0, (s, g) => s + g.credits);
  }

  void open(String termId) {
    _opened.add(termId);
    commit();
  }

  @override
  void seed() {
    _opened
      ..clear()
      ..addAll(['t1', 't2']);
    _build();
    notifyListeners();
  }

  void _build() {
    var d = campus.clock.today.add(const Duration(days: 9));
    DateTime next() {
      while (d.weekday == DateTime.sunday) {
        d = DateTime(d.year, d.month, d.day + 1);
      }
      final at = DateTime(d.year, d.month, d.day, 10);
      d = DateTime(d.year, d.month, d.day + 2);
      return at;
    }

    _exams = [
      Exam(code: 'CS201', start: next(), minutes: 120, hall: 'Exam Hall 1', seat: 'C-14'),
      Exam(code: 'MA202', start: next(), minutes: 120, hall: 'Exam Hall 1', seat: 'F-09'),
      Exam(code: 'CS203', start: next(), minutes: 120, hall: 'Exam Hall 2', seat: 'A-22'),
      Exam(code: 'CS205', start: next(), minutes: 90, hall: 'Exam Hall 2', seat: 'D-05'),
      Exam(code: 'HS204', start: next(), minutes: 90, hall: 'Exam Hall 1', seat: 'B-17'),
    ];
  }

  @override
  Json toJson() => {'opened': _opened.toList()};

  @override
  void fromJson(Json json) {
    _opened
      ..clear()
      ..addAll((json['opened'] as List).cast<String>());
    _build();
    notifyListeners();
  }
}

/// A question asked to a whole section at once.
class Poll {
  Poll({required this.id, required this.byId, required this.section, required this.question, required this.options, required this.at, this.open = true, Map<String, int>? votes})
      : votes = votes ?? {};
  final String id;
  final String byId;
  final String section;
  final String question;
  final List<String> options;
  final DateTime at;
  bool open;
  final Map<String, int> votes;

  int countFor(int option) => votes.values.where((v) => v == option).length;
  double share(int option) => votes.isEmpty ? 0 : countFor(option) / votes.length;
}

class PollStore extends CampusStore {
  @override
  String get key => 'polls';

  final List<Poll> all = [];

  Poll byId(String id) => all.firstWhere((p) => p.id == id);
  List<Poll> forSection(String section) => [for (final p in all) if (p.section == section) p];
  Poll? liveFor(String section) {
    for (final p in all) {
      if (p.section == section && p.open) return p;
    }
    return null;
  }

  Poll ask({required String byId, required String section, required String question, required List<String> options}) {
    final p = Poll(id: campus.nextId('pl'), byId: byId, section: section, question: question, options: options, at: now);
    all.insert(0, p);
    if (section == 'CS-2A') {
      campus.inbox.send(
        to: Cast.student,
        glyph: InboxGlyph.classes,
        title: '${campus.people.byId(byId).styled} asked the class a question',
        body: question,
        link: AppLink(LinkKind.poll, p.id),
      );
    }
    commit();
    return p;
  }

  void vote(String pollId, String personId, int option) {
    final p = byId(pollId);
    if (!p.open) return;
    p.votes[personId] = option;
    commit();
  }

  void close(String pollId) {
    byId(pollId).open = false;
    commit();
  }

  @override
  void seed() {
    all.clear();
    final sec = campus.people.section('CS-2A');
    final d = Dice(41);
    all.add(Poll(
      id: 'pl-1',
      byId: Cast.teacher,
      section: 'CS-2A',
      question: 'What does popping an empty stack cost you?',
      options: const ['Nothing', 'An underflow error', 'A memory leak', 'A silent zero'],
      at: now.subtract(const Duration(minutes: 9)),
      votes: {for (final p in sec.where((p) => p.id != Cast.student).take(17)) p.id: d.pick(const [1, 1, 1, 0, 3, 2, 1])},
    ));
    notifyListeners();
  }

  @override
  Json toJson() => {
        'all': [
          for (final p in all)
            {'id': p.id, 'by': p.byId, 's': p.section, 'q': p.question, 'o': p.options, 'at': toMs(p.at), 'open': p.open, 'v': p.votes},
        ],
      };

  @override
  void fromJson(Json json) {
    all
      ..clear()
      ..addAll(listOf(
          json['all'],
          (j) => Poll(
                id: j['id'] as String,
                byId: j['by'] as String,
                section: j['s'] as String,
                question: j['q'] as String,
                options: (j['o'] as List).cast<String>(),
                at: fromMs(j['at'])!,
                open: j['open'] as bool,
                votes: (j['v'] as Map).cast<String, int>(),
              )));
    notifyListeners();
  }
}
