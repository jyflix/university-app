import '../fmt.dart';
import 'inbox.dart';
import 'link.dart';
import 'people.dart';
import 'store.dart';

/// A course, and the teacher who usually gives it.
class Course {
  const Course(this.code, this.name, this.credits, this.teacherId, this.tone);
  final String code;
  final String name;
  final int credits;
  final String teacherId;

  /// Index into the course colours, stable per course.
  final int tone;
}

/// The form of a class.
enum SlotKind { lecture, lab, tutorial }

/// A class that takes place every week. [start] and [end] are minutes after
/// midnight, and [weekday] is 1 for Monday.
class ClassSlot {
  const ClassSlot(
    this.id,
    this.code,
    this.section,
    this.weekday,
    this.start,
    this.end,
    this.room, [
    this.kind = SlotKind.lecture,
  ]);
  final String id;
  final String code;
  final String section;
  final int weekday;
  final int start;
  final int end;
  final String room;
  final SlotKind kind;
}

/// A change to a class on one date: cancelled, with another teacher, or in
/// another room.
class SlotChange {
  SlotChange({
    required this.slotId,
    required this.date,
    this.cancelled = false,
    this.substituteId,
    this.room,
  });
  final String slotId;
  final DateTime date;
  final bool cancelled;
  final String? substituteId;
  final String? room;

  (bool, String?, String?) get says => (cancelled, substituteId, room);
  String get key => '$slotId@${date.year}-${date.month}-${date.day}';
}

/// Where a class is in time, or that it does not take place.
enum SessionPhase { before, live, after, cancelled }

/// A class on a certain day, with the change for that day applied. Its [id] is
/// the one of the slot and the date: `b5@2026-3-14`.
class ClassSession {
  ClassSession(this.slot, this.course, this.date, [this.change]);
  final ClassSlot slot;
  final Course course;
  final DateTime date;
  final SlotChange? change;

  String get id => '${slot.id}@${date.year}-${date.month}-${date.day}';
  DateTime get start => dayPlus(date, 0, slot.start);
  DateTime get end => dayPlus(date, 0, slot.end);
  bool get cancelled => change?.cancelled ?? false;
  String get teacherId => change?.substituteId ?? course.teacherId;
  bool get substituted => change?.substituteId != null;
  String get room => change?.room ?? slot.room;
  bool get moved => room != slot.room;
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

/// The timetable: the weekly plan, which is fixed, and the changes to it on
/// single days, which are saved.
///
/// Everybody reads it. Teachers and the registrar cancel classes, move them to
/// other rooms and find substitutes. When a teacher goes on leave
/// ([Campus.leave]), their classes are handed over here. The people concerned
/// hear about every change. Registers, blackboards and links refer to a class
/// by [ClassSession.id].
class TimetableStore extends CampusStore {
  @override
  String get key => 'timetable';

  final Map<String, SlotChange> _changes = {};

