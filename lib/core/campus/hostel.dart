import '../fmt.dart';
import 'inbox.dart';
import 'link.dart';
import 'outpass.dart';
import 'people.dart';
import 'store.dart';
import 'university.dart';

/// Where a hostel resident is right now.
enum Presence { room, campus, out, late }

enum BedStatus { asked, given, declined, cancelled }

/// Somebody needs a bed in the house, or another one than they have.
class BedRequest {
  BedRequest({
    required this.id,
    required this.personId,
    required this.why,
    required this.at,
    this.from,
    this.status = BedStatus.asked,
    this.room,
    this.decidedAt,
    this.reason,
  });
  final String id;
  final String personId;

  /// Empty when the warden moved them without being asked.
  final String why;
  final DateTime at;

  /// The room they lived in then. Null for somebody who is new.
  final String? from;
  BedStatus status;

  /// The room they got.
  String? room;
  DateTime? decidedAt;

  /// Why not.
  String? reason;

  bool get open => status == BedStatus.asked;
}

class HostelStore extends CampusStore {
  @override
  String get key => 'hostel';

  static const floors = 5;
  static const roomsPerFloor = 8;
  static const bedsPerRoom = 2;

  final Map<String, Presence> _presence = {};
  final Map<String, bool> _roll = {};
  DateTime? rollClosedAt;

  static String roomNo(int floor, int index) => '${floor}0${index + 1}';

  /// `Second floor`, where the rooms begin with a 2.
  static String floorName(int floor) =>
      '${const ['Ground', 'First', 'Second', 'Third', 'Fourth', 'Fifth'][floor]} floor';

  List<Person> get residents => [
    for (final p in campus.people.all)
      if (p.room != null) p,
  ];

  // Beds.

  /// Everyone who asked for a bed, the newest first.
  final List<BedRequest> beds = [];

  /// Requests nobody has decided yet, the longest wait first.
  List<BedRequest> get toHouse => [
    for (final b in beds)
      if (b.open) b,
  ]..sort((a, b) => a.at.compareTo(b.at));

  /// What [personId] asked for last.
  BedRequest? bedOf(String personId) =>
      beds.where((b) => b.personId == personId && b.status != BedStatus.cancelled).firstOrNull;

  /// Rooms with a free bed, the lowest number first.
  List<String> get freeBeds {
    final taken = <String, int>{};
    for (final p in residents) {
      taken[p.room!] = (taken[p.room!] ?? 0) + 1;
    }
    return [
      for (var floor = 1; floor <= floors; floor++)
        for (var i = 0; i < roomsPerFloor; i++)
          if ((taken[roomNo(floor, i)] ?? 0) < bedsPerRoom) roomNo(floor, i),
    ];
  }

  /// `Fifth floor` for `508`.
  static String floorOf(String room) => floorName(int.parse(room[0]));

  BedRequest askForBed(String personId, {required String why}) {
    if (toHouse.where((b) => b.personId == personId).firstOrNull case final waiting?) {
      return waiting;
    }
    final p = campus.people.byId(personId), free = freeBeds.length;
    final b = BedRequest(
      id: campus.nextId('bd'),
      personId: personId,
      why: why,
      at: now,
      from: p.room,
    );
    beds.insert(0, b);
    _bedNews(
      b,
      Cast.warden,
      p.room == null ? '${p.name} needs a bed' : '${p.name} would like another room',
      '$why. ${free == 0 ? 'Every bed is taken.' : '${Fmt.plural(free, 'bed is', 'beds are')} free.'}',
    );
    commit();
    return b;
  }

