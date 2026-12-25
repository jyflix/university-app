import '../fmt.dart';
import 'inbox.dart';
import 'link.dart';
import 'people.dart';
import 'store.dart';
import 'university.dart';

enum PassKind {
  outing('Day outing'),
  home('Going home'),
  urgent('Urgent');

  const PassKind(this.label);
  final String label;
}

enum PassStatus { requested, consented, approved, out, returned, declined, cancelled }

/// Handwriting on a slip: strokes of points, each with the width of the pen
/// there.
typedef Handwriting = List<List<(double x, double y, double wide)>>;

/// Where the middle of a stamp came down on a slip, as a share of its width and
/// height, and how far the stamp was turned.
typedef StampMark = ({double x, double y, double turn});

/// The canary slip. One pass travels through four pairs of hands: the student
/// fills it in, the guardian signs, the warden stamps, the gate punches it.
class Outpass {
  Outpass({
    required this.id,
    required this.studentId,
    required this.kind,
    required this.reason,
    required this.destination,
    required this.leaveAt,
    required this.backBy,
    required this.requestedAt,
    this.status = PassStatus.requested,
    this.consentAt,
    this.ink,
    this.approvedAt,
    this.stamp,
    this.outAt,
    this.inAt,
    this.declinedBy,
    this.declineReason,
  });

  final String id;
  final String studentId;
  final PassKind kind;
  final String reason;
  final String destination;
  final DateTime leaveAt;
  final DateTime backBy;
  final DateTime requestedAt;
  PassStatus status;

  /// Guardian signed.
  DateTime? consentAt;

  /// The signature as the guardian wrote it. Null when it was written for them.
  Handwriting? ink;

  /// Warden stamped.
  DateTime? approvedAt;

  /// How the stamp came down. Null when it sits in its ring.
  StampMark? stamp;

  /// Punched at the gate on the way out and on the way in.
  DateTime? outAt;
  DateTime? inAt;
  Role? declinedBy;
  String? declineReason;

  /// The code the gate reads.
  String get code => 'GP-${1000 + stableHash(id) % 9000}';

  bool get active =>
      status != PassStatus.returned && status != PassStatus.declined && status != PassStatus.cancelled;

  bool lateAt(DateTime now) =>
      status == PassStatus.out ? now.isAfter(backBy) : (inAt != null && inAt!.isAfter(backBy));

  /// Leaving a little before the time on the pass is fine.
  static const grace = Duration(minutes: 20);
  bool earlyAt(DateTime now) => now.isBefore(leaveAt.subtract(grace));

  /// Whoever has to act next, or null when nobody does.
  Role? get waitingOn => switch (status) {
        PassStatus.requested => Role.guardian,
        PassStatus.consented => Role.warden,
        PassStatus.approved => Role.security,
        PassStatus.out => Role.security,
        _ => null,
      };
}

class OutpassStore extends CampusStore {
  @override
  String get key => 'outpass';

  final List<Outpass> all = [];

  Outpass byId(String id) => all.firstWhere((p) => p.id == id);
  Outpass? byCode(String code) {
    final c = code.trim().toUpperCase();
    for (final p in all) {
      if (p.code == c || p.code.substring(3) == c) return p;
    }
    return null;
  }

  List<Outpass> of(String studentId) => [for (final p in all) if (p.studentId == studentId) p];
  Outpass? activeOf(String studentId) {
    for (final p in all) {
      if (p.studentId == studentId && p.active) return p;
    }
    return null;
  }

  List<Outpass> withStatus(PassStatus s) => [for (final p in all) if (p.status == s) p];
  List<Outpass> get late => [for (final p in all) if (p.status == PassStatus.out && p.lateAt(now)) p];

