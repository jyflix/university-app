import '../fmt.dart';
import 'inbox.dart';
import 'link.dart';
import 'people.dart';
import 'store.dart';
import 'university.dart';

/// One line in the gate book.
class GateEntry {
  GateEntry({required this.id, required this.name, required this.into, required this.at, this.personId, this.gate = University.mainGate, this.note = ''});
  final String id;
  final String? personId;
  final String name;

  /// True when they came in, false when they left.
  final bool into;
  final DateTime at;
  final String gate;
  final String note;
}

enum VisitorStatus { expected, inside, left, turnedAway }

class Visitor {
  Visitor({
    required this.id,
    required this.name,
    required this.phone,
    required this.purpose,
    required this.hostId,
    required this.expectedAt,
    this.vehicle,
    this.sent = false,
    this.status = VisitorStatus.expected,
    this.inAt,
    this.outAt,
  });
  final String id;
  final String name;
  final String phone;
  final String purpose;
  final String hostId;
  final DateTime expectedAt;
  final String? vehicle;

  /// Whether the guest has the pass on their own phone.
  bool sent;
  VisitorStatus status;
  DateTime? inAt;

  /// When they left, or were turned away.
  DateTime? outAt;

  String get code => 'VP-${1000 + stableHash(id) % 9000}';
}

class Parcel {
  Parcel({required this.id, required this.personId, required this.carrier, required this.at, this.collectedAt, this.note = ''});
  final String id;
  final String personId;
  final String carrier;
  final DateTime at;
  final String note;
  DateTime? collectedAt;

  /// Four digits the owner reads out at the gate.
  String get otp => '${1000 + stableHash('$id otp') % 9000}';
  bool get waiting => collectedAt == null;
}

class GateStore extends CampusStore {
  @override
  String get key => 'gate';

  final List<GateEntry> book = [];
  final List<Visitor> visitors = [];
  final List<Parcel> parcels = [];

  Visitor visitor(String id) => visitors.firstWhere((v) => v.id == id);
  Parcel parcel(String id) => parcels.firstWhere((p) => p.id == id);
  List<Visitor> visitorsWith(VisitorStatus s) => [for (final v in visitors) if (v.status == s) v];
  List<Visitor> visitorsOf(String hostId) => [for (final v in visitors) if (v.hostId == hostId) v];
  List<Parcel> parcelsFor(String personId) => [for (final p in parcels) if (p.personId == personId) p];
  List<Parcel> get waitingParcels => [for (final p in parcels) if (p.waiting) p];
  List<GateEntry> of(String personId) => [for (final e in book) if (e.personId == personId) e];

  int get inToday => book.where((e) => e.into && sameDay(e.at, now)).length;
  int get outToday => book.where((e) => !e.into && sameDay(e.at, now)).length;

  GateEntry log({String? personId, String? name, required bool into, String gate = University.mainGate, String note = ''}) {
    final e = GateEntry(
      id: campus.nextId('ge'),
      personId: personId,
      name: name ?? campus.people.byId(personId!).name,
      into: into,
      at: now,
      gate: gate,
      note: note,
    );
    book.insert(0, e);
    if (book.length > 160) book.removeLast();
    commit();
    return e;
  }

  /// Tells the gate to expect someone. [by] is whoever wrote the pass, when it
  /// was not the host.
  Visitor invite({required String name, required String phone, required String purpose, required String hostId, required DateTime expectedAt, String? vehicle, String? by}) {
    final v = Visitor(id: campus.nextId('vs'), name: name, phone: phone, purpose: purpose, hostId: hostId, expectedAt: expectedAt, vehicle: vehicle);
    visitors.insert(0, v);
    campus.inbox.sendRole(Role.security,
        glyph: InboxGlyph.visitor,
        title: '$name is expected',
        body: '$purpose. Host: ${campus.people.byId(hostId).styled}.',
        link: AppLink(LinkKind.visitor, v.id));
    if (by != null && by != hostId) {
      campus.inbox.send(
          to: hostId,
          glyph: InboxGlyph.visitor,
          title: '$name is coming to see you',
          body: '${Fmt.dayTime(expectedAt, now)}. The gate knows.',
          link: AppLink(LinkKind.visitor, v.id));
    }
    commit();
    return v;
  }

  void markSent(String visitorId) {
    visitor(visitorId).sent = true;
    commit();
  }

  /// Takes back a pass that was not used yet.
  void withdraw(String visitorId) {
    visitors.removeWhere((v) => v.id == visitorId && v.status == VisitorStatus.expected);
    commit();
  }

