import '../../../core/core.dart';
import '../hall/hall_motion.dart';

/// How far a class is, as the hall and the board show it.
enum LessonStage {
  /// A class is on and its register is open.
  taking,

  /// A class is on and the register is closed.
  taken,

  /// People are walking in.
  gathering,

  /// Nothing on right now.
  quiet,
}

/// What is happening in the hall at one moment, for one teacher.
class Lesson {
  const Lesson(this.stage, this.session, this.people, this.register);

  /// The class that is on for a teacher, or else their next one. Without any, the
  /// hall is empty.
  factory Lesson.at(Campus campus, String teacherId, DateTime now) {
    final s = campus.timetable.teacherNowOrNext(teacherId, now);
    if (s == null) return const Lesson(LessonStage.quiet, null, [], null);
    return Lesson.of(campus, s, now);
  }

  /// The hall for class [s], whether or not it is on.
  factory Lesson.of(Campus campus, ClassSession s, DateTime now) {
    final people = campus.people.section(s.slot.section);
    if (!s.start.isAfter(now)) {
      final r = campus.attendance.registerFor(s);
      return Lesson(r.submitted ? LessonStage.taken : LessonStage.taking, s, people, r);
    }
    final soon = s.start.difference(now) <= doors && !s.cancelled;
    return Lesson(soon ? LessonStage.gathering : LessonStage.quiet, s, people, null);
  }

  /// People start to arrive this long before a class.
  static const doors = Duration(minutes: 12);

  final LessonStage stage;

  /// Null when the teacher has no class ahead.
  final ClassSession? session;
  final List<Person> people;

  /// Null until the class has begun.
  final Register? register;

  int get total => people.length;
  int count(Mark m) => register?.count(m) ?? 0;
  int get marked => register?.marks.length ?? 0;
  int get left => total - marked;

  /// Nobody was marked by hand yet. Whoever has a doctor's note is in the
  /// register without it.
  bool get untouched => marked == count(Mark.excused);

  /// Came, on time or not.
  int get came => count(Mark.present) + count(Mark.late);

  /// What the seat of the person at index [i] of [people] looks like.
  Seat seat(int i, DateTime now) => switch (stage) {
    LessonStage.taking => Seat(
      lit: register!.marks[people[i].id] != null,
      mark: register!.marks[people[i].id],
    ),
    LessonStage.taken => Seat(mark: register!.marks[people[i].id]),
    LessonStage.gathering => Seat(here: _arrived(people[i], now)),
    LessonStage.quiet => const Seat(here: false),
  };

  /// Whether [p] has come in before the class. Everybody has their own moment: a
  /// few are early, and most come in the last minutes.
  bool _arrived(Person p, DateTime now) {
    final early = Dice(stableHash('${p.id} ${session!.id}')).unit();
    return session!.start.difference(now).inSeconds <= 20 + early * early * (doors.inSeconds - 60);
  }
}