  Outpass request({
    required String studentId,
    required PassKind kind,
    required String reason,
    required String destination,
    required DateTime leaveAt,
    required DateTime backBy,
  }) {
    final p = Outpass(
      id: campus.nextId('op'),
      studentId: studentId,
      kind: kind,
      reason: reason,
      destination: destination,
      leaveAt: leaveAt,
      backBy: backBy,
      requestedAt: now,
    );
    all.insert(0, p);
    final who = campus.people.byId(studentId);
    if (who.guardianId != null) {
      campus.inbox.send(
        to: who.guardianId!,
        glyph: InboxGlyph.pass,
        title: '${who.first} asked to go out',
        body: '$reason. It needs your signature.',
        link: AppLink(LinkKind.outpass, p.id),
      );
    }
    commit();
    return p;
  }

  void consent(String id, {Handwriting? ink}) {
    final p = byId(id);
    if (p.status != PassStatus.requested) return;
    p
      ..status = PassStatus.consented
      ..consentAt = now
      ..ink = ink;
    final who = campus.people.byId(p.studentId);
    campus.inbox.sendRole(Role.warden,
        glyph: InboxGlyph.pass,
        title: 'Outpass for ${who.name}, room ${who.room}',
        body: 'Signed by a guardian. It needs your stamp.',
        link: AppLink(LinkKind.outpass, id));
    campus.inbox.send(
        to: p.studentId,
        glyph: InboxGlyph.pass,
        title: 'Your guardian signed the outpass',
        body: 'It is with the warden now.',
        link: AppLink(LinkKind.outpass, id));
    commit();
  }

  void approve(String id, {StampMark? stamp}) {
    final p = byId(id);
    if (p.status != PassStatus.consented && p.status != PassStatus.requested) return;
    p
      ..status = PassStatus.approved
      ..approvedAt = now
      ..stamp = stamp;
    final who = campus.people.byId(p.studentId);
    campus.inbox.send(
        to: p.studentId,
        glyph: InboxGlyph.pass,
        title: 'Outpass approved',
        body: 'Show ${p.code} at ${University.mainGate}.',
        link: AppLink(LinkKind.outpass, id));
    if (who.guardianId != null) {
      campus.inbox.send(
          to: who.guardianId!,
          glyph: InboxGlyph.pass,
          title: 'The warden approved ${who.first}’s outpass',
          body: 'You will hear from us when ${who.first} leaves and returns.',
          link: AppLink(LinkKind.outpass, id));
    }
    commit();
  }

  void decline(String id, {required Role by, required String reason}) {
    final p = byId(id);
    p
      ..status = PassStatus.declined
      ..declinedBy = by
      ..declineReason = reason;
    campus.inbox.send(
        to: p.studentId,
        glyph: InboxGlyph.pass,
        title: by == Role.guardian ? 'Your guardian said no this time' : 'The warden declined your outpass',
        body: reason,
        link: AppLink(LinkKind.outpass, id));
    commit();
  }

  void cancel(String id) {
    byId(id).status = PassStatus.cancelled;
    commit();
  }

  /// First punch: the student walks out of the gate.
  void punchOut(String id) {
    final p = byId(id);
    if (p.status != PassStatus.approved) return;
    final early = p.earlyAt(now);
    p
      ..status = PassStatus.out
      ..outAt = now;
    campus.gate.log(personId: p.studentId, into: false, note: early ? '${p.code}, early' : p.code);
    _tellGuardian(p, 'left campus');
    if (early) {
      campus.inbox.sendRole(Role.warden,
          glyph: InboxGlyph.pass,
          title: '${campus.people.byId(p.studentId).name} left early',
          body: 'Out at ${Fmt.time(now)}. The pass starts ${Fmt.dayTimeIn(p.leaveAt, now)}.',
          link: AppLink(LinkKind.outpass, id));
    }
    commit();
  }

  /// Second punch: the student is back.
  void punchIn(String id) {
    final p = byId(id);
    if (p.status != PassStatus.out) return;
    p
      ..status = PassStatus.returned
      ..inAt = now;
    campus.gate.log(personId: p.studentId, into: true, note: p.code);
    campus.hostel.setPresence(p.studentId, Presence.campus);
    _tellGuardian(p, p.lateAt(now) ? 'is back, later than planned' : 'is back on campus');
    commit();
  }

