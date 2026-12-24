import '../fmt.dart';
import 'inbox.dart';
import 'link.dart';
import 'people.dart';
import 'store.dart';

class Course {
  const Course(this.code, this.name, this.credits, this.teacherId, this.tone);
  final String code;
  final String name;
  final int credits;
  final String teacherId;

  /// Index into the course colours, stable per course.
  final int tone;
}

enum SlotKind { lecture, lab, tutorial }

/// A weekly class. [start] and [end] are minutes after midnight.
class ClassSlot {
  const ClassSlot(this.id, this.code, this.section, this.weekday, this.start, this.end, this.room,
      [this.kind = SlotKind.lecture]);
  final String id;
  final String code;
  final String section;
  final int weekday;
  final int start;
  final int end;
  final String room;
  final SlotKind kind;
}

/// A one-off change to a class on one date.
class SlotChange {
  SlotChange({required this.slotId, required this.date, this.cancelled = false, this.substituteId, this.room});
  final String slotId;
  final DateTime date;
  final bool cancelled;
  final String? substituteId;
  final String? room;

  String get key => '$slotId@${date.year}-${date.month}-${date.day}';
}

enum SessionPhase { before, live, after, cancelled }

/// A class on a specific day, with any change applied.
class ClassSession {
  ClassSession(this.slot, this.course, this.date, [this.change]);
  final ClassSlot slot;
  final Course course;
  final DateTime date;
  final SlotChange? change;

  String get id => '${slot.id}@${date.year}-${date.month}-${date.day}';
  DateTime get start => date.add(Duration(minutes: slot.start));
  DateTime get end => date.add(Duration(minutes: slot.end));
  bool get cancelled => change?.cancelled ?? false;
  String get teacherId => change?.substituteId ?? course.teacherId;
  bool get substituted => change?.substituteId != null;
  String get room => change?.room ?? slot.room;
  int get minutes => slot.end - slot.start;

  SessionPhase phase(DateTime now) {
    if (cancelled) return SessionPhase.cancelled;
    if (now.isBefore(start)) return SessionPhase.before;
    if (now.isBefore(end)) return SessionPhase.live;
    return SessionPhase.after;
  }

  double progress(DateTime now) =>
      (now.difference(start).inSeconds / end.difference(start).inSeconds).clamp(0.0, 1.0);
}

class TimetableStore extends CampusStore {
  @override
  String get key => 'timetable';

  final Map<String, SlotChange> _changes = {};

  static const courses = [
    Course('CS201', 'Data Structures', 4, Cast.teacher, 0),
    Course('CS203', 'Computer Organisation', 4, 'p-arvind', 1),
    Course('CS205', 'Discrete Structures', 3, 'p-arvind', 2),
    Course('MA202', 'Probability and Statistics', 4, 'p-nusrat', 3),
    Course('HS204', 'Economics for Engineers', 3, 'p-thomas', 4),
    Course('CS207', 'Systems Lab', 2, 'p-arvind', 5),
    Course('EN205', 'Technical Writing', 2, 'p-anjali', 6),
    Course('CS401', 'Algorithm Design', 4, Cast.teacher, 7),
  ];