  /// Gives somebody a bed in [room], whether they asked or not. They hear it,
  /// and their family, whoever lives there, and the desk that asked for them.
  void moveTo(String personId, String room) {
    final p = campus.people.byId(personId);
    if (p.room == room || !freeBeds.contains(room)) return;
    final mate = campus.people.inRoom(room).firstOrNull;
    var b = toHouse.where((b) => b.personId == personId).firstOrNull;
    if (b == null) {
      beds.insert(
        0,
        b = BedRequest(id: campus.nextId('bd'), personId: personId, why: '', at: now, from: p.room),
      );
    }
    b
      ..status = BedStatus.given
      ..room = room
      ..decidedAt = now;
    campus.people.setRoom(personId, room);
    _presence[personId] = usualOf(personId);
    _bedNews(
      b,
      personId,
      'Your room is $room now',
      '${floorOf(room)}. ${mate == null ? 'You have it to yourself for now.' : 'You share it with ${mate.name}.'}',
    );
    if (p.guardianId case final family?) {
      _bedNews(
        b,
        family,
        '${p.first} lives in room $room now',
        '${University.hostel}, ${floorOf(room).toLowerCase()}.',
      );
    }
    if (mate != null) {
      _bedNews(
        b,
        mate.id,
        '${p.name} shares your room now',
        b.from == null ? 'They are new here.' : 'They moved in from ${b.from}.',
      );
    }
    _tellDesk(b, '${p.name} has a bed', 'Room $room in ${University.hostel}.');
    commit();
  }

  void refuseBed(String id, String reason) {
    final b = beds.firstWhere((b) => b.id == id);
    if (!b.open) return;
    b
      ..status = BedStatus.declined
      ..reason = reason
      ..decidedAt = now;
    _bedNews(b, b.personId, 'No other room this time', reason);
    _tellDesk(b, 'No bed for ${campus.people.byId(b.personId).name} this time', reason);
    commit();
  }

  /// Taken back before anybody decided.
  void cancelBed(String id) {
    final b = beds.firstWhere((b) => b.id == id);
    if (!b.open) return;
    b.status = BedStatus.cancelled;
    campus.inbox.forget(AppLink(LinkKind.bed, id));
    commit();
  }

  void _bedNews(BedRequest b, String to, String title, String body) => campus.inbox.send(
    to: to,
    glyph: InboxGlyph.hostel,
    title: title,
    body: body,
    link: AppLink(LinkKind.bed, b.id),
  );

  /// For somebody new the admissions desk asked.
  void _tellDesk(BedRequest b, String title, String body) {
    if (b.from == null) _bedNews(b, Cast.admissions, title, body);
  }

  /// Combines the outpass book with what the warden has seen.
  Presence presenceOf(String studentId) {
    final pass = campus.outpass.activeOf(studentId);
    if (pass != null && pass.status == PassStatus.out) {
      return pass.lateAt(now) ? Presence.late : Presence.out;
    }
    return _presence[studentId] ?? Presence.campus;
  }

  int countOf(Presence p) => residents.where((r) => presenceOf(r.id) == p).length;

  /// Where somebody is at this hour by habit: most rooms are full at night and
  /// empty during classes, and the same few are always about.
  Presence usualOf(String studentId) {
    final home = switch (campus.clock.hour) {
      < 6 || >= 22 => .93,
      < 9 => .7,
      < 17 => .22,
      < 20 => .45,
      _ => .72,
    };
    return Dice(stableHash(studentId) + 17).chance(home) ? Presence.room : Presence.campus;
  }

  void _settle() {
    for (final r in residents) {
      _presence[r.id] = usualOf(r.id);
    }
    notifyListeners();
  }

  @override
  void turned(Duration by) => _settle();

  void setPresence(String studentId, Presence p) {
    _presence[studentId] = p;
    commit();
  }

  // Night roll call.
  bool? rollOf(String studentId) => _roll[studentId];
  int get rollCounted => _roll.length;
  bool get rollOpen => rollClosedAt == null;

  void tick(String studentId, {required bool present}) {
    if (!rollOpen) return;
    _roll[studentId] = present;
    if (present) _presence[studentId] = Presence.room;
    commit();
  }