  void checkIn(String visitorId) {
    final v = visitor(visitorId)
      ..status = VisitorStatus.inside
      ..inAt = now;
    log(name: v.name, into: true, note: v.code);
    campus.inbox.send(
        to: v.hostId,
        glyph: InboxGlyph.visitor,
        title: '${v.name} is at the gate',
        body: 'Checked in at ${University.mainGate}.',
        link: AppLink(LinkKind.visitor, v.id));
    commit();
  }

  void checkOut(String visitorId) {
    final v = visitor(visitorId)
      ..status = VisitorStatus.left
      ..outAt = now;
    log(name: v.name, into: false, note: v.code);
    commit();
  }

  /// The bar stays down. [Visitor.outAt] is then when they were sent away.
  void turnAway(String visitorId) {
    final v = visitor(visitorId)
      ..status = VisitorStatus.turnedAway
      ..outAt = now;
    campus.inbox.send(
        to: v.hostId,
        glyph: InboxGlyph.visitor,
        title: '${v.name} was turned away',
        body: 'At ${University.mainGate}, ${Fmt.time(now)}. Call the gate if that was a mistake.',
        link: AppLink(LinkKind.visitor, v.id));
    commit();
  }

  Parcel receive({required String personId, required String carrier, String note = ''}) {
    final p = Parcel(id: campus.nextId('pc'), personId: personId, carrier: carrier, at: now, note: note);
    parcels.insert(0, p);
    campus.inbox.send(
        to: personId,
        glyph: InboxGlyph.parcel,
        title: 'A parcel is waiting at ${University.mainGate}',
        body: '$carrier. Show the code to collect it.',
        link: AppLink(LinkKind.parcel, p.id));
    commit();
    return p;
  }

  /// Hands a parcel over if the code matches.
  bool handOver(String parcelId, String otp) {
    final p = parcel(parcelId);
    if (otp.trim() != p.otp) return false;
    p.collectedAt = now;
    campus.inbox.send(
        to: p.personId, glyph: InboxGlyph.parcel, title: 'Parcel collected', body: '${p.carrier}, ${University.mainGate}.');
    commit();
    return true;
  }

  @override
  void seed() {
    DateTime ago(int m) => now.subtract(Duration(minutes: m));
    final t = campus.clock.today;
    book.clear();
    final people = campus.people.students;
    final d = Dice(73);
    var m = 2;
    for (var i = 0; i < 34; i++) {
      final p = people[d.next(people.length)];
      if (p.id == Cast.student) continue;
      book.add(GateEntry(id: 'ge-s$i', personId: p.id, name: p.name, into: d.chance(.56), at: ago(m), gate: d.chance(.3) ? University.sideGate : University.mainGate));
      m += 2 + d.next(11);
    }
    final dark = campus.clock.dark;
    visitors
      ..clear()
      ..addAll([
        Visitor(id: 'vs-1', name: 'Dr. Radhika Menon', phone: '98450 55590', purpose: dark ? 'Staying at the guest house' : 'Guest lecture on compilers', hostId: Cast.teacher, expectedAt: now.add(const Duration(minutes: 25)), vehicle: 'KA 03 MN 4471', sent: true),
        Visitor(id: 'vs-2', name: 'Suresh Kulkarni', phone: '98900 55512', purpose: dark ? 'Geyser on the third floor' : 'Water purifier service', hostId: Cast.warden, expectedAt: now.add(const Duration(minutes: 70))),
        Visitor(id: 'vs-3', name: 'Farida Khan', phone: '98110 55547', purpose: dark ? 'Bringing the exam papers' : 'Meeting the registrar', hostId: Cast.admin, expectedAt: now.add(const Duration(minutes: 140)), vehicle: 'DL 8C 2210', sent: true),
        Visitor(id: 'vs-4', name: 'Ajit Deshpande', phone: '98230 55571', purpose: dark ? 'Dinner with the family' : 'Campus tour with family', hostId: Cast.admissions, expectedAt: ago(80), status: VisitorStatus.inside, inAt: ago(74), vehicle: 'MH 12 QT 9034'),
        Visitor(id: 'vs-5', name: 'Rukhsar Bano', phone: '98390 55526', purpose: 'Vegetable delivery', hostId: Cast.cook, expectedAt: ago(260), status: VisitorStatus.left, inAt: ago(255), outAt: ago(218)),
      ]);
    parcels
      ..clear()
      ..addAll([
        Parcel(id: 'pc-1', personId: Cast.student, carrier: 'BlueDart', at: ago(12), note: 'Small box'),
        Parcel(id: 'pc-2', personId: 's-20', carrier: 'India Post', at: ago(130), note: 'Registered letter'),
        Parcel(id: 'pc-3', personId: Cast.teacher, carrier: 'Delhivery', at: ago(310), note: 'Books'),
        Parcel(id: 'pc-4', personId: 's-52', carrier: 'DTDC', at: DateTime(t.year, t.month, t.day - 1, 16, 20), note: 'Large box'),
        Parcel(id: 'pc-5', personId: Cast.student, carrier: 'India Post', at: DateTime(t.year, t.month, t.day - 6, 11, 5), collectedAt: DateTime(t.year, t.month, t.day - 6, 18, 40), note: 'Envelope'),
      ]);
    notifyListeners();
  }