  static const _k = SlotKind.lecture;
  static const slots = [
    ClassSlot('a1', 'CS201', 'CS-2A', 1, 540, 590, 'Banyan 204'),
    ClassSlot('a2', 'MA202', 'CS-2A', 1, 600, 650, 'Banyan 301'),
    ClassSlot('a3', 'CS203', 'CS-2A', 1, 670, 720, 'Banyan 108'),
    ClassSlot('a4', 'CS207', 'CS-2A', 1, 840, 950, 'Lab 3', SlotKind.lab),
    ClassSlot('a5', 'CS205', 'CS-2A', 2, 540, 590, 'Banyan 204'),
    ClassSlot('a6', 'CS201', 'CS-2A', 2, 600, 650, 'Banyan 204'),
    ClassSlot('a7', 'HS204', 'CS-2A', 2, 670, 720, 'Banyan 112'),
    ClassSlot('a8', 'MA202', 'CS-2A', 2, 840, 890, 'Banyan 301'),
    ClassSlot('a9', 'CS203', 'CS-2A', 2, 900, 950, 'Banyan 108'),
    ClassSlot('a10', 'MA202', 'CS-2A', 3, 600, 650, 'Banyan 301'),
    ClassSlot('a11', 'CS201', 'CS-2A', 3, 670, 720, 'Banyan 204'),
    ClassSlot('a12', 'CS205', 'CS-2A', 3, 730, 780, 'Banyan 204'),
    ClassSlot('a13', 'CS207', 'CS-2A', 3, 840, 950, 'Lab 3', SlotKind.lab),
    ClassSlot('a14', 'CS203', 'CS-2A', 4, 540, 590, 'Banyan 108'),
    ClassSlot('a15', 'CS205', 'CS-2A', 4, 600, 650, 'Banyan 204'),
    ClassSlot('a16', 'HS204', 'CS-2A', 4, 670, 720, 'Banyan 112'),
    ClassSlot('a17', 'CS201', 'CS-2A', 4, 840, 890, 'Banyan 204'),
    ClassSlot('a18', 'MA202', 'CS-2A', 5, 540, 590, 'Banyan 301'),
    ClassSlot('a19', 'CS201', 'CS-2A', 5, 600, 650, 'Banyan 204'),
    ClassSlot('a20', 'CS203', 'CS-2A', 5, 670, 720, 'Banyan 108'),
    ClassSlot('a21', 'CS205', 'CS-2A', 5, 730, 780, 'Banyan 204', SlotKind.tutorial),
    ClassSlot('a22', 'HS204', 'CS-2A', 5, 840, 890, 'Banyan 112'),
    ClassSlot('a23', 'CS201', 'CS-2A', 6, 540, 590, 'Banyan 204', SlotKind.tutorial),
    ClassSlot('a24', 'MA202', 'CS-2A', 6, 600, 650, 'Banyan 301', SlotKind.tutorial),
    ClassSlot('a25', 'EN205', 'CS-2A', 6, 670, 770, 'Seminar 2', SlotKind.lab),
    ClassSlot('b1', 'CS201', 'CS-2B', 1, 670, 720, 'Banyan 206', _k),
    ClassSlot('b2', 'CS201', 'CS-2B', 2, 900, 950, 'Banyan 206', _k),
    ClassSlot('b3', 'CS201', 'CS-2B', 3, 540, 590, 'Banyan 206', _k),
    ClassSlot('b4', 'CS201', 'CS-2B', 4, 670, 720, 'Banyan 206', _k),
    ClassSlot('b5', 'CS201', 'CS-2B', 5, 840, 890, 'Banyan 206', _k),
    ClassSlot('b6', 'CS201', 'CS-2B', 6, 600, 650, 'Banyan 206', SlotKind.tutorial),
    ClassSlot('c1', 'CS401', 'CS-4A', 1, 840, 890, 'Banyan 402', _k),
    ClassSlot('c2', 'CS401', 'CS-4A', 2, 730, 780, 'Banyan 402', _k),
    ClassSlot('c3', 'CS401', 'CS-4A', 3, 840, 890, 'Banyan 402', _k),
    ClassSlot('c4', 'CS401', 'CS-4A', 4, 540, 590, 'Banyan 402', _k),
    ClassSlot('c5', 'CS401', 'CS-4A', 5, 670, 720, 'Banyan 402', _k),
  ];

  Course course(String code) => courses.firstWhere((c) => c.code == code);
  ClassSlot slot(String id) => slots.firstWhere((s) => s.id == id);

  /// The five theory courses Ira's section is marked on.
  static const attended = ['CS201', 'CS203', 'CS205', 'MA202', 'HS204'];

  ClassSession session(ClassSlot slot, DateTime date) {
    final day = dateOnly(date);
    final key = SlotChange(slotId: slot.id, date: day).key;
    return ClassSession(slot, course(slot.code), day, _changes[key]);
  }

  /// Null when there is no such class.
  ClassSession? sessionById(String id) {
    final cut = id.indexOf('@');
    if (cut < 0) return null;
    final parts = [for (final p in id.substring(cut + 1).split('-')) int.tryParse(p)];
    final at = slots.where((s) => s.id == id.substring(0, cut)).firstOrNull;
    return switch (parts) {
      [final y?, final m?, final d?] when at != null => session(at, DateTime(y, m, d)),
      _ => null,
    };
  }

  /// Classes of one [section] on [date], in time order.
  List<ClassSession> sectionDay(String section, DateTime date) => _sorted([
        for (final s in slots)
          if (s.section == section && s.weekday == date.weekday) session(s, date),
      ]);

  /// Classes taught by [teacherId] on [date], including substitutions.
  List<ClassSession> teacherDay(String teacherId, DateTime date) => _sorted([
        for (final s in slots)
          if (s.weekday == date.weekday)
            if (session(s, date) case final x when x.teacherId == teacherId || x.course.teacherId == teacherId) x,
      ]);

  static List<ClassSession> _sorted(List<ClassSession> list) =>
      list..sort((a, b) => a.start.compareTo(b.start));