  /// Marks everyone who should be in their room as present.
  void tickEveryoneIn() {
    if (!rollOpen) return;
    for (final r in residents) {
      if (presenceOf(r.id) == Presence.room) _roll.putIfAbsent(r.id, () => true);
    }
    commit();
  }

  /// Whoever was not there when the last roll was closed and has not turned up
  /// since. By the next morning nobody looks for them any more.
  List<Person> get missing {
    final at = rollClosedAt;
    if (at == null || now.difference(at).inHours.abs() >= 10) return const [];
    return [
      for (final r in residents)
        if (_roll[r.id] == false && presenceOf(r.id) != Presence.out) r,
    ];
  }

  void closeRoll() {
    if (!rollOpen) return;
    rollClosedAt = now;
    final gone = missing;
    if (gone.isNotEmpty) {
      campus.inbox.sendRole(
        Role.security,
        glyph: InboxGlyph.hostel,
        title: gone.length == 1
            ? '${gone.first.name} was not at roll call'
            : '${gone.length} were not at roll call',
        body: '${Fmt.list([for (final p in gone) '${p.name} from ${p.room}'])}.',
        link: const AppLink(LinkKind.outpass),
      );
    }
    for (final p in gone) {
      if (p.id != Cast.student) continue;
      campus.inbox.send(
        to: p.id,
        glyph: InboxGlyph.hostel,
        title: 'You were not at roll call',
        body:
            '${campus.people.persona(Role.warden).first} did not find you in room ${p.room}. Write where you are.',
        link: const AppLink(LinkKind.write, Cast.warden),
      );
    }
    commit();
  }

  /// Somebody who was missing came in through the gate. The warden can stop
  /// worrying.
  void found(String studentId) {
    final p = missing.where((p) => p.id == studentId).firstOrNull;
    if (p == null) return;
    _roll[studentId] = true;
    _presence[studentId] = Presence.room;
    campus.inbox.sendRole(
      Role.warden,
      glyph: InboxGlyph.hostel,
      title: '${p.name} is back',
      body: 'Came in at ${Fmt.time(now)} and is on the way to ${p.room}.',
      link: AppLink(LinkKind.person, studentId),
    );
    commit();
  }

  /// Goes on with a roll that was closed too early.
  void reopenRoll() {
    rollClosedAt = null;
    commit();
  }

  /// Rings the bell for a new night: nobody has been counted yet.
  void startRoll() {
    _roll.clear();
    rollClosedAt = null;
    commit();
  }

  @override
  void seed() {
    _presence.clear();
    _roll.clear();
    beds.clear();
    rollClosedAt = null;
    _settle();
  }

  @override
  Json toJson() => {
    'p': {for (final e in _presence.entries) e.key: e.value.name},
    'roll': _roll,
    'closed': toMs(rollClosedAt),
    'beds': [
      for (final b in beds)
        {
          'id': b.id,
          'who': b.personId,
          'why': b.why,
          'at': toMs(b.at),
          'from': b.from,
          's': b.status.name,
          'room': b.room,
          'd': toMs(b.decidedAt),
          'no': b.reason,
        },
    ],
  };

  @override
  void fromJson(Json json) {
    _presence
      ..clear()
      ..addAll({
        for (final e in (json['p'] as Map).entries)
          e.key as String: enumOf(Presence.values, e.value, Presence.campus),
      });
    _roll
      ..clear()
      ..addAll((json['roll'] as Map).cast<String, bool>());
    rollClosedAt = fromMs(json['closed']);
    beds
      ..clear()
      ..addAll(
        listOf(
          json['beds'],
          (j) => BedRequest(
            id: j['id'] as String,
            personId: j['who'] as String,
            why: j['why'] as String,
            at: fromMs(j['at'])!,
            from: j['from'] as String?,
            status: enumOf(BedStatus.values, j['s'], BedStatus.asked),
            room: j['room'] as String?,
            decidedAt: fromMs(j['d']),
            reason: j['no'] as String?,
          ),
        ),
      );
    notifyListeners();
  }
}
