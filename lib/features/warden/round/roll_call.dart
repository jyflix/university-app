import '../../../core/core.dart';
import '../house/house_look.dart';
import '../rooms/pass_record.dart';

/// How far tonight's roll call is. The numbers are counted once, when the
/// object is made, so make a new one after a change.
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

  /// Whether it is late enough for roll call: from half past seven in the
  /// evening until five.
  static bool eveningAt(double hour) => hour >= 19.5 || hour < 5;

  /// Whether tonight's roll call has been closed.
  static bool closedTonight(Campus c) =>
      c.hostel.rollClosedAt != null &&
      eveningAt(c.clock.hour) &&
      c.clock.now.difference(c.hostel.rollClosedAt!).inHours.abs() < 10;

  /// Starts tonight's roll call, unless it is closed already, and sends people
  /// to their rooms when nobody has been counted yet.
  static void begin(Campus c) {
    if (closedTonight(c)) return;
    if (!c.hostel.rollOpen) c.hostel.startRoll();
    if (c.hostel.rollCounted == 0) gather(c, .93);
  }

  /// Sends people who are on campus to their rooms, as at curfew. [share] is
  /// how many of them go, from 0 to 1.
  static void gather(Campus c, double share) {
    for (final p in c.hostel.residents) {
      if (c.hostel.presenceOf(p.id) == Presence.campus && _usual(p, share)) {
        c.hostel.setPresence(p.id, Presence.room);
      }
    }
  }

  /// Sends people from their rooms out to the campus, for a clock that was
  /// moved back to the day. [share] is how many stay in, from 0 to 1.
  static void scatter(Campus c, double share) {
    for (final p in c.hostel.residents) {
      if (c.hostel.presenceOf(p.id) == Presence.room && !_usual(p, share)) {
        c.hostel.setPresence(p.id, Presence.campus);
      }
    }
  }

  /// Whether somebody belongs to the [share] of people who are in. It is the
  /// same people every time.
  static bool _usual(Person p, double share) => Dice(stableHash(p.id) + 17).chance(share);

  /// Counts one room: whoever is there is marked as in, everybody else as
  /// missing. People who are out on a pass or already marked are left alone.
  static void knock(Campus c, RoomSight room) {
    for (final p in room.people) {
      final at = c.hostel.presenceOf(p.id);
      if (at == Presence.out || c.hostel.rollOf(p.id) != null) continue;
      c.hostel.tick(p.id, present: at == Presence.room);
    }
  }
}

/// First names in one line: `Dev`, `Dev and Karan`, `Dev, Karan and 3 more`.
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
      return 'Out until ${hourOrDay(c.outpass.activeOf(p.id)!.backBy, now)}';
    case Presence.late:
      return 'Late since ${hourOrDay(c.outpass.activeOf(p.id)!.backBy, now)}';
    case Presence.campus:
      final s = p.section == null
          ? null
          : c.timetable
                .sectionDay(p.section!, now)
                .where((s) => !s.cancelled && s.phase(now) == SessionPhase.live)
                .firstOrNull;
      return s == null ? 'Somewhere on campus' : 'In class, ${s.room}';
  }
}