  void _tellGuardian(Outpass p, String what) {
    final who = campus.people.byId(p.studentId);
    if (who.guardianId == null) return;
    campus.inbox.send(
        to: who.guardianId!,
        glyph: InboxGlyph.pass,
        title: '${who.first} $what',
        body: '${University.mainGate}, just now.',
        link: AppLink(LinkKind.outpass, p.id));
  }

  @override
  void seed() {
    final t = campus.clock.today;
    DateTime at(int day, int hour, [int minute = 0]) => DateTime(t.year, t.month, t.day + day, hour, minute);
    final saturday = t.add(Duration(days: (DateTime.saturday - t.weekday + 7) % 7 == 0 ? 7 : (DateTime.saturday - t.weekday + 7) % 7));
    // Whenever the app is opened, somebody stands at the gate. After dark they
    // are on their way home rather than to the doctor.
    final dark = campus.clock.dark;
    final leaving = dark ? (kind: PassKind.home, reason: 'Night bus home', to: 'Nagpur', backBy: at(3, 19)) : (kind: PassKind.outing, reason: 'Eye check-up', to: 'Vasan clinic, Station Road', backBy: now.add(const Duration(hours: 4)));
    final next = dark ? (kind: PassKind.home, reason: 'A cousin’s wedding', to: 'Mysuru', backBy: at(2, 20)) : (kind: PassKind.outing, reason: 'Books from the old market', to: 'Old Town, Vanagiri', backBy: now.add(const Duration(hours: 5)));
    // Nobody goes out before breakfast: until ten they left the evening before.
    final out = now.hour < 10
        ? (kind: PassKind.home, reason: 'A night at an uncle’s', since: at(-1, 18, 20), backBy: at(0, now.hour < 6 ? 9 : 12))
        : dark
            ? (kind: PassKind.home, reason: 'A night at an uncle’s', since: ago(170), backBy: at(1, 9))
            : (kind: PassKind.outing, reason: now.hour < 12 ? 'Breakfast with an uncle' : 'Lunch with an uncle', since: ago(170), backBy: now.add(const Duration(hours: 2)));
    final late = now.hour < 12 ? (kind: PassKind.home, reason: 'A night at home', since: at(-1, 18)) : (kind: PassKind.outing, reason: 'Movie with friends', since: at(0, now.hour < 15 ? 9 : now.hour - 6, 10));
    all
      ..clear()
      ..addAll([
        Outpass(id: 'op-2', studentId: Cast.student, kind: PassKind.home, reason: 'Weekend at home', destination: 'Old Town, Vanagiri', leaveAt: saturday.add(const Duration(hours: 14)), backBy: saturday.add(const Duration(days: 1, hours: 20)), requestedAt: ago(40)),
        Outpass(id: 'op-3', studentId: 's-26', kind: PassKind.outing, reason: 'Passport appointment', destination: 'Passport office, Civil Lines', leaveAt: at(1, 9, 30), backBy: at(1, 16), requestedAt: ago(240), consentAt: ago(120), status: PassStatus.consented),
        Outpass(id: 'op-4', studentId: 's-41', kind: PassKind.home, reason: 'Sister’s engagement', destination: 'Nashik', leaveAt: at(2, 8), backBy: at(4, 19), requestedAt: ago(540), consentAt: ago(50), status: PassStatus.consented),
        Outpass(id: 'op-5', studentId: 's-7', kind: leaving.kind, reason: leaving.reason, destination: leaving.to, leaveAt: now.subtract(const Duration(minutes: 10)), backBy: leaving.backBy, requestedAt: ago(1560), consentAt: ago(1500), approvedAt: ago(1200), status: PassStatus.approved),
        Outpass(id: 'op-6', studentId: 's-58', kind: next.kind, reason: next.reason, destination: next.to, leaveAt: now.add(const Duration(minutes: 35)), backBy: next.backBy, requestedAt: ago(1320), consentAt: ago(1260), approvedAt: ago(1140), status: PassStatus.approved),
        Outpass(id: 'op-7', studentId: 's-33', kind: out.kind, reason: out.reason, destination: 'Lake Road', leaveAt: out.since, backBy: out.backBy, requestedAt: at(-2, 19), consentAt: at(-2, 20, 10), approvedAt: at(-1, 9, 30), outAt: out.since, status: PassStatus.out),
        Outpass(id: 'op-8', studentId: 's-19', kind: late.kind, reason: late.reason, destination: 'City Centre', leaveAt: late.since, backBy: now.subtract(const Duration(minutes: 50)), requestedAt: at(-2, 17), consentAt: at(-2, 21, 5), approvedAt: at(-1, 9, 40), outAt: late.since, status: PassStatus.out),
        Outpass(id: 'op-1', studentId: Cast.student, kind: PassKind.outing, reason: 'Dentist', destination: 'Civil Lines', leaveAt: at(-9, 15), backBy: at(-9, 19), requestedAt: at(-10, 11), consentAt: at(-10, 12, 20), approvedAt: at(-10, 18, 5), outAt: at(-9, 15, 12), inAt: at(-9, 18, 31), status: PassStatus.returned),
        Outpass(id: 'op-0', studentId: Cast.student, kind: PassKind.home, reason: 'Long weekend at home', destination: 'Old Town, Vanagiri', leaveAt: at(-40, 14), backBy: at(-36, 20), requestedAt: at(-44, 10), consentAt: at(-44, 13), approvedAt: at(-43, 9, 40), outAt: at(-40, 14, 25), inAt: at(-36, 19, 2), status: PassStatus.returned),
      ]);
    notifyListeners();
  }

