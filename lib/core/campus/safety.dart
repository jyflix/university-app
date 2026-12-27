import '../fmt.dart';
import 'inbox.dart';
import 'link.dart';
import 'people.dart';
import 'store.dart';
import 'university.dart';

/// How far a call for help has come: nobody is on the way yet, somebody is, or
/// it is over.
enum AlertStatus { open, responding, resolved }

/// A call for help. Somebody held the SOS button.
class SosAlert {
  SosAlert({
    required this.id,
    required this.personId,
    required this.place,
    required this.at,
    this.what = 'Needs help',
    this.status = AlertStatus.open,
    this.responderId,
    this.resolvedAt,
  });
  final String id;
  final String personId;
  final String place;
  final String what;
  DateTime at;
  AlertStatus status;
  String? responderId;
  DateTime? resolvedAt;
}

/// A message that takes over every screen on campus until it is cleared.
class Emergency {
  Emergency({required this.message, required this.byId, required this.at, Set<String>? safe})
    : safe = safe ?? {};
  final String message;
  final String byId;
  DateTime at;
  final Set<String> safe;
}

/// A place the guard passes on the patrol round and tags on arrival.
/// [taggedAt] is null until they were there in this round.
class Checkpoint {
  Checkpoint(this.id, this.name);
  final String id;
  final String name;
  DateTime? taggedAt;
}

/// Something the guard wrote down: what happened, where and when.
class Incident {
  Incident({
    required this.id,
    required this.title,
    required this.place,
    required this.detail,
    required this.at,
    required this.byId,
    this.jobId,
  });
  final String id;
  final String title;
  final String place;
  final String detail;
  final DateTime at;
  final String byId;

  /// The repair that was asked for because of it.
  String? jobId;
}

/// Safety on campus: calls for help, emergencies that concern everybody, the
/// patrol of the guard and the book of incidents.
///
/// Anybody can call for help. The guard, the warden and the doctor hear it
/// through the inbox. An [emergency] is not sent to the inbox: every screen
/// shows it for as long as it is set. A repair that an incident needs is kept
/// in [JobStore].
class SafetyStore extends CampusStore {
  @override
  String get key => 'safety';

  final List<SosAlert> alerts = [];
  final List<Incident> incidents = [];
  final List<Checkpoint> patrol = [];

  /// When the last complete patrol round ended.
  DateTime? lastRound;
  Emergency? emergency;

  SosAlert alert(String id) => alerts.firstWhere((a) => a.id == id);
  List<SosAlert> get openAlerts => [
    for (final a in alerts)
      if (a.status != AlertStatus.resolved) a,
  ];
  int get patrolDone => patrol.where((c) => c.taggedAt != null).length;

  /// Who hears a call for help from [personId]: the guard, the warden and the
  /// doctor, without the caller if it is one of them.
  List<Person> helpersOf(String personId) => [
    for (final r in const [Role.security, Role.warden, Role.health])
      if (campus.people.persona(r) case final p when p.id != personId) p,
  ];

  void _tell(SosAlert a, Iterable<String> all, String title, String body) {
    for (final id in all) {
      campus.inbox.send(
        to: id,
        glyph: InboxGlyph.alert,
        title: title,
        body: body,
        link: AppLink(LinkKind.alert, a.id),
      );
    }
  }

  /// Calls for help. All of [helpersOf] hear it.
  SosAlert raise({required String personId, required String place, String what = 'Needs help'}) {
    final a = SosAlert(
      id: campus.nextId('so'),
      personId: personId,
      place: place,
      what: what,
      at: now,
    );
    alerts.insert(0, a);
    _tell(
      a,
      helpersOf(personId).map((p) => p.id),
      'SOS from ${campus.people.byId(personId).name}',
      '$place. $what.',
    );
    commit();
    return a;
  }

