import 'inbox.dart';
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
    _roll.remove(studentId);
    commit();
  }

  /// Marks everyone who should be in their room as present.
  void tickEveryoneIn() {
    for (final r in residents) {
      if (presenceOf(r.id) == Presence.room) _roll.putIfAbsent(r.id, () => true);
    }
    commit();
  }

  void closeRoll() {
    rollClosedAt = now;
    final missing = [
      for (final r in residents)
        if (_roll[r.id] == false && presenceOf(r.id) != Presence.out) r,
    ];
    if (missing.isNotEmpty) {
      campus.inbox.sendRole(Role.security,
          glyph: InboxGlyph.hostel,
          title: '${missing.length} not in at roll call',
          body: missing.map((m) => '${m.name}, ${m.room}').join('; '));
    }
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