  @override
  Json toJson() => {
        'book': [
          for (final e in book)
            {'id': e.id, 'who': e.personId, 'n': e.name, 'in': e.into, 'at': toMs(e.at), 'g': e.gate, 'note': e.note},
        ],
        'visitors': [
          for (final v in visitors)
            {'id': v.id, 'n': v.name, 'ph': v.phone, 'p': v.purpose, 'h': v.hostId, 'e': toMs(v.expectedAt), 'v': v.vehicle, 'q': v.sent, 's': v.status.name, 'i': toMs(v.inAt), 'o': toMs(v.outAt)},
        ],
        'parcels': [
          for (final p in parcels)
            {'id': p.id, 'who': p.personId, 'c': p.carrier, 'at': toMs(p.at), 'n': p.note, 'done': toMs(p.collectedAt)},
        ],
      };

  @override
  void fromJson(Json json) {
    book
      ..clear()
      ..addAll(listOf(
          json['book'],
          (j) => GateEntry(
              id: j['id'] as String,
              personId: j['who'] as String?,
              name: j['n'] as String,
              into: j['in'] as bool,
              at: fromMs(j['at'])!,
              gate: j['g'] as String,
              note: j['note'] as String)));
    visitors
      ..clear()
      ..addAll(listOf(
          json['visitors'],
          (j) => Visitor(
              id: j['id'] as String,
              name: j['n'] as String,
              phone: j['ph'] as String,
              purpose: j['p'] as String,
              hostId: j['h'] as String,
              expectedAt: fromMs(j['e'])!,
              vehicle: j['v'] as String?,
              sent: j['q'] == true,
              status: enumOf(VisitorStatus.values, j['s'], VisitorStatus.expected),
              inAt: fromMs(j['i']),
              outAt: fromMs(j['o']))));
    parcels
      ..clear()
      ..addAll(listOf(
          json['parcels'],
          (j) => Parcel(
              id: j['id'] as String,
              personId: j['who'] as String,
              carrier: j['c'] as String,
              at: fromMs(j['at'])!,
              note: j['n'] as String,
              collectedAt: fromMs(j['done']))));
    notifyListeners();
  }
}

enum AlertStatus { open, responding, resolved }

/// Someone held the SOS button.
class SosAlert {
  SosAlert({required this.id, required this.personId, required this.place, required this.at, this.what = 'Needs help', this.status = AlertStatus.open, this.responderId, this.resolvedAt});
  final String id;
  final String personId;
  final String place;
  final String what;
  final DateTime at;
  AlertStatus status;
  String? responderId;
  DateTime? resolvedAt;
}

/// A message that takes over every screen on campus until it is cleared.
class Emergency {
  Emergency({required this.message, required this.byId, required this.at, Set<String>? safe}) : safe = safe ?? {};
  final String message;
  final String byId;
  final DateTime at;
  final Set<String> safe;
}

class Checkpoint {
  Checkpoint(this.id, this.name, [this.taggedAt]);
  final String id;
  final String name;
  DateTime? taggedAt;
}

class Incident {
  Incident({required this.id, required this.title, required this.place, required this.detail, required this.at, required this.byId});
  final String id;
  final String title;
  final String place;
  final String detail;
  final DateTime at;
  final String byId;
}

class SafetyStore extends CampusStore {
  @override
  String get key => 'safety';

  final List<SosAlert> alerts = [];
  final List<Incident> incidents = [];
  final List<Checkpoint> patrol = [];
  Emergency? emergency;

  SosAlert alert(String id) => alerts.firstWhere((a) => a.id == id);
  List<SosAlert> get openAlerts => [for (final a in alerts) if (a.status != AlertStatus.resolved) a];
  int get patrolDone => patrol.where((c) => c.taggedAt != null).length;