  /// Notes that [guardId], any one of the helpers, is on the way. The caller hears
  /// who is coming, and the other helpers hear that they need not go.
  void respond(String id, String guardId) {
    final a = alert(id);
    if (a.status != AlertStatus.open) return;
    a
      ..status = AlertStatus.responding
      ..responderId = guardId;
    final helper = campus.people.byId(guardId), who = campus.people.byId(a.personId);
    _tell(a, [a.personId], '${helper.name} is on the way', 'Stay where you are if you can.');
    _tell(
      a,
      [
        for (final p in helpersOf(a.personId))
          if (p.id != guardId) p.id,
      ],
      '${helper.first} is on the way to ${who.first}',
      '${a.place}. You need not go too.',
    );
    commit();
  }

  /// Closes a call for help. The helpers and the caller hear of it, except
  /// whoever closed it. The guardian of a student is told only now that there was
  /// a call.
  void resolve(String id, {required String by}) {
    final a = alert(id);
    if (a.status == AlertStatus.resolved) return;
    a
      ..status = AlertStatus.resolved
      ..resolvedAt = now;
    final who = campus.people.byId(a.personId),
        closer = campus.people.byId(by),
        helper = campus.people.find(a.responderId);
    _tell(
      a,
      [
        for (final p in helpersOf(who.id))
          if (p.id != by) p.id,
      ],
      '${who.first} is safe',
      '${by == who.id ? 'They closed the call themselves' : '${closer.first} closed the call'}. ${a.place}.',
    );
    if (by != who.id) {
      _tell(
        a,
        [who.id],
        '${closer.first} closed your call for help',
        'Hold the button again when you need someone.',
      );
    }
    if (who.guardianId case final family?) {
      _tell(
        a,
        [family],
        '${who.first} is safe',
        'They called for help ${Fmt.at(a.at, now)}, at ${a.place}.${helper == null ? '' : ' ${helper.first} went there.'}',
      );
    }
    commit();
  }

  @override
  void turned(Duration by) {
    for (final a in openAlerts) {
      a.at = a.at.add(by);
    }
    if (emergency case final e?) e.at = e.at.add(by);
    notifyListeners();
  }

  /// Declares an [emergency]. Its message covers every screen until [standDown].
  void broadcast(String message, String byId) {
    emergency = Emergency(message: message, byId: byId, at: now);
    commit();
  }

  /// Notes that somebody is safe in the current [emergency].
  void markSafe(String personId) {
    emergency?.safe.add(personId);
    commit();
  }

  /// Ends the [emergency].
  void standDown() {
    emergency = null;
    commit();
  }

  /// Notes that the guard is at a checkpoint. Only the first time in a round
  /// counts.
  void tag(String checkpointId) {
    final c = patrol.firstWhere((c) => c.id == checkpointId);
    if (c.taggedAt != null) return;
    c.taggedAt = now;
    commit();
  }

  /// Whether the guard left out [c]: a later checkpoint is tagged and it is not.
  bool missed(Checkpoint c) =>
      c.taggedAt == null && patrol.skip(patrol.indexOf(c)).any((later) => later.taggedAt != null);

  /// Starts a new round with no checkpoint tagged.
  void newPatrol() {
    if (patrol.every((c) => c.taggedAt != null)) {
      lastRound = [for (final c in patrol) c.taggedAt!].reduce((a, b) => a.isAfter(b) ? a : b);
    }
    for (final c in patrol) {
      c.taggedAt = null;
    }
    commit();
  }

  /// Writes an incident into the book. The warden hears of it when it happened in
  /// the hostel.
  Incident report({
    required String title,
    required String place,
    required String detail,
    required String byId,
  }) {
    final i = Incident(
      id: campus.nextId('ic'),
      title: title,
      place: place,
      detail: detail,
      at: now,
      byId: byId,
    );
    incidents.insert(0, i);
    // What happens in the hostel concerns the warden.
    if (place == University.place('kaveri').name) {
      campus.inbox.sendRole(
        Role.warden,
        glyph: InboxGlyph.alert,
        title: '$title, $place',
        body: detail.isEmpty ? '${campus.people.byId(byId).first} wrote it down.' : detail,
      );
    }
    commit();
    return i;
  }

  /// Notes which repair was asked for because of an incident.
  void mend(String id, String jobId) {
    incidents.firstWhere((i) => i.id == id).jobId = jobId;
    commit();
  }

