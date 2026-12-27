import 'inbox.dart';
import 'link.dart';
import 'people.dart';
import 'store.dart';

/// The result in one course. [marks] are out of 100, [points] out of 10.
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
  String get letter => switch (points) {
    10 => 'O',
    9 => 'A+',
    8 => 'A',
    7 => 'B+',
    6 => 'B',
    5 => 'C',
    _ => 'F',
  };
}

/// A semester that is over, with its results.
class Term {
  const Term(this.id, this.name, this.grades);
  final String id;
  final String name;
  final List<CourseGrade> grades;

  int get credits => grades.fold(0, (s, g) => s + g.credits);

  /// Grade average of this semester out of 10, weighted by credits.
  double get sgpa => grades.fold(0, (s, g) => s + g.credits * g.points) / credits;
}

/// An exam that is still to come, and where the student sits in it.
class Exam {
  const Exam({
    required this.code,
    required this.start,
    required this.minutes,
    required this.hall,
    required this.seat,
  });
  final String code;
  final DateTime start;
  final int minutes;
  final String hall;
  final String seat;
}

/// The exams ahead and the results so far, for the one student you can sign in
/// as.
///
/// A new result comes in a sealed envelope. The student opens it, and only then
/// can the guardian read it as well. Whether somebody may sit an exam is up to
/// [AttendanceStore.maySit].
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

  /// Grade average out of 10 across every term that has been opened, weighted by
  /// credits. Zero when there is none.
  double get cgpa {
    final seen = [
      for (final t in terms)
        if (opened(t.id)) ...t.grades,
    ];
    if (seen.isEmpty) return 0;
    return seen.fold(0, (s, g) => s + g.credits * g.points) / seen.fold(0, (s, g) => s + g.credits);
  }

  /// The student opens the result of a term. From then on their guardian can read
  /// it too, and gets a message.
  void open(String termId) {
    if (!_opened.add(termId)) return;
    final t = term(termId),
        link = AppLink(LinkKind.result, termId),
        me = campus.people.byId(Cast.student);
    campus.inbox
      ..markSeen(me.id, link)
      ..send(
        to: me.guardianId!,
        glyph: InboxGlyph.work,
        title: '${me.first} opened the ${t.name} result',
        body: '${t.sgpa.toStringAsFixed(2)} out of 10, over ${t.grades.length} courses.',
        link: link,
      );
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
    var d = dayPlus(now, 9);
    DateTime next() {
      if (d.weekday == DateTime.sunday) d = dayPlus(d, 1);
      final at = dayPlus(d, 0, 10 * 60);
      d = dayPlus(d, 2);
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