  @override
  Json toJson() => {
        'all': [
          for (final p in all)
            {
              'id': p.id,
              'who': p.studentId,
              'k': p.kind.name,
              'why': p.reason,
              'where': p.destination,
              'l': toMs(p.leaveAt),
              'b': toMs(p.backBy),
              'r': toMs(p.requestedAt),
              's': p.status.name,
              'c': toMs(p.consentAt),
              'ink': [
                for (final s in p.ink ?? const <List<(double, double, double)>>[])
                  [for (final (x, y, w) in s) ...[_tenth(x), _tenth(y), _tenth(w)]],
              ],
              'a': toMs(p.approvedAt),
              'st': p.stamp == null ? null : [p.stamp!.x, p.stamp!.y, p.stamp!.turn],
              'o': toMs(p.outAt),
              'i': toMs(p.inAt),
              'db': p.declinedBy?.name,
              'dr': p.declineReason,
            },
        ],
      };

  @override
  void fromJson(Json json) {
    all
      ..clear()
      ..addAll(listOf(
          json['all'],
          (j) => Outpass(
                id: j['id'] as String,
                studentId: j['who'] as String,
                kind: enumOf(PassKind.values, j['k'], PassKind.outing),
                reason: j['why'] as String,
                destination: j['where'] as String,
                leaveAt: fromMs(j['l'])!,
                backBy: fromMs(j['b'])!,
                requestedAt: fromMs(j['r'])!,
                status: enumOf(PassStatus.values, j['s'], PassStatus.requested),
                consentAt: fromMs(j['c']),
                ink: _inkOf(j['ink'] as List?),
                approvedAt: fromMs(j['a']),
                stamp: switch (j['st']) { [final num x, final num y, final num turn] => (x: x.toDouble(), y: y.toDouble(), turn: turn.toDouble()), _ => null },
                outAt: fromMs(j['o']),
                inAt: fromMs(j['i']),
                declinedBy: j['db'] == null ? null : enumOf(Role.values, j['db'], Role.warden),
                declineReason: j['dr'] as String?,
              )));
    notifyListeners();
  }
}

double _tenth(double v) => (v * 10).roundToDouble() / 10;

Handwriting? _inkOf(List? strokes) => strokes == null || strokes.isEmpty
    ? null
    : [
        for (final s in strokes.cast<List>())
          [for (var i = 0; i + 2 < s.length; i += 3) ((s[i] as num).toDouble(), (s[i + 1] as num).toDouble(), (s[i + 2] as num).toDouble())],
      ];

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
    final h = campus.clock.hour;
    // Rooms are full at night, mostly empty during classes.
    final inRoom = switch (h) {
      < 6 || >= 22 => .93,
      < 9 => .7,
      < 17 => .22,
      < 20 => .45,
      _ => .72,
    };
    for (final r in residents) {
      final d = Dice(stableHash(r.id) + 17);
      _presence[r.id] = d.chance(inRoom) ? Presence.room : Presence.campus;
    }
    notifyListeners();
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

