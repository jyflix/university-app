import '../fmt.dart';
import 'inbox.dart';
import 'link.dart';
import 'people.dart';
import 'store.dart';

/// Homework that a teacher has given to a section. [points] is the best score.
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

  /// When it can no longer be handed in: a week after it is due.
  DateTime get shut => dayPlus(due, 7, due.hour * 60 + due.minute);

  /// How late work handed in at [at] is, in words: `2 days late`, `3 h late`.
  /// Null when it is in time.
  String? lateAt(DateTime at) {
    if (!at.isAfter(due)) return null;
    final by = at.difference(due);
    return '${by.inHours < 24 ? Fmt.span(by.inMinutes < 1 ? const Duration(minutes: 1) : by) : Fmt.plural(by.inDays, 'day')} late';
  }
}

/// What one student handed in for an [Assignment]. It is marked once it has a
/// [score].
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

/// How an assignment stands for one student. When it is [late], it can still be
/// handed in. When it is [missed], it cannot.
enum WorkState { open, late, submitted, marked, missed }

/// Homework: what teachers give out, what students hand in, and the marks.
///
/// Handing in tells the teacher of the course ([Campus.timetable] knows who that
/// is), and marking tells the student and the guardian. It changes no other
/// store, except for the messages that go to [Campus.inbox].
class WorkStore extends CampusStore {
  @override
  String get key => 'work';

  final List<Assignment> all = [];
  final List<Submission> _subs = [];

  Assignment byId(String id) => all.firstWhere((a) => a.id == id);

  List<Assignment> forSection(String section) => [
    for (final a in all)
      if (a.section == section) a,
  ]..sort((a, b) => a.due.compareTo(b.due));

  List<Assignment> byTeacher(String teacherId) => [
    for (final a in all)
      if (campus.timetable.course(a.code).teacherId == teacherId) a,
  ]..sort((a, b) => b.due.compareTo(a.due));

  /// What a student still has to hand in, by the day it is due, so late work
  /// comes first. [p] must have a section.
  List<Assignment> toHandIn(Person p) => [
    for (final a in forSection(p.section!))
      if (stateOf(a, p.id) case WorkState.open || WorkState.late) a,
  ];

  Submission? submission(String assignmentId, String studentId) {
    for (final s in _subs) {
      if (s.assignmentId == assignmentId && s.studentId == studentId) return s;
    }
    return null;
  }

  List<Submission> submissions(String assignmentId) => [
    for (final s in _subs)
      if (s.assignmentId == assignmentId) s,
  ];

  List<Submission> unmarked(String assignmentId) => [
    for (final s in _subs)
      if (s.assignmentId == assignmentId && !s.marked) s,
  ];

