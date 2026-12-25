import '../fmt.dart';
import 'inbox.dart';
import 'link.dart';
import 'outpass.dart';
import 'people.dart';
import 'store.dart';

/// Where a hostel resident is right now.
enum Presence { room, campus, out, late }

class HostelStore extends CampusStore {
  @override
  String get key => 'hostel';

  static const floors = 5;
  static const roomsPerFloor = 8;

  final Map<String, Presence> _presence = {};
  final Map<String, bool> _roll = {};
  DateTime? rollClosedAt;

  static String roomNo(int floor, int index) => '${floor}0${index + 1}';

  /// `Second floor`, where the rooms begin with a 2.
  static String floorName(int floor) => '${const ['Ground', 'First', 'Second', 'Third', 'Fourth', 'Fifth'][floor]} floor';

  List<Person> get residents => [for (final p in campus.people.all) if (p.room != null) p];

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

  void untick(String studentId) {
    if (!rollOpen) return;
    _roll.remove(studentId);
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
    return [for (final r in residents) if (_roll[r.id] == false && presenceOf(r.id) != Presence.out) r];
  }

  void closeRoll() {
    if (!rollOpen) return;
    rollClosedAt = now;
    final gone = missing;
    if (gone.isNotEmpty) {
      campus.inbox.sendRole(Role.security,
          glyph: InboxGlyph.hostel,
          title: gone.length == 1 ? '${gone.first.name} was not at roll call' : '${gone.length} were not at roll call',
          body: '${Fmt.list([for (final p in gone) '${p.name} from ${p.room}'])}.',
          link: const AppLink(LinkKind.outpass));
    }
    for (final p in gone) {
      if (p.id != Cast.student) continue;
      campus.inbox.send(
          to: p.id,
          glyph: InboxGlyph.hostel,
          title: 'You were not at roll call',
          body: '${campus.people.persona(Role.warden).first} did not find you in room ${p.room}. Write where you are.',
          link: const AppLink(LinkKind.write, Cast.warden));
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
    campus.inbox.sendRole(Role.warden, glyph: InboxGlyph.hostel, title: '${p.name} is back', body: 'Came in at ${Fmt.time(now)} and is on the way to ${p.room}.', link: AppLink(LinkKind.person, studentId));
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
    rollClosedAt = null;
    _settle();
  }

  @override
  Json toJson() => {
        'p': {for (final e in _presence.entries) e.key: e.value.name},
        'roll': _roll,
        'closed': toMs(rollClosedAt),
      };

  @override
  void fromJson(Json json) {
    _presence
      ..clear()
      ..addAll({
        for (final e in (json['p'] as Map).entries) e.key as String: enumOf(Presence.values, e.value, Presence.campus),
      });
    _roll
      ..clear()
      ..addAll((json['roll'] as Map).cast<String, bool>());
    rollClosedAt = fromMs(json['closed']);
    notifyListeners();
  }
}