enum JobStatus { raised, assigned, started, done, confirmed }

enum JobKind {
  water('Water'),
  power('Power'),
  furniture('Furniture'),
  network('Wi-Fi'),
  cleaning('Cleaning'),
  other('Something else');

  const JobKind(this.label);
  final String label;
}

/// A repair, from the first complaint to the last bolt.
/// The name of a part inside a sentence: `fan capacitor`, but `LED tube`.
String partName(String part) => part.startsWith(RegExp('[A-Z]{2}')) ? part : part[0].toLowerCase() + part.substring(1);

/// `2 tap washers`, `1 box of bolts`, `3 network cables of 5 m`.
String partCount(int n, String part) {
  final [name, ...more] = partName(part).split(', ');
  if (more.firstOrNull == 'box') return '$n ${n == 1 ? 'box' : 'boxes'} of $name';
  return ['$n $name${n == 1 ? '' : 's'}', ...more].join(' of ');
}

class Job {
  Job({
    required this.id,
    required this.kind,
    required this.title,
    required this.detail,
    required this.place,
    required this.raisedBy,
    required this.raisedAt,
    this.placeId = 'kaveri',
    this.urgent = false,
    this.status = JobStatus.raised,
    this.assigneeId,
    this.assignedAt,
    this.startedAt,
    this.doneAt,
    this.confirmedAt,
    this.fixNote,
    Map<String, int>? used,
    this.rating,
  }) : used = used ?? {};
  final String id;
  final JobKind kind;
  final String title;
  final String detail;

  /// Human place, for example `Kaveri 304`.
  final String place;

  /// Building on the campus map.
  final String placeId;
  final String raisedBy;
  final DateTime raisedAt;
  bool urgent;
  JobStatus status;
  String? assigneeId;
  DateTime? assignedAt;
  DateTime? startedAt;
  DateTime? doneAt;
  DateTime? confirmedAt;
  String? fixNote;

  /// Parts from the store that went into it.
  final Map<String, int> used;
  int? rating;

  /// `Used 2 tap washers and 1 door hinge.` Nothing when it took no parts.
  String get usedLine {
    final all = [for (final MapEntry(key: part, value: n) in used.entries) if (n > 0) partCount(n, part)];
    if (all.isEmpty) return '';
    return 'Used ${all.length == 1 ? all.single : '${all.take(all.length - 1).join(', ')} and ${all.last}'}.';
  }

  /// What was done and what it took, as one text. Null when nobody wrote it down.
  String? get fixed {
    final all = [fixNote ?? '', usedLine].where((s) => s.isNotEmpty).join(' ');
    return all.isEmpty ? null : all;
  }

  bool get open => status != JobStatus.done && status != JobStatus.confirmed;

  Role? get waitingOn => switch (status) {
        JobStatus.raised => Role.warden,
        JobStatus.assigned || JobStatus.started => Role.facilities,
        JobStatus.done => Role.student,
        JobStatus.confirmed => null,
      };
}

class JobStore extends CampusStore {
  @override
  String get key => 'jobs';

  final List<Job> all = [];

  /// Spare parts on the shelf.
  final Map<String, int> parts = {};

  Job byId(String id) => all.firstWhere((j) => j.id == id);
  List<Job> raisedBy(String personId) => [for (final j in all) if (j.raisedBy == personId) j];
  List<Job> assignedTo(String personId) => [for (final j in all) if (j.assigneeId == personId) j];
  List<Job> withStatus(JobStatus s) => [for (final j in all) if (j.status == s) j];
  List<Job> get openJobs => [for (final j in all) if (j.open) j];