  static const courses = [
    Course('CS201', 'Data Structures', 4, Cast.teacher, 0),
    Course('CS203', 'Computer Organisation', 4, 'p-arvind', 1),
    Course('CS205', 'Discrete Structures', 3, 'p-arvind', 2),
    Course('MA202', 'Probability and Statistics', 4, 'p-nalini', 3),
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

  /// Whether [teacherId] teaches [section] at all.
  bool teaches(String teacherId, String section) =>
      slots.any((s) => s.section == section && course(s.code).teacherId == teacherId);

  /// The five courses in which attendance is counted for the section of Ira, the
  /// student you can sign in as.
  static const attended = ['CS201', 'CS203', 'CS205', 'MA202', 'HS204'];

  ClassSession session(ClassSlot slot, DateTime date) {
    final day = dateOnly(date);
    final key = SlotChange(slotId: slot.id, date: day).key;
    return ClassSession(slot, course(slot.code), day, _changes[key]);
  }

  /// The class with this [ClassSession.id], or null when there is none.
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

  /// Classes of [teacherId] on [date], in time order: those they take for others,
  /// and their own, even when somebody else takes them or they are cancelled.
  List<ClassSession> teacherDay(String teacherId, DateTime date) => _sorted([
    for (final s in slots)
      if (s.weekday == date.weekday)
        if (session(s, date) case final x
            when x.teacherId == teacherId || x.course.teacherId == teacherId)
          x,
  ]);

  /// What [teacherId] teaches while [s] is on, or null when they are free.
  ClassSession? clash(String teacherId, ClassSession s) {
    for (final other in teacherDay(teacherId, s.date)) {
      if (other.id != s.id &&
          !other.cancelled &&
          other.teacherId == teacherId &&
          other.start.isBefore(s.end) &&
          s.start.isBefore(other.end)) {
        return other;
      }
    }
    return null;
  }

  static List<ClassSession> _sorted(List<ClassSession> list) =>
      list..sort((a, b) => a.start.compareTo(b.start));

  /// The class on now, or the next one within a week.
  ClassSession? nowOrNext(String section, DateTime now) {
    for (var d = 0; d < 8; d++) {
      for (final s in sectionDay(section, dayPlus(now, d))) {
        if (!s.cancelled && s.end.isAfter(now)) return s;
      }
    }
    return null;
  }

  ClassSession? teacherNowOrNext(String teacherId, DateTime now) {
    for (var d = 0; d < 8; d++) {
      for (final s in teacherDay(teacherId, dayPlus(now, d))) {
        if (!s.cancelled && s.teacherId == teacherId && s.end.isAfter(now)) return s;
      }
    }
    return null;
  }

  /// The class [teacherId] is giving to [section], or the last one there was.
  ClassSession? teacherLast(String teacherId, String section, DateTime now) {
    for (var d = 0; d < 15; d++) {
      for (final s in teacherDay(teacherId, dayPlus(now, -d)).reversed) {
        if (s.slot.section == section &&
            !s.cancelled &&
            s.teacherId == teacherId &&
            !s.start.isAfter(now)) {
          return s;
        }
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

  // In the actions below, [by] is whoever makes the change. The students always
  // hear about it. The teachers of the class hear about it when [by] is somebody
  // else. Without [by], only the students hear.

  void cancel(ClassSession s, {String? by}) => _change(
    s,
    by,
    cancelled: true,
    title: '${s.course.name} is cancelled',
    body: '${_when(s)}. Nobody has to be in ${s.room}.',
  );

  /// Lets another teacher take the class. If it had moved to another room, it
  /// stays there.
  void substitute(ClassSession s, String teacherId, {String? by}) {
    final news = _change(
      s,
      by,
      teacherId: teacherId,
      title: '${campus.people.byId(teacherId).styled} is taking ${s.course.name}',
      body: '${_when(s)}, in ${s.room}.',
    );
    if (news && by != teacherId) _tellCover(teacherId, [s]);
  }

  void _tellCover(String id, List<ClassSession> taken) {
    final s = taken.first;
    _send(
      id,
      s,
      'You stand in for ${campus.people.byId(s.course.teacherId).styled}',
      '${s.course.name}, ${s.slot.section}, ${Fmt.dayTimeIn(s.start, now)} in ${s.room}${taken.length == 1 ? '.' : ', and ${taken.length - 1} more.'}',
    );
  }

  /// Moves the class to another room at the same time. A substitute stays.
  void moveRoom(ClassSession s, String room, {String? by}) => _change(
    s,
    by,
    room: room,
    title: '${s.course.name} moved to $room',
    body: '${_when(s)}, as planned.',
  );

  /// Finds a solution for the [classes] of a teacher on leave: [coverId] takes
  /// them, or they are cancelled when it is null. The student gets one message
  /// per course, and the substitute gets one for all of them.
  void handOver(List<ClassSession> classes, String? coverId) {
    for (final s in classes) {
      _put(s, cancelled: coverId == null, teacherId: coverId);
    }
    final mine = [
      for (final s in classes)
        if (_ira(s)) s,
    ];
    for (final course in {for (final s in mine) s.course}) {
      final its = [
        for (final s in mine)
          if (s.course == course) s,
      ];
      final when = Fmt.list([for (final s in its) Fmt.dayTimeIn(s.start, now)]);
      _send(
        Cast.student,
        its.first,
        coverId == null
            ? '${course.name} is cancelled'
            : '${campus.people.byId(coverId).styled} is taking ${course.name}',
        '${when[0].toUpperCase()}${when.substring(1)}.',
      );
    }
    if (coverId != null && classes.isNotEmpty) _tellCover(coverId, classes);
    commit();
  }

  /// Whether [restore] can undo the change to [s]. While its teacher is on leave,
  /// that takes a substitute, and something other than the substitute to undo.
  /// Whoever would give the class must also be free at that time.
  bool canRestore(ClassSession s) {
    final change = _changes[s.id];
    if (change == null) return false;
    final away = campus.leave.away(s.course.teacherId, s.date),
        who = away ? change.substituteId : s.course.teacherId;
    return who != null &&
        (!away || change.cancelled || change.room != null) &&
        clash(who, s) == null;
  }

  /// Undoes the change to a class, so that it is as in the weekly plan. Only the
  /// substitute for a teacher on leave stays.
  void restore(ClassSession s, {String? by}) {
    if (!canRestore(s)) return;
    final before = _changes.remove(s.id)!;
    final cover = campus.leave.away(s.course.teacherId, s.date) ? before.substituteId : null;
    if (cover != null) _put(s, teacherId: cover);
    _tell(s, by, '${s.course.name} is back as planned', '${_when(s)}, in ${s.slot.room}.');
    commit();
  }

  String _when(ClassSession s) => Fmt.dayTime(s.start, now);

  /// Saves a change. A substitute or room that is not given stays as it was.
  /// Returns false when nothing is different.
  bool _put(ClassSession s, {bool cancelled = false, String? teacherId, String? room}) {
    final before = _changes[s.id];
    final change = SlotChange(
      slotId: s.slot.id,
      date: s.date,
      cancelled: cancelled,
      substituteId: teacherId ?? before?.substituteId,
      room: room ?? before?.room,
    );
    if (before != null && change.says == before.says) return false;
    _changes[s.id] = change;
    return true;
  }

  /// Saves a change and tells the people concerned. Returns false, and tells
  /// nobody, when nothing is different.
  bool _change(
    ClassSession s,
    String? by, {
    bool cancelled = false,
    String? teacherId,
    String? room,
    required String title,
    required String body,
  }) {
    if (!_put(s, cancelled: cancelled, teacherId: teacherId, room: room)) return false;
    _tell(s, by, title, body);
    commit();
    return true;
  }

  /// Whether it is a class of Ira, the only student you can sign in as and so the
  /// only one who needs a message.
  bool _ira(ClassSession s) => s.slot.section == campus.people.byId(Cast.student).section;

  void _send(String to, ClassSession s, String title, String body) => campus.inbox.send(
    to: to,
    glyph: InboxGlyph.classes,
    title: title,
    body: body,
    link: AppLink(LinkKind.register, s.id),
  );

  void _tell(ClassSession s, String? by, String title, String body) {
    if (_ira(s)) _send(Cast.student, s, title, body);
    if (by == null) return;
    for (final teacher in {s.course.teacherId, s.teacherId}) {
      if (teacher != by) _send(teacher, s, title, '${s.slot.section}. $body');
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
        room: j['room'] as String?,
      ),
    )) {
      _changes[c.key] = c;
    }
    notifyListeners();
  }
}