  /// The class on now, or the next one within a week.
  ClassSession? nowOrNext(String section, DateTime now) {
    for (var d = 0; d < 8; d++) {
      for (final s in sectionDay(section, dateOnly(now).add(Duration(days: d)))) {
        if (!s.cancelled && s.end.isAfter(now)) return s;
      }
    }
    return null;
  }

  ClassSession? teacherNowOrNext(String teacherId, DateTime now) {
    for (var d = 0; d < 8; d++) {
      for (final s in teacherDay(teacherId, dateOnly(now).add(Duration(days: d)))) {
        if (!s.cancelled && s.teacherId == teacherId && s.end.isAfter(now)) return s;
      }
    }
    return null;
  }

  /// The next day, today included, that has classes for [section].
  DateTime nextTeachingDay(String section, DateTime from) {
    var d = dateOnly(from);
    while (sectionDay(section, d).isEmpty) {
      d = DateTime(d.year, d.month, d.day + 1);
    }
    return d;
  }

  // The students of a class hear about every change to it. So do its teachers,
  // unless they made the change themselves: [by] is whoever did, if not them.

  void cancel(ClassSession s, {String? by}) => _change(s, by, cancelled: true, title: '${s.course.name} is cancelled', body: '${_when(s)}. Nobody has to be in ${s.room}.');

  /// Somebody else takes the class. If it had moved to another room, it stays
  /// there.
  void substitute(ClassSession s, String teacherId, {String? by}) =>
      _change(s, by, teacherId: teacherId, title: '${campus.people.byId(teacherId).styled} is taking ${s.course.name}', body: '${_when(s)}, in ${s.room}.');

  /// Another room at the same time. If somebody stands in, they still do.
  void moveRoom(ClassSession s, String room, {String? by}) => _change(s, by, room: room, title: '${s.course.name} moved to $room', body: '${_when(s)}, as planned.');

  /// Everything as the timetable has it.
  void restore(ClassSession s, {String? by}) {
    if (_changes.remove(s.id) == null) return;
    _tell(s, by, '${s.course.name} is back as planned', '${_when(s)}, in ${s.slot.room}.');
    commit();
  }

  String _when(ClassSession s) => Fmt.dayTime(s.start, now);

  void _change(ClassSession s, String? by, {bool cancelled = false, String? teacherId, String? room, required String title, required String body}) {
    final before = _changes[s.id];
    _changes[s.id] = SlotChange(slotId: s.slot.id, date: s.date, cancelled: cancelled, substituteId: teacherId ?? before?.substituteId, room: room ?? before?.room);
    _tell(s, by, title, body);
    commit();
  }

  void _tell(ClassSession s, String? by, String title, String body) {
    void send(String to, String body) => campus.inbox.send(to: to, glyph: InboxGlyph.classes, title: title, body: body, link: AppLink(LinkKind.register, s.id));
    if (s.slot.section == campus.people.byId(Cast.student).section) send(Cast.student, body);
    if (by == null) return;
    for (final teacher in {s.course.teacherId, s.teacherId}) {
      if (teacher != by) send(teacher, '${s.slot.section}. $body');
    }
  }

  @override
  void seed() {
    _changes.clear();
    notifyListeners();
  }

  @override
  Json toJson() => {
        'changes': [
          for (final c in _changes.values)
            {
              'slot': c.slotId,
              'date': toMs(c.date),
              'off': c.cancelled,
              'sub': c.substituteId,
              'room': c.room,
            },
        ],
      };

  @override
  void fromJson(Json json) {
    _changes.clear();
    for (final c in listOf(
        json['changes'],
        (j) => SlotChange(
            slotId: j['slot'] as String,
            date: fromMs(j['date'])!,
            cancelled: j['off'] as bool,
            substituteId: j['sub'] as String?,
            room: j['room'] as String?))) {
      _changes[c.key] = c;
    }
    notifyListeners();
  }
}

enum LeaveStatus { pending, approved, declined }

/// A staff leave request. Approving it clears that person's classes.
class Leave {
  Leave({
    required this.id,
    required this.personId,
    required this.from,
    required this.to,
    required this.reason,
    required this.askedAt,
    this.status = LeaveStatus.pending,
    this.decidedAt,
    this.declineReason,
    this.coverId,
  });
  final String id;
  final String personId;
  final DateTime from;
  final DateTime to;
  final String reason;
  final DateTime askedAt;
  LeaveStatus status;
  DateTime? decidedAt;
  String? declineReason;

  /// Colleague who takes the classes, if one was named.
  String? coverId;