  Job raise({
    required JobKind kind,
    required String title,
    required String detail,
    required String place,
    required String by,
    String placeId = 'kaveri',
    bool urgent = false,
  }) {
    final j = Job(
      id: campus.nextId('jb'),
      kind: kind,
      title: title,
      detail: detail,
      place: place,
      placeId: placeId,
      raisedBy: by,
      raisedAt: now,
      urgent: urgent,
    );
    all.insert(0, j);
    campus.inbox.sendRole(Role.warden,
        glyph: InboxGlyph.job, title: '$title, $place', body: detail, link: AppLink(LinkKind.job, j.id));
    commit();
    return j;
  }

  /// Gives the job to somebody, who hears about it.
  void assign(String id, String personId, {bool? urgent}) {
    final j = byId(id);
    if (urgent != null) j.urgent = urgent;
    campus.inbox.send(
        to: personId,
        glyph: InboxGlyph.job,
        title: j.urgent ? 'Urgent: ${j.title}' : j.title,
        body: j.place,
        link: AppLink(LinkKind.job, id));
    take(id, personId);
  }

  /// Somebody picks the job up by themselves.
  void take(String id, String personId) {
    byId(id)
      ..status = JobStatus.assigned
      ..assigneeId = personId
      ..assignedAt = now;
    commit();
  }

  void start(String id) {
    byId(id)
      ..status = JobStatus.started
      ..startedAt = now;
    commit();
  }

  /// A job that had to be done again keeps what was written the first time.
  void finish(String id, {String note = '', Map<String, int> used = const {}}) {
    final j = byId(id)
      ..status = JobStatus.done
      ..doneAt = now;
    j.fixNote = [j.fixNote ?? '', note].where((s) => s.isNotEmpty).join(' ');
    used.forEach((part, n) {
      parts[part] = ((parts[part] ?? 0) - n).clamp(0, 999);
      j.used[part] = (j.used[part] ?? 0) + n;
    });
    campus.inbox.send(
        to: j.raisedBy,
        glyph: InboxGlyph.job,
        title: '${j.title} is fixed',
        body: 'Tell us how it went.',
        link: AppLink(LinkKind.job, id));
    commit();
  }

  void confirm(String id, int rating) {
    byId(id)
      ..status = JobStatus.confirmed
      ..confirmedAt = now
      ..rating = rating;
    commit();
  }

  /// Whoever asked for it says it is still broken.
  void reopen(String id) {
    final j = byId(id)
      ..status = JobStatus.assigned
      ..assignedAt = now
      ..startedAt = null
      ..doneAt = null;
    if (j.assigneeId != null) {
      campus.inbox.send(
          to: j.assigneeId!,
          glyph: InboxGlyph.job,
          title: '${j.title}, still broken',
          body: '${campus.people.byId(j.raisedBy).first} tried it in ${j.place}.',
          link: AppLink(LinkKind.job, id));
    }
    commit();
  }

  void restock(String part, int n) {
    parts[part] = (parts[part] ?? 0) + n;
    commit();
  }

  double get averageRating {
    final rated = [for (final j in all) if (j.rating != null) j.rating!];
    return rated.isEmpty ? 0 : rated.reduce((a, b) => a + b) / rated.length;
  }

