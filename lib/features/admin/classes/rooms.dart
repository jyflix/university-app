import '../../../core/core.dart';

/// Every room on the timetable, top floor first, the way you would look at the
/// building.
final rooms = [...{for (final s in TimetableStore.slots) s.room}]..sort((a, b) {
    final (x, y) = (a.startsWith('Banyan'), b.startsWith('Banyan'));
    return x == y ? (x ? b.compareTo(a) : a.compareTo(b)) : (x ? -1 : 1);
  });

/// Whatever is in [room] while [s] is on, or null when it is free then.
ClassSession? takenBy(TimetableStore table, String room, ClassSession s) {
  for (final slot in TimetableStore.slots) {
    if (slot.weekday != s.date.weekday || slot.id == s.slot.id) continue;
    final other = table.session(slot, s.date);
    if (other.room == room && !other.cancelled && overlap(other, s)) return other;
  }
  return null;
}

/// Whether two classes on the same day are on at the same time.
bool overlap(ClassSession a, ClassSession b) => a.start.isBefore(b.end) && b.start.isBefore(a.end);

/// What [teacherId] teaches during [s], or null when they are free.
ClassSession? busyWith(TimetableStore table, String teacherId, ClassSession s) {
  for (final other in table.teacherDay(teacherId, s.date)) {
    if (other.id != s.id && !other.cancelled && other.teacherId == teacherId && overlap(other, s)) return other;
  }
  return null;
}

/// Whether [who] is away on [day] with the registrar's leave.
bool onLeave(LeaveStore leave, Person who, DateTime day) =>
    leave.of(who.id).any((l) => l.status == LeaveStatus.approved && !day.isBefore(l.from) && !day.isAfter(l.to));

/// Teachers who could step in for every one of [classes].
List<Person> freeFor(Campus c, List<ClassSession> classes, {required String except}) => [
      for (final p in c.people.ofRole(Role.teacher))
        if (p.id != except && p.active && classes.every((s) => busyWith(c.timetable, p.id, s) == null && !onLeave(c.leave, p, s.date))) p,
    ];

/// `2A` for `CS-2A`, for places where every pixel counts.
String shortSection(String section) => section.split('-').last;

/// The colour of a section on the plan, the same everywhere.
Color sectionTone(String section) => Hues.toneSolid(const {'CS-2A': 0, 'CS-2B': 1, 'CS-4A': 3}[section] ?? stableHash(section));
