import '../../../../core/core.dart';

/// The best guess at where [me] is right now, with the reason for it: the class
/// that is on, or else the place where someone of their role usually is.
({Place place, String why}) whereIs(Campus campus, Person me) {
  final now = campus.clock.now;
  if (me.section case final section?) {
    for (final s in campus.timetable.sectionDay(section, now)) {
      if (s.phase(now) == SessionPhase.live) {
        return (place: University.place('banyan'), why: 'You have class there now');
      }
    }
  }
  if (me.role == Role.teacher) {
    for (final s in campus.timetable.teacherDay(me.id, now)) {
      if (s.phase(now) == SessionPhase.live) {
        return (place: University.place('banyan'), why: 'You teach there now');
      }
    }
  }
  final post = switch (me.role) {
    Role.teacher => 'banyan',
    Role.guardian || Role.security => 'gate',
    Role.cafeteria => 'canteen',
    Role.warden || Role.facilities => 'kaveri',
    Role.librarian => 'library',
    Role.transport => 'bus',
    Role.health => 'clinic',
    Role.student => me.room != null && (now.hour < 8 || now.hour >= 20) ? 'kaveri' : 'canteen',
    _ => 'admin',
  };
  final why = switch (me.role) {
    Role.student => post == 'kaveri' ? 'Your room is there' : 'You have no class now',
    Role.guardian => 'Visitors come in here',
    _ => 'You work there',
  };
  return (place: University.place(post), why: why);
}