  @override
  void seed() {
    all
      ..clear()
      ..addAll([
        Job(id: 'jb-1', kind: JobKind.water, title: 'Leaking tap', detail: 'Drips all night and the drain is slow.', place: 'Kaveri 304', raisedBy: 's-39', raisedAt: ago(70)),
        Job(id: 'jb-2', kind: JobKind.network, title: 'No Wi-Fi in the corner room', detail: 'Signal drops every few minutes near the window.', place: 'Kaveri 508', raisedBy: 's-79', raisedAt: ago(200)),
        Job(id: 'jb-3', kind: JobKind.power, title: 'Fan makes a grinding noise', detail: 'Worse at speed 4 and 5.', place: 'Kaveri 206', raisedBy: Cast.student, raisedAt: ago(1500), status: JobStatus.assigned, assigneeId: Cast.fixer, assignedAt: ago(1380)),
        Job(id: 'jb-4', kind: JobKind.water, title: 'Water cooler not cooling', detail: 'Second floor, next to the stairs.', place: 'Banyan Block', placeId: 'banyan', raisedBy: Cast.teacher, raisedAt: ago(400), urgent: true, status: JobStatus.assigned, assigneeId: Cast.fixer, assignedAt: ago(390)),
        Job(id: 'jb-5', kind: JobKind.power, title: 'Reading lamp out', detail: 'Desk 14 by the window.', place: 'Peepal Library', placeId: 'library', raisedBy: Cast.librarian, raisedAt: ago(600), status: JobStatus.started, assigneeId: Cast.fixer, assignedAt: ago(520), startedAt: ago(35)),
        Job(id: 'jb-6', kind: JobKind.furniture, title: 'Broken bench', detail: 'One leg is loose near the serving counter.', place: 'Annapurna Canteen', placeId: 'canteen', raisedBy: Cast.cook, raisedAt: ago(2600), status: JobStatus.done, assigneeId: Cast.fixer, assignedAt: ago(2400), startedAt: ago(1500), doneAt: ago(1420), fixNote: 'New bolt and bracket.', used: {'Bolts, box': 1}),
        Job(id: 'jb-7', kind: JobKind.water, title: 'Geyser not heating', detail: 'Third floor bathroom.', place: 'Kaveri 3rd floor', raisedBy: 's-44', raisedAt: ago(5200), status: JobStatus.confirmed, assigneeId: 'p-vinay', assignedAt: ago(4900), startedAt: ago(4300), doneAt: ago(4100), confirmedAt: ago(3900), fixNote: 'Replaced the element.', used: {'Geyser element': 1}, rating: 5),
        Job(id: 'jb-8', kind: JobKind.cleaning, title: 'Pigeon nest above the stairs', detail: 'Moved with care, please.', place: 'Kaveri 5th floor', raisedBy: 's-71', raisedAt: ago(8800), status: JobStatus.confirmed, assigneeId: Cast.fixer, assignedAt: ago(8500), startedAt: ago(7600), doneAt: ago(7300), confirmedAt: ago(7200), fixNote: 'Nest moved to the neem tree.', rating: 4),
      ]);
    parts
      ..clear()
      ..addAll({'Tap washer': 24, 'LED tube': 11, 'Fan capacitor': 3, 'Door hinge': 16, 'Network cable, 5 m': 7, 'Geyser element': 2, 'Bolts, box': 9});
    notifyListeners();
  }

  @override
  Json toJson() => {
        'parts': parts,
        'all': [
          for (final j in all)
            {
              'id': j.id,
              'k': j.kind.name,
              't': j.title,
              'd': j.detail,
              'p': j.place,
              'pid': j.placeId,
              'by': j.raisedBy,
              'at': toMs(j.raisedAt),
              'u': j.urgent,
              's': j.status.name,
              'a': j.assigneeId,
              'as': toMs(j.assignedAt),
              'st': toMs(j.startedAt),
              'dn': toMs(j.doneAt),
              'cf': toMs(j.confirmedAt),
              'n': j.fixNote,
              'ps': j.used,
              'r': j.rating,
            },
        ],
      };

  @override
  void fromJson(Json json) {
    parts
      ..clear()
      ..addAll((json['parts'] as Map).cast<String, int>());
    all
      ..clear()
      ..addAll(listOf(
          json['all'],
          (j) => Job(
                id: j['id'] as String,
                kind: enumOf(JobKind.values, j['k'], JobKind.other),
                title: j['t'] as String,
                detail: j['d'] as String,
                place: j['p'] as String,
                placeId: j['pid'] as String,
                raisedBy: j['by'] as String,
                raisedAt: fromMs(j['at'])!,
                urgent: j['u'] as bool,
                status: enumOf(JobStatus.values, j['s'], JobStatus.raised),
                assigneeId: j['a'] as String?,
                assignedAt: fromMs(j['as']),
                startedAt: fromMs(j['st']),
                doneAt: fromMs(j['dn']),
                confirmedAt: fromMs(j['cf']),
                fixNote: j['n'] as String?,
                used: {...?(j['ps'] as Map?)?.cast<String, int>()},
                rating: j['r'] as int?,
              )));
    notifyListeners();
  }
}
