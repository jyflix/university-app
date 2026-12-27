import '../fmt.dart';
import 'hostel.dart';
import 'inbox.dart';
import 'link.dart';
import 'people.dart';
import 'store.dart';
import 'university.dart';

/// What an outpass is for. The warden may stamp an urgent one before the
/// guardian has signed it.
enum PassKind {
  outing('Day outing'),
  home('Going home'),
  urgent('Urgent');

  const PassKind(this.label);
  final String label;
}

/// How far an [Outpass] has come: asked for, signed by the guardian, stamped by
/// the warden, in use, and over in one of three ways.
enum PassStatus { requested, consented, approved, out, returned, declined, cancelled }

/// Handwriting on a slip: a list of strokes. Each stroke is a list of points
/// with the width of the line there.
typedef Handwriting = List<List<(double x, double y, double wide)>>;

/// Where the middle of a stamp came down on a slip, as a share of its width and
/// height, and how far the stamp was turned.
typedef StampMark = ({double x, double y, double turn});

/// An outpass: the yellow slip with which a student may leave the hostel for a
/// while. It passes through four pairs of hands. The student fills it in, the
/// guardian signs, the warden stamps, and the gate punches it on the way out
/// and on the way back in.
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

  /// When the guardian signed.
  DateTime? consentAt;

  /// The signature as the guardian drew it. Null when they did not draw one. The
  /// slip then shows their name.
  Handwriting? ink;

  /// When the warden stamped it.
  DateTime? approvedAt;

  /// Where the stamp came down. Null when it sits in the ring printed for it.
  StampMark? stamp;

  /// When the gate punched it on the way out, and [inAt] on the way back in.
  DateTime? outAt;
  DateTime? inAt;
  Role? declinedBy;
  String? declineReason;

  /// The code the gate reads.
  String get code => 'GP-${1000 + stableHash(id) % 9000}';

  /// Whether it is not over yet: neither used, declined nor taken back.
  bool get active =>
      status != PassStatus.returned &&
      status != PassStatus.declined &&
      status != PassStatus.cancelled;

  /// Whether the student is out for longer than allowed, or came back too late.
  bool lateAt(DateTime now) =>
      status == PassStatus.out ? now.isAfter(backBy) : (inAt != null && inAt!.isAfter(backBy));

  /// Whether the time on it has run out before the student left.
  bool overAt(DateTime now) => active && outAt == null && !now.isBefore(backBy);

  /// How long before [leaveAt] a student may leave without being early.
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

/// The outpasses of the hostel, from the student who asks for one to the gate
/// that lets them back in.
///
/// Student, guardian, warden and guard each do their own step, and the inbox
/// tells the others. An action does nothing when the pass is not at that step,
/// because somebody else may have been faster. The two punches also write into
/// the book of [GateStore], and the second tells [HostelStore] that the student
/// is back.
class OutpassStore extends CampusStore {
  @override
  String get key => 'outpass';

  final List<Outpass> all = [];

  Outpass byId(String id) => all.firstWhere((p) => p.id == id);

  /// Finds a pass by its code, with or without the `GP-`. Null when there is none.
  Outpass? byCode(String code) {
    final c = code.trim().toUpperCase();
    for (final p in all) {
      if (p.code == c || p.code.substring(3) == c) return p;
    }
    return null;
  }

  List<Outpass> of(String studentId) => [
    for (final p in all)
      if (p.studentId == studentId) p,
  ];

  /// The passes of a student that are not over: the one they are out with first,
  /// then by the time they leave.
  List<Outpass> openOf(String studentId) =>
      [
        for (final p in all)
          if (p.studentId == studentId && p.active && !p.overAt(now)) p,
      ]..sort(
        (a, b) => (a.outAt == null) != (b.outAt == null)
            ? (a.outAt == null ? 1 : -1)
            : a.leaveAt.compareTo(b.leaveAt),
      );
  Outpass? activeOf(String studentId) => openOf(studentId).firstOrNull;

  /// The passes with this status, without those whose time has run out.
  List<Outpass> withStatus(PassStatus s) => [
    for (final p in all)
      if (p.status == s && !p.overAt(now)) p,
  ];
  List<Outpass> get late => [
    for (final p in all)
      if (p.status == PassStatus.out && p.lateAt(now)) p,
  ];

