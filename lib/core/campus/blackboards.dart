import 'attendance.dart';
import 'blackboard_art.dart';
import 'inbox.dart';
import 'link.dart';
import 'people.dart';
import 'store.dart';
import 'timetable.dart';

/// The chalks that lie on the ledge.
enum ChalkColor { white, yellow, pink, blue }

/// One mark on a blackboard. Its coordinates do not depend on the screen: every
/// board is [Blackboard.wide] by [Blackboard.high] units.
sealed class BoardMark {
  const BoardMark(this.chalk);
  final ChalkColor chalk;
}

/// A line through [points], in the order they were drawn. A single point is a
/// dot.
class BoardLine extends BoardMark {
  const BoardLine(super.chalk, this.points);

  /// The coordinates one after the other: x, y, x, y.
  final List<int> points;
}

/// A piece of text with its middle at [x], [y].
class BoardWord extends BoardMark {
  const BoardWord(super.chalk, this.text, this.x, this.y, [this.size = 62]);
  final String text;
  final int x;
  final int y;
  final int size;
}

/// What was on the board in one class, in the order it was drawn.
class Blackboard {
  Blackboard({
    required this.id,
    required this.sessionId,
    required this.byId,
    required this.at,
    required this.title,
    required this.marks,
  });
  final String id;
  final String sessionId;
  final String byId;
  final DateTime at;

  /// The heading on top of it.
  final String title;
  final List<BoardMark> marks;

  static const wide = 1000, high = 820;

  /// Everything written on it, for screen readers.
  String get words => [
    for (final m in marks)
      if (m is BoardWord) m.text,
  ].join(', ');
}

/// The blackboards that teachers have kept for their classes. Students look at
/// them later instead of copying them, or to see what they missed.
///
/// Each belongs to a class of the timetable ([Campus.timetable]). Keeping one
/// tells the student, in other words if they were marked absent.
class BlackboardStore extends CampusStore {
  @override
  String get key => 'blackboards';

  /// Newest class first.
  final List<Blackboard> all = [];

  Blackboard? forSession(String sessionId) =>
      all.where((b) => b.sessionId == sessionId).firstOrNull;

  /// What [section] had on the board, in every course.
  List<(Blackboard, ClassSession)> forSection(String section) => [
    for (final b in all)
      if (campus.timetable.sessionById(b.sessionId) case final s? when s.slot.section == section)
        (b, s),
  ];

  /// Keeps a board for everyone in the class. A class has one board: keeping
  /// it again replaces what was there.
  Blackboard keep(
    ClassSession s, {
    required String title,
    required List<BoardMark> marks,
    required String byId,
  }) {
    final before = forSession(s.id);
    final b = Blackboard(
      id: before?.id ?? campus.nextId('bb'),
      sessionId: s.id,
      byId: byId,
      at: now,
      title: title,
      marks: List.unmodifiable(marks),
    );
    all
      ..remove(before)
      ..add(b);
    _sort();
    if (campus.people.byId(Cast.student).section == s.slot.section) {
      final away = campus.attendance.markOf(Cast.student, s) == Mark.absent;
      campus.inbox.send(
        to: Cast.student,
        glyph: InboxGlyph.classes,
        title: away
            ? 'What you missed in ${s.course.name}'
            : 'The blackboard from ${s.course.name}',
        body: title,
        link: AppLink(LinkKind.register, s.id),
      );
    }
    commit();
    return b;
  }

  void _sort() {
    DateTime start(Blackboard b) => campus.timetable.sessionById(b.sessionId)!.start;
    all.sort((a, b) => start(b).compareTo(start(a)));
  }

  /// The last classes of a section in a course that are over by now.
  Iterable<ClassSession> _held(String section, String code) sync* {
    for (var d = 0; d < 14; d++) {
      for (final s in campus.timetable.sectionDay(section, dayPlus(now, -d)).reversed) {
        if (s.slot.code == code && !s.cancelled && !s.end.isAfter(now)) yield s;
      }
    }
  }

  @override
  void seed() {
    all.clear();
    final seen = <String, int>{};
    for (final (section, code, title, marks) in exampleBoards()) {
      final n = seen.update('$section $code', (v) => v + 1, ifAbsent: () => 0);
      final s = _held(section, code).elementAtOrNull(n);
      if (s != null) {
        all.add(
          Blackboard(
            id: 'bb-${all.length + 1}',
            sessionId: s.id,
            byId: s.teacherId,
            at: s.end,
            title: title,
            marks: marks,
          ),
        );
      }
    }
    _sort();
    notifyListeners();
  }

  @override
  Json toJson() => {
    'all': [
      for (final b in all)
        {
          'id': b.id,
          's': b.sessionId,
          'by': b.byId,
          'at': toMs(b.at),
          't': b.title,
          'm': [
            for (final m in b.marks)
              switch (m) {
                BoardLine(:final chalk, :final points) => {'c': chalk.name, 'p': points},
                BoardWord(:final chalk, :final text, :final x, :final y, :final size) => {
                  'c': chalk.name,
                  'w': text,
                  'x': x,
                  'y': y,
                  'z': size,
                },
              },
          ],
        },
    ],
  };

  @override
  void fromJson(Json json) {
    BoardMark mark(Json j) {
      final chalk = enumOf(ChalkColor.values, j['c'], ChalkColor.white);
      return j['w'] is String
          ? BoardWord(chalk, j['w'] as String, j['x'] as int, j['y'] as int, j['z'] as int)
          : BoardLine(chalk, (j['p'] as List).cast<int>());
    }

    all
      ..clear()
      ..addAll(
        listOf(
          json['all'],
          (j) => Blackboard(
            id: j['id'] as String,
            sessionId: j['s'] as String,
            byId: j['by'] as String,
            at: fromMs(j['at'])!,
            title: j['t'] as String,
            marks: listOf(j['m'], mark),
          ),
        ),
      );
    notifyListeners();
  }
}
