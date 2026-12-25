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