  int get days => to.difference(from).inDays + 1;
}

class LeaveStore extends CampusStore {
  @override
  String get key => 'leave';

  final List<Leave> all = [];

  List<Leave> get pending => [for (final l in all) if (l.status == LeaveStatus.pending) l];
  List<Leave> of(String personId) => [for (final l in all) if (l.personId == personId) l];
  Leave byId(String id) => all.firstWhere((l) => l.id == id);

  /// Days of casual leave left this year, out of twelve.
  int balance(String personId) =>
      12 -
      all
          .where((l) => l.personId == personId && l.status == LeaveStatus.approved)
          .fold(0, (sum, l) => sum + l.days);

  Leave ask({
    required String personId,
    required DateTime from,
    required DateTime to,
    required String reason,
    String? coverId,
  }) {
    final leave = Leave(
      id: campus.nextId('lv'),
      personId: personId,
      from: dateOnly(from),
      to: dateOnly(to),
      reason: reason,
      askedAt: now,
      coverId: coverId,
    );
    all.insert(0, leave);
    campus.inbox.send(
      to: Cast.admin,
      glyph: InboxGlyph.leave,
      title: '${campus.people.byId(personId).styled} asked for leave',
      body: '${leave.days} ${leave.days == 1 ? 'day' : 'days'}. $reason',
      link: AppLink(LinkKind.leave, leave.id),
    );
    commit();
    return leave;
  }

  /// Grants the leave, or says no and why.
  void decide(String id, {required bool approve, String? reason}) {
    final leave = byId(id)
      ..status = approve ? LeaveStatus.approved : LeaveStatus.declined
      ..declineReason = approve ? null : reason
      ..decidedAt = now;
    if (approve) {
      for (var d = leave.from; !d.isAfter(leave.to); d = DateTime(d.year, d.month, d.day + 1)) {
        for (final s in campus.timetable.teacherDay(leave.personId, d)) {
          if (s.cancelled || s.start.isBefore(now)) continue;
          leave.coverId == null
              ? campus.timetable.cancel(s)
              : campus.timetable.substitute(s, leave.coverId!);
        }
      }
    }
    campus.inbox.send(
      to: leave.personId,
      glyph: InboxGlyph.leave,
      title: approve ? 'Your leave is approved' : 'Your leave was declined',
      body: leave.declineReason ?? leave.reason,
      link: AppLink(LinkKind.leave, leave.id),
    );
    commit();
  }

  @override
  void seed() {
    final t = campus.clock.today;
    all
      ..clear()
      ..addAll([
        Leave(
          id: 'lv-1',
          personId: 'p-nusrat',
          from: t.add(const Duration(days: 2)),
          to: t.add(const Duration(days: 3)),
          reason: 'Presenting at the statistics conference in Kochi',
          askedAt: now.subtract(const Duration(hours: 5)),
        ),
        Leave(
          id: 'lv-2',
          personId: 'p-vikram',
          from: t.add(const Duration(days: 1)),
          to: t.add(const Duration(days: 1)),
          reason: 'Daughter’s school admission',
          askedAt: now.subtract(const Duration(hours: 20)),
        ),
        Leave(
          id: 'lv-3',
          personId: Cast.teacher,
          from: t.subtract(const Duration(days: 24)),
          to: t.subtract(const Duration(days: 23)),
          reason: 'Family function',
          askedAt: t.subtract(const Duration(days: 30)),
          status: LeaveStatus.approved,
          decidedAt: t.subtract(const Duration(days: 29)),
        ),
      ]);
    notifyListeners();
  }

  @override
  Json toJson() => {
        'all': [
          for (final l in all)
            {
              'id': l.id,
              'who': l.personId,
              'from': toMs(l.from),
              'to': toMs(l.to),
              'why': l.reason,
              'at': toMs(l.askedAt),
              'st': l.status.name,
              'dec': toMs(l.decidedAt),
              'no': l.declineReason,
              'cover': l.coverId,
            },
        ],
      };

  @override
  void fromJson(Json json) {
    all
      ..clear()
      ..addAll(listOf(
          json['all'],
          (j) => Leave(
                id: j['id'] as String,
                personId: j['who'] as String,
                from: fromMs(j['from'])!,
                to: fromMs(j['to'])!,
                reason: j['why'] as String,
                askedAt: fromMs(j['at'])!,
                status: enumOf(LeaveStatus.values, j['st'], LeaveStatus.pending),
                decidedAt: fromMs(j['dec']),
                declineReason: j['no'] as String?,
                coverId: j['cover'] as String?,
              )));
    notifyListeners();
  }
}
