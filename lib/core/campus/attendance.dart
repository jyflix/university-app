import 'dart:math' as math;

import '../fmt.dart';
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

/// Somebody says a closed register has them wrong.
class MarkQuery {
  MarkQuery({required this.why, required this.at, this.changed, this.answer});
  final String why;
  final DateTime at;

  /// Whether the mark was changed. Null while nobody has looked again.
  bool? changed;

  /// Why it stays.
  String? answer;

  bool get open => changed == null;
}

/// The register for one class on one day.
class Register {
  Register({
    required this.sessionId,
    required this.section,
    required this.code,
    Map<String, Mark>? marks,
    this.submittedAt,
    Map<String, MarkQuery>? queries,
  }) : marks = marks ?? {},
       queries = queries ?? {};
  final String sessionId;
  final String section;
  final String code;
  final Map<String, Mark> marks;

  /// Who wants their mark looked at again.
  final Map<String, MarkQuery> queries;
  DateTime? submittedAt;

  bool get submitted => submittedAt != null;
  int count(Mark m) => marks.values.where((v) => v == m).length;
}

class AttendanceStore extends CampusStore {
  @override
  String get key => 'attendance';

  final Map<String, Map<String, Tally>> _tallies = {};
  final Map<String, Register> _registers = {};

  /// While this desk is filled, that of the passes still holds the day before.
  bool _seeding = false;

  Map<String, Tally> tallies(String studentId) => _tallies[studentId] ?? const {};

  Tally tally(String studentId, String code) =>
      _tallies.putIfAbsent(studentId, () => {}).putIfAbsent(code, () => Tally(0, 0));

  /// Whether somebody came to a course often enough to sit its exam.
  bool maySit(String studentId, String code) =>
      tally(studentId, code).rate >= University.attendanceBar;

