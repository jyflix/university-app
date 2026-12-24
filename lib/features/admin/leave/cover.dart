import '../../../core/core.dart';
import '../classes/rooms.dart';

/// What a leave would do to the timetable, and who could step in.
class CoverPlan {
  CoverPlan(this.campus, this.leave);
  final Campus campus;
  final Leave leave;

  /// The classes that fall on the days away and have not begun, except those
  /// that are cancelled already.
  late final List<ClassSession> classes = [
    for (final s in _all) if (!s.cancelled && s.start.isAfter(campus.clock.now)) s,
  ];

  /// The same, whatever became of them.
  late final List<ClassSession> settled = [for (final s in _all) if (s.change != null) s];

  late final List<ClassSession> _all = [
    for (var d = leave.from; !d.isAfter(leave.to); d = DateTime(d.year, d.month, d.day + 1))
      for (final s in campus.timetable.teacherDay(leave.personId, d))
        if (s.course.teacherId == leave.personId) s,
  ];

  /// Why [who] cannot take [s], or null when they can.
  String? conflict(Person who, ClassSession s) {
    if (onLeave(campus.leave, who, s.date)) return 'on leave';
    final busy = busyWith(campus.timetable, who.id, s);
    return busy == null ? null : 'teaches ${busy.slot.section} at ${Fmt.timeShort(busy.start)}';
  }

  bool canTake(Person who, ClassSession s) => conflict(who, s) == null;

  /// Every teacher, whoever can take most first.
  late final List<Person> teachers = [
    for (final p in campus.people.ofRole(Role.teacher)) if (p.id != leave.personId && p.active) p,
  ]..sort((a, b) => _share(b) - _share(a));

  int _share(Person p) => classes.where((s) => canTake(p, s)).length;

  /// Somebody who can do it all, or as much of it as possible.
  String? get best => classes.isEmpty || teachers.isEmpty || _share(teachers.first) == 0 ? null : teachers.first.id;

  /// `Free for both classes`, `Teaches CS-2B at 9:00`.
  String line(Person p) {
    final n = _share(p);
    if (n == classes.length) return classes.length == 1 ? 'Free at that hour' : 'Free for all ${classes.length}';
    final why = [for (final s in classes) ?conflict(p, s)].first;
    return n == 0 ? why[0].toUpperCase() + why.substring(1) : 'Free for $n of ${classes.length}, $why';
  }

  /// Grants the leave. [coverId] takes what they can; the rest is cancelled.
  void grant(Person me, String? coverId) {
    final cover = campus.people.find(coverId);
    final taken = [for (final s in classes) if (cover != null && canTake(cover, s)) s];
    for (final s in classes) {
      if (!taken.contains(s)) campus.timetable.cancel(s);
    }
    leave.coverId = taken.isEmpty ? null : coverId;
    campus.leave.decide(leave.id, approve: true);
    if (cover != null && taken.isNotEmpty) {
      final s = taken.first, away = campus.people.byId(leave.personId).styled;
      campus.chat.send(
        campus.chat.between(me.id, cover.id).id,
        me.id,
        'You stand in for $away: ${s.course.name}, ${s.slot.section}, ${Fmt.date(s.date)} at ${Fmt.time(s.start)} in ${s.room}${taken.length == 1 ? '.' : ', and ${taken.length - 1} more.'}',
      );
    }
  }
}