  WorkState stateOf(Assignment a, String studentId) {
    final s = submission(a.id, studentId);
    if (s != null) return s.marked ? WorkState.marked : WorkState.submitted;
    return a.shut.isBefore(now)
        ? WorkState.missed
        : (a.due.isBefore(now) ? WorkState.late : WorkState.open);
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
        body: '$title. Due ${Fmt.dayTimeIn(due, now)}.',
        link: AppLink(LinkKind.work, a.id),
      );
    }
    commit();
    return a;
  }

  void submit(String assignmentId, String studentId, {required String fileName, String note = ''}) {
    final a = byId(assignmentId);
    if (submission(assignmentId, studentId) != null || a.shut.isBefore(now)) return;
    _subs.add(
      Submission(
        assignmentId: assignmentId,
        studentId: studentId,
        at: now,
        fileName: fileName,
        note: note,
      ),
    );
    final late = a.lateAt(now);
    campus.inbox.send(
      to: campus.timetable.course(a.code).teacherId,
      glyph: InboxGlyph.work,
      title: _handedIn(a, studentId),
      body: late == null ? fileName : '${late[0].toUpperCase()}${late.substring(1)}. $fileName',
      link: AppLink(LinkKind.work, a.id),
    );
    commit();
  }

  String _handedIn(Assignment a, String studentId) =>
      '${campus.people.byId(studentId).name} handed in ${a.title}';

  /// Takes work back, unless it is marked. The deadline is not checked here: the
  /// page offers this only before it. If the teacher has not read the message
  /// about the work yet, that goes too.
  void withdraw(String assignmentId, String studentId) {
    _subs.removeWhere(
      (s) => s.assignmentId == assignmentId && s.studentId == studentId && !s.marked,
    );
    campus.inbox.forget(
      AppLink(LinkKind.work, assignmentId),
      title: _handedIn(byId(assignmentId), studentId),
    );
    commit();
  }

  void grade(String assignmentId, String studentId, {required int score, String? feedback}) {
    final s = submission(assignmentId, studentId);
    if (s == null || s.score == score && s.feedback == feedback) return;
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
    DateTime due(int days, [int hour = 23, int minute = 59]) =>
        DateTime(t.year, t.month, t.day + days, hour, minute);
    all
      ..clear()
      ..addAll([
        Assignment(
          id: 'w-1',
          code: 'CS201',
          title: 'Linked list toolkit',
          brief: 'Write insert, delete and reverse for a singly linked list. Give the cost of each in one line.',
          due: due(-3),
          points: 20,
          postedAt: due(-12, 10),
        ),
        Assignment(
          id: 'w-2',
          code: 'CS201',
          title: 'Stack machine',
          brief: 'Evaluate postfix expressions with a stack you wrote yourself. Handle divide by zero without crashing.',
          due: due(1),
          points: 20,
          postedAt: due(-6, 10),
        ),
        Assignment(
          id: 'w-3',
          code: 'CS201',
          title: 'Binary search tree',
          brief: 'Insert, delete and in-order walk. Draw the tree after each of the ten operations in the sheet.',
          due: due(6),
          points: 30,
          postedAt: due(-1, 10),
        ),
        Assignment(
          id: 'w-4',
          code: 'MA202',
          title: 'Problem set 5: Bayes',
          brief: 'Questions 1 to 8. Show the prior and the posterior for each one.',
          due: due(0),
          points: 10,
          postedAt: due(-7, 10),
        ),
        Assignment(
          id: 'w-5',
          code: 'CS203',
          title: 'Pipeline hazards',
          brief: 'Find every hazard in the listing and say how you would remove it.',
          due: due(3),
          points: 15,
          postedAt: due(-4, 10),
        ),
        Assignment(
          id: 'w-6',
          code: 'HS204',
          title: 'Price the canteen',
          brief:
              'An op-ed of 600 words: should the thali cost more? Use one real number from campus.',
          due: due(8),
          points: 25,
          postedAt: due(-2, 10),
        ),
        Assignment(
          id: 'w-7',
          code: 'CS205',
          title: 'Graph colouring proof',
          brief: 'Prove that every planar graph on this sheet can be coloured with four colours.',
          due: due(-6),
          points: 10,
          postedAt: due(-14, 10),
        ),
        Assignment(
          id: 'w-8',
          code: 'CS401',
          section: 'CS-4A',
          title: 'Interval scheduling',
          brief: 'Give a greedy algorithm, then prove that it is optimal.',
          due: due(2),
          points: 25,
          postedAt: due(-5, 10),
        ),
      ]);
    _subs.clear();
    void hand(String a, String who, int minutesAgo, String file, [int? score, String? feedback]) =>
        _subs.add(
          Submission(
            assignmentId: a,
            studentId: who,
            at: ago(minutesAgo),
            fileName: file,
            score: score,
            feedback: feedback,
          ),
        );
    hand(
      'w-1',
      Cast.student,
      5200,
      'ira_list_toolkit.pdf',
      17,
      'Clean reverse. Say why inserting at the tail is linear here.',
    );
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
        {
          'id': a.id,
          'c': a.code,
          's': a.section,
          't': a.title,
          'b': a.brief,
          'd': toMs(a.due),
          'p': a.points,
          'at': toMs(a.postedAt),
        },
    ],
    'subs': [
      for (final s in _subs)
        {
          'a': s.assignmentId,
          'who': s.studentId,
          'at': toMs(s.at),
          'f': s.fileName,
          'n': s.note,
          'sc': s.score,
          'fb': s.feedback,
        },
    ],
  };

  @override
  void fromJson(Json json) {
    all
      ..clear()
      ..addAll(
        listOf(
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
          ),
        ),
      );
    _subs
      ..clear()
      ..addAll(
        listOf(
          json['subs'],
          (j) => Submission(
            assignmentId: j['a'] as String,
            studentId: j['who'] as String,
            at: fromMs(j['at'])!,
            fileName: j['f'] as String,
            note: j['n'] as String? ?? '',
            score: j['sc'] as int?,
            feedback: j['fb'] as String?,
          ),
        ),
      );
    notifyListeners();
  }
}