  SosAlert raise({required String personId, required String place, String what = 'Needs help'}) {
    final a = SosAlert(id: campus.nextId('so'), personId: personId, place: place, what: what, at: now);
    alerts.insert(0, a);
    final who = campus.people.byId(personId);
    for (final role in [Role.security, Role.warden]) {
      campus.inbox.sendRole(role,
          glyph: InboxGlyph.alert, title: 'SOS from ${who.name}', body: '$place. $what.', link: AppLink(LinkKind.alert, a.id));
    }
    commit();
    return a;
  }

  void respond(String id, String guardId) {
    final a = alert(id)
      ..status = AlertStatus.responding
      ..responderId = guardId;
    campus.inbox.send(
        to: a.personId,
        glyph: InboxGlyph.alert,
        title: '${campus.people.byId(guardId).name} is on the way',
        body: 'Stay where you are if you can.',
        link: AppLink(LinkKind.alert, id));
    commit();
  }

  void resolve(String id) {
    alert(id)
      ..status = AlertStatus.resolved
      ..resolvedAt = now;
    commit();
  }

  void broadcast(String message, String byId) {
    emergency = Emergency(message: message, byId: byId, at: now);
    commit();
  }

  void markSafe(String personId) {
    emergency?.safe.add(personId);
    commit();
  }

  void standDown() {
    emergency = null;
    commit();
  }

  void tag(String checkpointId) {
    patrol.firstWhere((c) => c.id == checkpointId).taggedAt = now;
    commit();
  }

  void newPatrol() {
    for (final c in patrol) {
      c.taggedAt = null;
    }
    commit();
  }

  Incident report({required String title, required String place, required String detail, required String byId}) {
    final i = Incident(id: campus.nextId('ic'), title: title, place: place, detail: detail, at: now, byId: byId);
    incidents.insert(0, i);
    commit();
    return i;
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
    DateTime ago(int m) => now.subtract(Duration(minutes: m));
    emergency = null;
    alerts
      ..clear()
      ..add(SosAlert(id: 'so-1', personId: 's-61', place: 'Palash Grounds', what: 'Twisted ankle', at: ago(2900), status: AlertStatus.resolved, responderId: Cast.guard, resolvedAt: ago(2880)));
    incidents
      ..clear()
      ..addAll([
        Incident(id: 'ic-1', title: 'Street light out', place: 'Path behind the library', detail: 'Told facilities. Extra round until it is fixed.', at: ago(700), byId: Cast.guard),
        Incident(id: 'ic-2', title: 'Unlocked lab', place: 'Banyan Block, Lab 3', detail: 'Locked at 22:40 and told the lab assistant.', at: ago(2100), byId: 'p-babu'),
      ]);
    patrol
      ..clear()
      ..addAll(_route());
    patrol[0].taggedAt = ago(38);
    patrol[1].taggedAt = ago(29);
    notifyListeners();
  }

  @override
  Json toJson() => {
        'alerts': [
          for (final a in alerts)
            {'id': a.id, 'who': a.personId, 'p': a.place, 'w': a.what, 'at': toMs(a.at), 's': a.status.name, 'r': a.responderId, 'x': toMs(a.resolvedAt)},
        ],
        'incidents': [
          for (final i in incidents)
            {'id': i.id, 't': i.title, 'p': i.place, 'd': i.detail, 'at': toMs(i.at), 'by': i.byId},
        ],
        'patrol': {for (final c in patrol) c.id: toMs(c.taggedAt)},
        'em': emergency == null
            ? null
            : {'m': emergency!.message, 'by': emergency!.byId, 'at': toMs(emergency!.at), 'safe': emergency!.safe.toList()},
      };

  @override
  void fromJson(Json json) {
    alerts
      ..clear()
      ..addAll(listOf(
          json['alerts'],
          (j) => SosAlert(
              id: j['id'] as String,
              personId: j['who'] as String,
              place: j['p'] as String,
              what: j['w'] as String,
              at: fromMs(j['at'])!,
              status: enumOf(AlertStatus.values, j['s'], AlertStatus.open),
              responderId: j['r'] as String?,
              resolvedAt: fromMs(j['x']))));
    incidents
      ..clear()
      ..addAll(listOf(
          json['incidents'],
          (j) => Incident(
              id: j['id'] as String,
              title: j['t'] as String,
              place: j['p'] as String,
              detail: j['d'] as String,
              at: fromMs(j['at'])!,
              byId: j['by'] as String)));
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
            safe: (em['safe'] as List).cast<String>().toSet());
    notifyListeners();
  }
}