  double overall(String studentId) {
    final t = tallies(studentId).values;
    final held = t.fold(0, (s, x) => s + x.held);
    return held == 0 ? 1 : t.fold(0, (s, x) => s + x.present) / held;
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

  /// The register of a class. On an earlier day it was closed after the class.
  Register registerFor(ClassSession s) => _registers.putIfAbsent(
    s.id,
    () => s.date.isBefore(campus.clock.today) ? _closed(s) : _open(s),
  );

  /// Whoever has a note from the doctor is excused in it from the start.
  Register _open(ClassSession s) => Register(
    sessionId: s.id,
    section: s.slot.section,
    code: s.slot.code,
    marks: {
      for (final p in campus.people.section(s.slot.section))
        if (campus.health.restNote(p.id, s.date) != null) p.id: Mark.excused,
    },
  );

  Register _closed(ClassSession s) => Register(
    sessionId: s.id,
    section: s.slot.section,
    code: s.slot.code,
    submittedAt: s.end,
    marks: {for (final p in campus.people.section(s.slot.section)) p.id: _cameTo(p, s)},
  );

  /// Whether somebody came to a class that nobody took the register for on
  /// this phone. The answer is the same every time.
  Mark _cameTo(Person p, ClassSession s) {
    if (campus.health.restNote(p.id, s.date) != null) return Mark.excused;
    final out =
        !_seeding &&
        campus.outpass.all.any(
          (o) =>
              o.studentId == p.id &&
              o.outAt != null &&
              o.outAt!.isBefore(s.end) &&
              (o.inAt ?? now).isAfter(s.start),
        );
    if (out) return Mark.absent;
    // Ira missed the last class of the course that is wilting, and no other.
    if (p.id == Cast.student) {
      return s.slot.code == 'HS204' &&
              s.date.isBefore(campus.clock.today) &&
              !_held(s.slot, after: s.date)
          ? Mark.absent
          : Mark.present;
    }
    final roll = Dice(stableHash('${p.id} ${s.id}')).unit(),
        away = 1 - tally(p.id, s.slot.code).rate;
    return roll < away ? Mark.absent : (roll > .96 ? Mark.late : Mark.present);
  }

  /// Whether the section had the course again since [after], before today.
  bool _held(ClassSlot slot, {required DateTime after}) {
    for (var d = dayPlus(after, 1); d.isBefore(campus.clock.today); d = dayPlus(d, 1)) {
      if (campus.timetable
          .sectionDay(slot.section, d)
          .any((s) => s.slot.code == slot.code && !s.cancelled)) {
        return true;
      }
    }
    return false;
  }

  /// A teacher nobody can be closes the register soon after class.
  void closeByItself(ClassSession s) {
    final r = registerFor(s);
    if (r.submitted) return;
    for (final p in campus.people.section(s.slot.section)) {
      r.marks.putIfAbsent(p.id, () => _cameTo(p, s));
    }
    submit(s);
  }

  /// The doctor told somebody to rest. The registers that are open know it too,
  /// unless the teacher marked them already.
  void excuse(String studentId) {
    final section = campus.people.byId(studentId).section;
    for (final r in _registers.values) {
      final s = r.section == section && !r.submitted
          ? campus.timetable.sessionById(r.sessionId)
          : null;
      if (s != null && campus.health.restNote(studentId, s.date) != null) {
        r.marks.putIfAbsent(studentId, () => Mark.excused);
      }
    }
    commit();
  }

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
        if (s.cancelled || s.teacherId != teacherId || s.start.isAfter(now)) continue;
        final r = _registers[s.id];
        if (r != null && !r.submitted) out.add(s);
      }
    }
    return out;
  }

  Mark? markOf(String studentId, ClassSession s) {
    final r = s.date.isBefore(campus.clock.today) && !s.cancelled
        ? registerFor(s)
        : _registers[s.id];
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

  /// [studentId] says that their mark in a closed register is wrong, once.
  /// Whoever took the class looks at it again.
  void question(ClassSession s, String studentId, String why) {
    final r = registerFor(s);
    if (!r.submitted || r.queries.containsKey(studentId)) return;
    r.queries[studentId] = MarkQuery(why: why, at: now);
    campus.inbox.send(
      to: s.teacherId,
      glyph: InboxGlyph.classes,
      title:
          '${campus.people.byId(studentId).first} says they were ${r.marks[studentId] == Mark.late ? 'on time' : 'there'}',
      body: '${s.slot.section}, ${Fmt.dayTimeIn(s.start, now)}. “$why”',
      link: AppLink(LinkKind.register, s.id),
    );
    commit();
  }

  /// The marks [teacherId] was asked to look at again, oldest first.
  List<(ClassSession, String)> questioned(String teacherId) => [
    for (final r in _registers.values)
      if (r.queries.values.any((q) => q.open))
        if (campus.timetable.sessionById(r.sessionId) case final s? when s.teacherId == teacherId)
          for (final q in r.queries.entries)
            if (q.value.open) (s, q.key),
  ]..sort((a, b) => _query(a).at.compareTo(_query(b).at));

  MarkQuery _query((ClassSession, String) of) => _registers[of.$1.id]!.queries[of.$2]!;

  /// Changes a mark after the register was closed, and all that hangs on it.
  void correct(ClassSession s, String studentId, Mark to) {
    final r = registerFor(s), was = r.marks[studentId] ?? Mark.present;
    if (!r.submitted || was == to) return;
    final t = tally(studentId, s.slot.code), p = campus.people.byId(studentId);
    void count(Mark m, int by) {
      if (m == Mark.excused) return;
      t.held += by;
      if (m != Mark.absent) t.present += by;
    }

    count(was, -1);
    count(to, 1);
    r.marks[studentId] = to;
    if (r.queries[studentId] case final q? when q.open) q.changed = true;
    final rate = Fmt.percent(t.rate), link = AppLink(LinkKind.register, s.id);
    campus.inbox.send(
      to: studentId,
      glyph: InboxGlyph.classes,
      title: 'Marked ${to.name} after all',
      body: '${s.course.name}, ${Fmt.dayTimeIn(s.start, now)}. You are at $rate in this course.',
      link: link,
    );
    if (p.guardianId != null && (was == Mark.absent || to == Mark.absent)) {
      campus.inbox.send(
        to: p.guardianId!,
        glyph: InboxGlyph.classes,
        title: to == Mark.absent
            ? '${p.first} missed ${s.course.name}'
            : '${p.first} was in ${s.course.name} after all',
        body: 'Attendance in this course is now $rate.',
        link: link,
      );
    }
    commit();
  }

  /// The teacher looked again, and the mark stays.
  void uphold(ClassSession s, String studentId, String reason) {
    final r = registerFor(s), q = r.queries[studentId];
    if (q == null || !q.open) return;
    q
      ..changed = false
      ..answer = reason;
    campus.inbox.send(
      to: studentId,
      glyph: InboxGlyph.classes,
      title: 'Your mark in ${s.course.name} stays',
      body: reason,
      link: AppLink(LinkKind.register, s.id),
    );
    commit();
  }

  @override
  void seed() {
    _tallies.clear();
    _registers.clear();
    _seeding = true;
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
    // The others have closed theirs after class. The teacher somebody can be
    // finds every class of today still open.
    for (final p in campus.people.ofRole(Role.teacher)) {
      for (final s in campus.timetable.teacherDay(p.id, now)) {
        if (!s.start.isAfter(now)) {
          _registers[s.id] = p.id == Cast.teacher || s.end.isAfter(now) ? _open(s) : _closed(s);
        }
      }
    }
    // So is the last one of their previous teaching day, and in one before it a
    // mark is in question.
    final before = [
      for (var d = 1; d < 7; d++)
        ...campus.timetable.teacherDay(Cast.teacher, dayPlus(now, -d)).reversed,
    ].where((s) => !s.cancelled && s.teacherId == Cast.teacher).toList();
    if (before.isNotEmpty) _registers[before.first.id] = _open(before.first);
    for (final s in before.skip(1)) {
      if (s.slot.section == 'CS-2A') continue;
      final r = registerFor(s),
          who = r.marks.entries.where((m) => m.value == Mark.absent).firstOrNull?.key;
      if (who == null) continue;
      r.queries[who] = MarkQuery(why: 'I sat at the back, behind the pillar.', at: ago(38));
      break;
    }
    _seeding = false;
    notifyListeners();
  }

  @override
  Json toJson() => {
    'tallies': {
      for (final e in _tallies.entries)
        e.key: {
          for (final t in e.value.entries) t.key: [t.value.held, t.value.present],
        },
    },
    'registers': [
      for (final r in _registers.values)
        {
          'id': r.sessionId,
          'sec': r.section,
          'code': r.code,
          'marks': {for (final m in r.marks.entries) m.key: m.value.name},
          'at': toMs(r.submittedAt),
          if (r.queries.isNotEmpty)
            'asked': {
              for (final q in r.queries.entries)
                q.key: {
                  'why': q.value.why,
                  'at': toMs(q.value.at),
                  'yes': q.value.changed,
                  'answer': q.value.answer,
                },
            },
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
        queries: {
          for (final e in (j['asked'] as Map? ?? const {}).entries)
            e.key as String: MarkQuery(
              why: e.value['why'] as String,
              at: fromMs(e.value['at'])!,
              changed: e.value['yes'] as bool?,
              answer: e.value['answer'] as String?,
            ),
        },
      ),
    )) {
      _registers[r.sessionId] = r;
    }
    notifyListeners();
  }
}
