import '../../../core/core.dart';

/// Every room on the timetable, top floor first, as they lie in the building.
final rooms =
    [
      ...{for (final s in TimetableStore.slots) s.room},
    ]..sort((a, b) {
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

/// Teachers who could step in for [s]: they are not away and teach nothing else
/// at that time.
List<Person> freeFor(Campus c, ClassSession s) => [
  for (final p in c.people.ofRole(Role.teacher))
    if (p.id != s.teacherId && p.active && c.leave.free(p.id, s)) p,
];

/// `2A` for `CS-2A`, for places where every pixel counts.
String shortSection(String section) => section.split('-').last;

/// The colour of a section on the plan, the same everywhere.
Color sectionTone(String section) =>
    Hues.toneSolid(const {'CS-2A': 0, 'CS-2B': 1, 'CS-4A': 3}[section] ?? stableHash(section));
