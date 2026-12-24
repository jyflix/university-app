import '../../../core/core.dart';
import '../house/house_look.dart';

/// Where tonight's roll call stands, read from the stores.
class RollCall {
  RollCall(this.campus) {
    for (final p in campus.hostel.residents) {
      final mark = campus.hostel.rollOf(p.id);
      if (campus.hostel.presenceOf(p.id) == Presence.out) {
        excused.add(p);
        continue;
      }
      total++;
      if (mark != null) counted++;
      if (mark == false) missing.add(p);
    }
  }

  final Campus campus;

  /// People to count: everyone who is not out on a pass.
  int total = 0;
  int counted = 0;
  final excused = <Person>[];
  final missing = <Person>[];

  int get here => counted - missing.length;
  bool get begun => counted > 0;
  bool get done => counted == total;

  /// When shutters may close and lamps may go out.
  static bool eveningAt(double hour) => hour >= 19.5 || hour < 5;

  /// Tonight's roll call is over.
  static bool closedTonight(Campus c) => c.hostel.rollClosedAt != null && eveningAt(c.clock.hour) && c.clock.now.difference(c.hostel.rollClosedAt!).inHours.abs() < 10;

  /// Clears the marks of an earlier night and rings the bell.
  static void begin(Campus c) {
    if (closedTonight(c)) return;
    if (!c.hostel.rollOpen) {
      c.hostel.reopenRoll();
      for (final p in c.hostel.residents) {
        if (c.hostel.rollOf(p.id) != null) c.hostel.untick(p.id);
      }
    }
    if (c.hostel.rollCounted == 0) gather(c, .93);
  }

  /// It is time to be home: whoever is about on campus goes to their room,
  /// save for the few who never hear the bell.
  static void gather(Campus c, double share) {
    for (final p in c.hostel.residents) {
      if (c.hostel.presenceOf(p.id) == Presence.campus && _usual(p, share)) c.hostel.setPresence(p.id, Presence.room);
    }
  }

  /// The clock was moved back to the day: most go where they were going.
  static void scatter(Campus c, double share) {
    for (final p in c.hostel.residents) {
      if (c.hostel.presenceOf(p.id) == Presence.room && !_usual(p, share)) c.hostel.setPresence(p.id, Presence.campus);
    }
  }

  /// The same people are in and out every time, as when the campus was seeded.
  static bool _usual(Person p, double share) => Dice(stableHash(p.id) + 17).chance(share);

  /// Knocks at one room. Whoever is there counts as in, whoever should be there
  /// and is not counts as missing.
  static void knock(Campus c, RoomSight room) {
    for (final p in room.people) {
      final at = c.hostel.presenceOf(p.id);
      if (at == Presence.out || c.hostel.rollOf(p.id) != null) continue;
      c.hostel.tick(p.id, present: at == Presence.room);
    }
  }
}

/// `Dev`, `Dev and Karan`, `Dev, Karan and 3 more`
String namesOf(List<Person> people) => switch (people) {
      [] => 'Nobody',
      [final a] => a.first,
      [final a, final b] => '${a.first} and ${b.first}',
      [final a, final b, final c] => '${a.first}, ${b.first} and ${c.first}',
      [final a, final b, ...final rest] => '${a.first}, ${b.first} and ${rest.length} more',
    };

/// Where somebody is, in a few words.
String whereIs(Campus c, Person p) {
  final now = c.clock.now;
  switch (c.hostel.presenceOf(p.id)) {
    case Presence.room:
      return 'In the room';
    case Presence.out:
      return 'Out until ${Fmt.dayTimeIn(c.outpass.activeOf(p.id)!.backBy, now).replaceFirst('today at ', '')}';
    case Presence.late:
      return 'Late since ${Fmt.dayTimeIn(c.outpass.activeOf(p.id)!.backBy, now).replaceFirst('today at ', '')}';
    case Presence.campus:
      final s = p.section == null ? null : c.timetable.sectionDay(p.section!, now).where((s) => !s.cancelled && s.phase(now) == SessionPhase.live).firstOrNull;
      return s == null ? 'Somewhere on campus' : 'In class, ${s.room}';
  }
}
