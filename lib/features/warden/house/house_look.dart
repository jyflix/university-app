import '../../../core/core.dart';
import '../repairs/job_card.dart';

/// The state of the house, which decides about its shutters and lamps.
enum HouseMood {
  /// Shutters open wherever somebody might be.
  open,

  /// Roll call: every shutter is closed until its room has been checked.
  round,

  /// After roll call. Lights out.
  asleep,
}

/// One room as it looks from the garden.
@immutable
class RoomSight {
  const RoomSight({
    required this.floor,
    required this.index,
    required this.people,
    required this.seen,
    required this.open,
    required this.lit,
    required this.late,
    required this.slips,
    required this.job,
  });

  final int floor;
  final int index;
  final List<Person> people;

  /// Who can be seen at the window, in the order of [people].
  final List<bool> seen;

  /// Whether the shutters are open.
  final bool open;

  /// Whether the lamp in the room is on.
  final bool lit;

  /// Whether somebody who should be here is not. An amber lamp hangs outside
  /// then.
  final bool late;

  /// How many yellow slips are pinned to the shutter: one for everyone who is
  /// out on a pass.
  final int slips;

  /// Whether a job card hangs from the sill, because something needs repair.
  final bool job;

  String get no => HostelStore.roomNo(floor, index);

  /// The same room with its shutters pushed open to look in.
  RoomSight get opened => RoomSight(
    floor: floor,
    index: index,
    people: people,
    seen: seen,
    open: true,
    lit: lit,
    late: late,
    slips: slips,
    job: job,
  );
}

/// How every room looks in this [mood]: five floors of eight rooms, the first
/// floor first.
List<RoomSight> sightsOf(Campus c, HouseMood mood) {
  final rooms = <String, List<Person>>{};
  for (final p in c.hostel.residents) {
    (rooms[p.room!] ??= []).add(p);
  }
  final broken = {for (final j in c.jobs.openJobs) ?roomOfJob(j)};
  return [
    for (var floor = 1; floor <= HostelStore.floors; floor++)
      for (var i = 0; i < HostelStore.roomsPerFloor; i++)
        _sight(c, mood, floor, i, rooms[HostelStore.roomNo(floor, i)] ?? const [], broken),
  ];
}

RoomSight _sight(
  Campus c,
  HouseMood mood,
  int floor,
  int index,
  List<Person> people,
  Set<String> broken,
) {
  final where = [for (final p in people) c.hostel.presenceOf(p.id)];
  final slips = where.where((w) => w == Presence.out || w == Presence.late).length;
  final round = mood == HouseMood.round;
  final checked = roomChecked(c.hostel, people);
  final missing = people.any(
    (p) => c.hostel.rollOf(p.id) == false && c.hostel.presenceOf(p.id) != Presence.out,
  );
  final seen = [
    for (final (i, p) in people.indexed)
      switch (mood) {
        HouseMood.open => where[i] == Presence.room,
        HouseMood.round => c.hostel.rollOf(p.id) ?? false,
        HouseMood.asleep => false,
      },
  ];
  return RoomSight(
    floor: floor,
    index: index,
    people: people,
    seen: seen,
    open: switch (mood) {
      HouseMood.open => where.any((w) => w == Presence.room || w == Presence.campus),
      HouseMood.round => checked && slips < people.length,
      HouseMood.asleep => false,
    },
    lit: seen.contains(true),
    late: round || mood == HouseMood.asleep ? missing : where.contains(Presence.late),
    slips: slips,
    job: !round && broken.contains(HostelStore.roomNo(floor, index)),
  );
}

/// Whether roll call is finished for a room with these [people]. Those who are
/// out on a pass are not counted, so a room where all are out is finished too.
bool roomChecked(HostelStore hostel, List<Person> people) =>
    people.every((p) => hostel.rollOf(p.id) != null || hostel.presenceOf(p.id) == Presence.out);

/// The number of the room in Kaveri House that a job card is about, or null
/// when it is about another place.
String? roomOfJob(Job j) =>
    inHouse(j) ? RegExp(r'\b[1-5]0[1-8]\b').firstMatch(j.place)?.group(0) : null;