  /// The passes that wait for the warden's stamp, whoever leaves first on top:
  /// every signed one, and urgent ones even before the guardian has signed.
  List<Outpass> get toStamp => [
    for (final p in all)
      if ((p.status == PassStatus.consented ||
              p.status == PassStatus.requested && p.kind == PassKind.urgent) &&
          !p.overAt(now))
        p,
  ]..sort((a, b) => a.leaveAt.compareTo(b.leaveAt));

  /// Asks for a pass. The guardian hears of it, and for an urgent one the warden
  /// does too.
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
    _tellGuardian(p, 'asked to go out', '$reason. It needs your signature.');
    if (kind == PassKind.urgent) {
      final who = campus.people.byId(studentId);
      _tell(
        p,
        Cast.warden,
        'Urgent outpass for ${who.name}, room ${who.room}',
        '$reason. You may stamp it before a guardian signs.',
      );
    }
    commit();
    return p;
  }

  /// The guardian signs. The warden and the student hear of it.
  void consent(String id, {Handwriting? ink}) {
    final p = byId(id);
    if (p.status != PassStatus.requested) return;
    p
      ..status = PassStatus.consented
      ..consentAt = now
      ..ink = ink;
    final who = campus.people.byId(p.studentId);
    _tell(
      p,
      Cast.warden,
      'Outpass for ${who.name}, room ${who.room}',
      'Signed by a guardian. It needs your stamp.',
    );
    _tell(p, who.id, 'Your guardian signed the outpass', 'It is with the warden now.');
    commit();
  }

  /// The warden stamps the pass. The student and the guardian hear of it.
  void approve(String id, {StampMark? stamp}) {
    final p = byId(id);
    if (p.status != PassStatus.consented && p.status != PassStatus.requested) return;
    p
      ..status = PassStatus.approved
      ..approvedAt = now
      ..stamp = stamp;
    final who = campus.people.byId(p.studentId);
    _tell(p, who.id, 'Outpass approved', 'Show ${p.code} at ${University.mainGate}.');
    _tell(
      p,
      who.guardianId,
      'The warden approved ${who.first}’s outpass',
      'You will hear from us when ${who.first} leaves and returns.',
    );
    commit();
  }

  /// The guardian or the warden, given as [by], says no. The student hears why.
  /// When it was the warden, the guardian does too.
  void decline(String id, {required Role by, required String reason}) {
    final p = byId(id);
    // Somebody else may have been faster.
    if (p.status != PassStatus.requested && p.status != PassStatus.consented) return;
    p
      ..status = PassStatus.declined
      ..declinedBy = by
      ..declineReason = reason;
    final who = campus.people.byId(p.studentId);
    _tell(
      p,
      who.id,
      by == Role.guardian ? 'Your guardian said no this time' : 'The warden declined your outpass',
      reason,
    );
    // The guardian has signed it, or was still asked to.
    if (by != Role.guardian) {
      _tell(p, who.guardianId, 'The warden declined ${who.first}’s outpass', reason);
    }
    commit();
  }

  /// The student takes the pass back before leaving. The guardian hears of it,
  /// and the warden too if the pass had already got that far.
  void cancel(String id) {
    final p = byId(id);
    if (!p.active || p.outAt != null) return;
    final was = p.status, who = campus.people.byId(p.studentId);
    p.status = PassStatus.cancelled;
    _tellGuardian(
      p,
      'took the outpass back',
      '${p.reason}. ${was == PassStatus.requested ? 'It needs no signature any more.' : '${who.first} stays on campus.'}',
    );
    if (was != PassStatus.requested) {
      _tell(
        p,
        Cast.warden,
        '${who.name} took the outpass back',
        '${p.reason}. ${was == PassStatus.consented ? 'It needs no stamp any more.' : 'The gate no longer accepts it.'}',
      );
    }
    commit();
  }

  /// First punch: the student leaves through the gate. The guardian hears of it,
  /// and the warden too when it is earlier than the pass allows.
  void punchOut(String id) {
    final p = byId(id);
    if (p.status != PassStatus.approved) return;
    final early = p.earlyAt(now);
    p
      ..status = PassStatus.out
      ..outAt = now;
    campus.gate.log(personId: p.studentId, into: false, note: early ? '${p.code}, early' : p.code);
    _tellGuardian(
      p,
      'left campus',
      'Through ${University.mainGate} at ${Fmt.time(now)}. Due back ${Fmt.at(p.backBy, now)}.',
    );
    if (early) {
      _tell(
        p,
        Cast.warden,
        '${campus.people.byId(p.studentId).name} left early',
        'Out at ${Fmt.time(now)}. The pass starts ${Fmt.dayTimeIn(p.leaveAt, now)}.',
      );
    }
    commit();
  }

  /// Second punch: the student is back. The guardian hears of it, and the warden
  /// too when they are late.
  void punchIn(String id) {
    final p = byId(id);
    if (p.status != PassStatus.out) return;
    p
      ..status = PassStatus.returned
      ..inAt = now;
    campus.gate.log(personId: p.studentId, into: true, note: p.code);
    campus.hostel.setPresence(p.studentId, Presence.campus);
    final late = p.lateAt(now);
    final what = late ? 'is back, ${Fmt.span(now.difference(p.backBy))} late' : 'is back on campus';
    final where =
        'Through ${University.mainGate} at ${Fmt.time(now)}.${late ? ' Due ${Fmt.at(p.backBy, now)}.' : ''}';
    _tellGuardian(p, what, where);
    if (late) _tell(p, Cast.warden, '${campus.people.byId(p.studentId).name} $what', where);
    commit();
  }

  void _tellGuardian(Outpass p, String what, String more) {
    final who = campus.people.byId(p.studentId);
    _tell(p, who.guardianId, '${who.first} $what', more);
  }

  void _tell(Outpass p, String? personId, String title, String body) {
    if (personId != null) {
      campus.inbox.send(
        to: personId,
        glyph: InboxGlyph.pass,
        title: title,
        body: body,
        link: AppLink(LinkKind.outpass, p.id),
      );
    }
  }

  @override
  void seed() {
    final t = campus.clock.today;
    DateTime at(int day, int hour, [int minute = 0]) =>
        DateTime(t.year, t.month, t.day + day, hour, minute);
    final toSaturday = (DateTime.saturday - t.weekday + 6) % 7 + 1;
    // Whenever the example day begins, somebody is about to leave. After dark
    // they are on their way home rather than to the doctor.
    final dark = campus.clock.dark;
    final leaving = dark
        ? (kind: PassKind.home, reason: 'Night bus home', to: 'Nagpur', backBy: at(3, 19))
        : (
            kind: PassKind.outing,
            reason: 'Eye check-up',
            to: 'Vasan clinic, Station Road',
            backBy: now.add(const Duration(hours: 4)),
          );
    final next = dark
        ? (kind: PassKind.home, reason: 'A cousin’s wedding', to: 'Mysuru', backBy: at(2, 20))
        : (
            kind: PassKind.outing,
            reason: 'Books from the old market',
            to: 'Old Town, Vanagiri',
            backBy: now.add(const Duration(hours: 5)),
          );
    // Nobody goes out before breakfast: until ten they left the evening before.
    final out = now.hour < 10
        ? (
            kind: PassKind.home,
            reason: 'A night at an uncle’s',
            since: at(-1, 18, 20),
            backBy: at(0, now.hour < 6 ? 9 : 12),
          )
        : dark
        ? (kind: PassKind.home, reason: 'A night at an uncle’s', since: ago(170), backBy: at(1, 9))
        : (
            kind: PassKind.outing,
            reason: now.hour < 12 ? 'Breakfast with an uncle' : 'Lunch with an uncle',
            since: ago(170),
            backBy: now.add(const Duration(hours: 2)),
          );
    final late = switch (now.hour) {
      >= 22 || < 6 => (
        kind: PassKind.urgent,
        reason: 'Fetching a cousin from the night train',
        since: at(now.hour < 6 ? -1 : 0, 20, 40),
      ),
      < 12 => (kind: PassKind.home, reason: 'A night at home', since: at(-1, 18)),
      _ => (
        kind: PassKind.outing,
        reason: 'Movie with friends',
        since: at(0, now.hour < 15 ? 9 : now.hour - 6, 10),
      ),
    };
    all
      ..clear()
      ..addAll([
        Outpass(
          id: 'op-2',
          studentId: Cast.student,
          kind: PassKind.home,
          reason: 'Weekend at home',
          destination: 'Old Town, Vanagiri',
          leaveAt: at(toSaturday, 14),
          backBy: at(toSaturday + 1, 20),
          requestedAt: ago(40),
        ),
        Outpass(
          id: 'op-3',
          studentId: 's-26',
          kind: PassKind.outing,
          reason: 'Passport appointment',
          destination: 'Passport office, Civil Lines',
          leaveAt: at(1, 9, 30),
          backBy: at(1, 16),
          requestedAt: ago(240),
          consentAt: ago(120),
          status: PassStatus.consented,
        ),
        Outpass(
          id: 'op-4',
          studentId: 's-41',
          kind: PassKind.home,
          reason: 'Sister’s engagement',
          destination: 'Nashik',
          leaveAt: at(2, 8),
          backBy: at(4, 19),
          requestedAt: ago(540),
          consentAt: ago(50),
          status: PassStatus.consented,
        ),
        Outpass(
          id: 'op-5',
          studentId: 's-7',
          kind: leaving.kind,
          reason: leaving.reason,
          destination: leaving.to,
          leaveAt: now.subtract(const Duration(minutes: 10)),
          backBy: leaving.backBy,
          requestedAt: ago(1560),
          consentAt: ago(1500),
          approvedAt: ago(1200),
          status: PassStatus.approved,
        ),
        Outpass(
          id: 'op-6',
          studentId: 's-58',
          kind: next.kind,
          reason: next.reason,
          destination: next.to,
          leaveAt: now.add(const Duration(minutes: 35)),
          backBy: next.backBy,
          requestedAt: ago(1320),
          consentAt: ago(1260),
          approvedAt: ago(1140),
          status: PassStatus.approved,
        ),
        Outpass(
          id: 'op-7',
          studentId: 's-33',
          kind: out.kind,
          reason: out.reason,
          destination: 'Lake Road',
          leaveAt: out.since,
          backBy: out.backBy,
          requestedAt: at(-2, 19),
          consentAt: at(-2, 20, 10),
          approvedAt: at(-1, 9, 30),
          outAt: out.since,
          status: PassStatus.out,
        ),
        Outpass(
          id: 'op-8',
          studentId: 's-19',
          kind: late.kind,
          reason: late.reason,
          destination: 'City Centre',
          leaveAt: late.since,
          backBy: now.subtract(const Duration(minutes: 50)),
          requestedAt: at(-2, 17),
          consentAt: at(-2, 21, 5),
          approvedAt: at(-1, 9, 40),
          outAt: late.since,
          status: PassStatus.out,
        ),
        Outpass(
          id: 'op-1',
          studentId: Cast.student,
          kind: PassKind.outing,
          reason: 'Dentist',
          destination: 'Civil Lines',
          leaveAt: at(-9, 15),
          backBy: at(-9, 19),
          requestedAt: at(-10, 11),
          consentAt: at(-10, 12, 20),
          approvedAt: at(-10, 18, 5),
          outAt: at(-9, 15, 12),
          inAt: at(-9, 18, 31),
          status: PassStatus.returned,
        ),
        Outpass(
          id: 'op-0',
          studentId: Cast.student,
          kind: PassKind.home,
          reason: 'Long weekend at home',
          destination: 'Old Town, Vanagiri',
          leaveAt: at(-40, 14),
          backBy: at(-36, 20),
          requestedAt: at(-44, 10),
          consentAt: at(-44, 13),
          approvedAt: at(-43, 9, 40),
          outAt: at(-40, 14, 25),
          inAt: at(-36, 19, 2),
          status: PassStatus.returned,
        ),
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
              [
                for (final (x, y, w) in s) ...[_tenth(x), _tenth(y), _tenth(w)],
              ],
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
      ..addAll(
        listOf(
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
            stamp: switch (j['st']) {
              [final num x, final num y, final num turn] => (
                x: x.toDouble(),
                y: y.toDouble(),
                turn: turn.toDouble(),
              ),
              _ => null,
            },
            outAt: fromMs(j['o']),
            inAt: fromMs(j['i']),
            declinedBy: j['db'] == null ? null : enumOf(Role.values, j['db'], Role.warden),
            declineReason: j['dr'] as String?,
          ),
        ),
      );
    notifyListeners();
  }
}

double _tenth(double v) => (v * 10).roundToDouble() / 10;

Handwriting? _inkOf(List<Object?>? strokes) => strokes == null || strokes.isEmpty
    ? null
    : [
        for (final s in strokes.cast<List<Object?>>())
          [
            for (var i = 0; i + 2 < s.length; i += 3)
              (
                (s[i] as num).toDouble(),
                (s[i + 1] as num).toDouble(),
                (s[i + 2] as num).toDouble(),
              ),
          ],
      ];
