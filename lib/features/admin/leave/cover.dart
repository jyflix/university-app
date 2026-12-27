import '../../../core/core.dart';

/// What a leave would do to the timetable, and who could step in.
class CoverPlan {
  CoverPlan(this.campus, this.leave);
  final Campus campus;
  final Leave leave;

  /// The classes that would be without a teacher. Once the leave is granted,
  /// those it changed.
  late final List<ClassSession> classes = campus.leave.classesOf(leave);

  /// Why [who] cannot take [s], or null when they can.
  String? conflict(Person who, ClassSession s) {
    if (campus.leave.away(who.id, s.date)) return 'on leave';
    final busy = campus.timetable.clash(who.id, s);
    return busy == null ? null : 'teaches ${busy.slot.section} at ${Fmt.timeShort(busy.start)}';
  }

  /// Whether [who] is neither away nor teaching while [s] is on.
  bool canTake(Person who, ClassSession s) => campus.leave.free(who.id, s);

  /// Every other teacher, whoever can take the most classes first.
  late final List<Person> teachers = [
    for (final p in campus.people.ofRole(Role.teacher))
      if (p.id != leave.personId && p.active) p,
  ]..sort((a, b) => _share(b) - _share(a));

  int _share(Person p) => classes.where((s) => canTake(p, s)).length;

  /// The id of the teacher who can take the most of the classes. Null when there
  /// are none, or when nobody can take any.
  String? get best =>
      classes.isEmpty || teachers.isEmpty || _share(teachers.first) == 0 ? null : teachers.first.id;

  /// `Free for all 2`, or what keeps [p] from it: `Teaches CS-2B at 9:00`.
  String line(Person p) {
    final n = _share(p);
    if (n == classes.length) {
      return classes.length == 1 ? 'Free at that hour' : 'Free for all ${classes.length}';
    }
    final why = [for (final s in classes) ?conflict(p, s)].first;
    return n == 0
        ? why[0].toUpperCase() + why.substring(1)
        : 'Free for $n of ${classes.length}, $why';
  }
}