  static List<Checkpoint> _route() => [
    Checkpoint('gate', 'Banyan Gate'),
    Checkpoint('hall', 'Ashoka Auditorium'),
    Checkpoint('banyan', 'Banyan Block'),
    Checkpoint('kaveri', 'Kaveri House'),
    Checkpoint('ground', 'Palash Grounds'),
    Checkpoint('library', 'Peepal Library'),
    Checkpoint('bus', 'Bus Bay'),
  ];

  @override
  void seed() {
    final t = campus.clock.today;
    emergency = null;
    lastRound = null;
    alerts
      ..clear()
      ..add(
        SosAlert(
          id: 'so-1',
          personId: 's-61',
          place: 'Palash Grounds',
          what: 'Twisted ankle',
          at: ago(2900),
          status: AlertStatus.resolved,
          responderId: Cast.guard,
          resolvedAt: ago(2880),
        ),
      );
    incidents
      ..clear()
      ..addAll([
        Incident(
          id: 'ic-1',
          title: 'Street light out',
          place: 'Path behind the library',
          detail: 'Extra round with the torch until it works again.',
          at: ago(700),
          byId: Cast.guard,
        ),
        Incident(
          id: 'ic-2',
          title: 'Unlocked lab',
          place: 'Banyan Block, Lab 3',
          detail: 'Locked at 10:40 pm and told the lab assistant.',
          at: DateTime(t.year, t.month, t.day - 2, 22, 45),
          byId: 'p-babu',
        ),
      ]);
    patrol
      ..clear()
      ..addAll(_route());
    // Unlike the rest of the example day, the patrol goes on at night.
    patrol[0].taggedAt = now.subtract(const Duration(minutes: 38));
    patrol[1].taggedAt = now.subtract(const Duration(minutes: 29));
    notifyListeners();
  }

  @override
  Json toJson() => {
    'alerts': [
      for (final a in alerts)
        {
          'id': a.id,
          'who': a.personId,
          'p': a.place,
          'w': a.what,
          'at': toMs(a.at),
          's': a.status.name,
          'r': a.responderId,
          'x': toMs(a.resolvedAt),
        },
    ],
    'incidents': [
      for (final i in incidents)
        {
          'id': i.id,
          't': i.title,
          'p': i.place,
          'd': i.detail,
          'at': toMs(i.at),
          'by': i.byId,
          'j': i.jobId,
        },
    ],
    'patrol': {for (final c in patrol) c.id: toMs(c.taggedAt)},
    'last': toMs(lastRound),
    'em': emergency == null
        ? null
        : {
            'm': emergency!.message,
            'by': emergency!.byId,
            'at': toMs(emergency!.at),
            'safe': emergency!.safe.toList(),
          },
  };

  @override
  void fromJson(Json json) {
    alerts
      ..clear()
      ..addAll(
        listOf(
          json['alerts'],
          (j) => SosAlert(
            id: j['id'] as String,
            personId: j['who'] as String,
            place: j['p'] as String,
            what: j['w'] as String,
            at: fromMs(j['at'])!,
            status: enumOf(AlertStatus.values, j['s'], AlertStatus.open),
            responderId: j['r'] as String?,
            resolvedAt: fromMs(j['x']),
          ),
        ),
      );
    incidents
      ..clear()
      ..addAll(
        listOf(
          json['incidents'],
          (j) => Incident(
            id: j['id'] as String,
            title: j['t'] as String,
            place: j['p'] as String,
            detail: j['d'] as String,
            at: fromMs(j['at'])!,
            byId: j['by'] as String,
            jobId: j['j'] as String?,
          ),
        ),
      );
    lastRound = fromMs(json['last']);
    patrol
      ..clear()
      ..addAll(_route());
    final tags = json['patrol'] as Map;
    for (final c in patrol) {
      c.taggedAt = fromMs(tags[c.id]);
    }
    final em = json['em'] as Map?;
    emergency = em == null
        ? null
        : Emergency(
            message: em['m'] as String,
            byId: em['by'] as String,
            at: fromMs(em['at'])!,
            safe: (em['safe'] as List).cast<String>().toSet(),
          );
    notifyListeners();
  }
}
