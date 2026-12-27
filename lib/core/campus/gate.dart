import '../fmt.dart';
import 'inbox.dart';
import 'link.dart';
import 'outpass.dart';
import 'people.dart';
import 'store.dart';
import 'university.dart';

/// One line in the gate book: somebody came in or went out.
class GateEntry {
  GateEntry({
    required this.id,
    required this.name,
    required this.into,
    required this.at,
    this.personId,
    this.gate = University.mainGate,
    this.note = '',
  });
  final String id;
  final String? personId;
  final String name;

  /// True when they came in, false when they left.
  final bool into;
  final DateTime at;
  final String gate;
  final String note;
}

/// How far a visit has come, from the pass to the way home.
enum VisitorStatus { expected, inside, left, turnedAway }

/// A guest of somebody on campus, with the visitor pass that was written for
/// them. The host is the person they come to see.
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
    this.asked = false,
    this.welcome,
    this.status = VisitorStatus.expected,
    this.inAt,
    this.outAt,
    this._known,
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

  /// Whether they came without a pass, so that the gate had to ask the host.
  final bool asked;

  /// What the host answered when the gate [asked]. Null until then.
  bool? welcome;
  VisitorStatus status;
  DateTime? inAt;

  /// When they left, or were turned away.
  DateTime? outAt;

  /// Their real face when they are in the directory, a guardian for example.
  final Face? _known;

  /// The number on the pass.
  String get code => 'VP-${1000 + stableHash(id) % 9000}';

  /// The name for a small tag: `Meera`, but `Dr. Menon`.
  String get short {
    final parts = name.split(' ');
    return parts.first.endsWith('.') && parts.length > 1
        ? '${parts.first} ${parts.last}'
        : parts.first;
  }

  /// The face the gate and the host see. A stranger gets a drawn one that stays
  /// the same. Hair and beard follow the first name if the campus knows it.
  Face get face => _known ?? _drawn;
  late final Face _drawn = () {
    final d = Dice(stableHash(id) + 5);
    final first = name.replaceFirst(RegExp(r'^\w+\.\s*'), '').split(' ').first;
    final long = RegExp(r'(a|i|ee|en|ar)$').hasMatch(first.toLowerCase());
    final older = d.chance(.4);
    return Face(
      skin: d.next(5),
      hair: long
          ? d.pick(const [Hair.bun, Hair.bob, Hair.long, Hair.braid])
          : d.pick(const [Hair.side, Hair.crop, Hair.bald]),
      hairTone: older ? 2 : 0,
      wear: d.next(8),
      glasses: d.chance(.45),
      beard: !long && d.chance(.5),
      bindi: long && d.chance(.4),
    );
  }();
}

/// A parcel that a carrier left at the gate for somebody on campus. It waits
/// there until its owner reads out the [otp].
class Parcel {
  Parcel({
    required this.id,
    required this.personId,
    required this.carrier,
    required this.at,
    this.collectedAt,
    this.note = '',
  });
  final String id;
  final String personId;
  final String carrier;
  final DateTime at;
  final String note;
  DateTime? collectedAt;

  /// The number on its tag.
  String get code => 'PC-${10000 + stableHash(id) % 90000}';

  /// The four digits the owner reads out at the gate to get it.
  String get otp => '${1000 + stableHash('$id otp') % 9000}';
  bool get waiting => collectedAt == null;
}

/// The gate: the book of everybody who comes and goes, the visitors and the
/// parcels.
///
/// The guard works here. Everybody else can invite guests and collect parcels.
/// Outpasses are kept in [OutpassStore], which writes into this [book] when the
/// gate punches one. What happens to a visitor or a parcel is told through the
/// inbox, to the host, the owner or the guard. When somebody the warden was
/// missing comes in, [HostelStore] learns of it.
class GateStore extends CampusStore {
  @override
  String get key => 'gate';

  final List<GateEntry> book = [];
  final List<Visitor> visitors = [];
  final List<Parcel> parcels = [];

  Visitor visitor(String id) => visitors.firstWhere((v) => v.id == id);
  Face? _faceOf(String name) => campus.people.all.where((p) => p.name == name).firstOrNull?.face;
  Parcel parcel(String id) => parcels.firstWhere((p) => p.id == id);
  List<Visitor> visitorsWith(VisitorStatus s) => [
    for (final v in visitors)
      if (v.status == s) v,
  ];
  List<Visitor> visitorsOf(String hostId) => [
    for (final v in visitors)
      if (v.hostId == hostId) v,
  ];
  List<Parcel> parcelsFor(String personId) => [
    for (final p in parcels)
      if (p.personId == personId) p,
  ];
  List<Parcel> get waitingParcels => [
    for (final p in parcels)
      if (p.waiting) p,
  ];
  List<GateEntry> of(String personId) => [
    for (final e in book)
      if (e.personId == personId) e,
  ];

  int get inToday => book.where((e) => e.into && sameDay(e.at, now)).length;
  int get outToday => book.where((e) => !e.into && sameDay(e.at, now)).length;

  /// Writes a line into the [book]: [into] is true for coming in. Give either
  /// the [personId] of somebody in the directory or the [name] of a guest. The
  /// book keeps the newest 400 lines. A resident the warden was missing counts as
  /// found.
  GateEntry log({
    String? personId,
    String? name,
    required bool into,
    String gate = University.mainGate,
    String note = '',
  }) {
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
    if (book.length > 400) book.removeLast();
    if (into && personId != null) campus.hostel.found(personId);
    commit();
    return e;
  }

  void _tell(String personId, Visitor v, String title, String body) => campus.inbox.send(
    to: personId,
    glyph: InboxGlyph.visitor,
    title: title,
    body: body,
    link: AppLink(LinkKind.visitor, v.id),
  );

  /// Writes a visitor pass and tells the gate to expect somebody. [by] is whoever
  /// wrote it, if that was not the host. When the guard writes one, the visitor
  /// is standing at the gate already, and the host is asked about them.
  Visitor invite({
    required String name,
    required String phone,
    required String purpose,
    required String hostId,
    required DateTime expectedAt,
    String? vehicle,
    String? by,
  }) {
    final asked = by == Cast.guard && by != hostId;
    final v = Visitor(
      id: campus.nextId('vs'),
      name: name,
      phone: phone,
      purpose: purpose,
      hostId: hostId,
      expectedAt: expectedAt,
      vehicle: vehicle,
      // Whoever writes a pass for themselves has it already.
      sent: by != null && campus.people.byId(by).name == name,
      asked: asked,
      known: _faceOf(name),
    );
    visitors.insert(0, v);
    if (by != Cast.guard) {
      _tell(
        Cast.guard,
        v,
        '$name is expected',
        '$purpose. Host: ${campus.people.byId(hostId).styled}.',
      );
    }
    if (asked) {
      _tell(hostId, v, '$name is at the gate', '$purpose. Do you expect them?');
    } else if (by != null && by != hostId) {
      _tell(
        hostId,
        v,
        '$name is coming to see you',
        '${Fmt.dayTime(expectedAt, now)}. The gate knows.',
      );
    }
    commit();
    return v;
  }

  /// The host says whether somebody who came without a pass may come in.
  void answer(String visitorId, {required bool welcome}) {
    final v = visitor(visitorId);
    if (!v.asked || v.welcome != null || v.status != VisitorStatus.expected) return;
    v.welcome = welcome;
    final host = campus.people.byId(v.hostId).first;
    _tell(
      Cast.guard,
      v,
      welcome ? '$host expects ${v.name}' : '$host does not expect ${v.name}',
      welcome ? 'Let them in.' : 'Turn them away.',
    );
    commit();
  }

  /// Notes that the host has sent the pass to the guest.
  void markSent(String visitorId) {
    visitor(visitorId).sent = true;
    commit();
  }

  /// Takes back a pass that was not used yet. The gate hears it, and so does
  /// the host when it was the guest who called off.
  void withdraw(String visitorId, {required String by}) {
    final v = visitors
        .where((v) => v.id == visitorId && v.status == VisitorStatus.expected)
        .firstOrNull;
    if (v == null) return;
    visitors.remove(v);
    // The pass is gone, so the news about it leads to the other guests.
    final link = AppLink(LinkKind.visitor, v.id);
    for (final to in {Cast.guard, if (by != v.hostId) v.hostId}) {
      campus.inbox.markSeen(to, link);
      campus.inbox.send(
        to: to,
        glyph: InboxGlyph.visitor,
        title: '${v.name} is not coming',
        body: '${campus.people.byId(by).name} took the pass back.',
        link: const AppLink(LinkKind.visitor),
      );
    }
    commit();
  }

  /// Lets an expected visitor in. It goes into the book, and the host hears it.
  void checkIn(String visitorId) {
    final v = visitor(visitorId);
    if (v.status != VisitorStatus.expected) return;
    v
      ..status = VisitorStatus.inside
      ..inAt = now;
    log(name: v.name, into: true, note: v.code);
    _tell(v.hostId, v, '${v.name} is inside', 'Came in at ${University.mainGate}.');
    commit();
  }

  /// Lets a visitor out again. It goes into the book, and the host hears it.
  void checkOut(String visitorId) {
    final v = visitor(visitorId);
    if (v.status != VisitorStatus.inside) return;
    v
      ..status = VisitorStatus.left
      ..outAt = now;
    log(name: v.name, into: false, note: v.code);
    _tell(v.hostId, v, '${v.name} went home', 'Left at ${University.mainGate}.');
    commit();
  }

  /// Sends an expected visitor away and tells the host. [Visitor.outAt] is then
  /// the time they were sent away.
  void turnAway(String visitorId) {
    final v = visitor(visitorId);
    if (v.status != VisitorStatus.expected) return;
    v
      ..status = VisitorStatus.turnedAway
      ..outAt = now;
    _tell(
      v.hostId,
      v,
      '${v.name} was turned away',
      'At ${University.mainGate}, ${Fmt.time(now)}. ${v.welcome == false ? 'You did not expect them.' : 'Call the gate if that was a mistake.'}',
    );
    commit();
  }

  /// Takes in a parcel for [personId], who hears that it is waiting.
  Parcel receive({required String personId, required String carrier, String note = ''}) {
    final p = Parcel(
      id: campus.nextId('pc'),
      personId: personId,
      carrier: carrier,
      at: now,
      note: note,
    );
    parcels.insert(0, p);
    campus.inbox.send(
      to: personId,
      glyph: InboxGlyph.parcel,
      title: 'A parcel is waiting at ${University.mainGate}',
      body: '$carrier. Read out the code to collect it.',
      link: AppLink(LinkKind.parcel, p.id),
    );
    commit();
    return p;
  }

  /// Hands a parcel over if [otp] is its code. Returns whether it was.
  bool handOver(String parcelId, String otp) {
    final p = parcel(parcelId);
    if (otp.trim() != p.otp) return false;
    if (!p.waiting) return true;
    p.collectedAt = now;
    campus.inbox.send(
      to: p.personId,
      glyph: InboxGlyph.parcel,
      title: 'Parcel collected',
      body: '${p.carrier}, ${University.mainGate}.',
      link: AppLink(LinkKind.parcel, p.id),
    );
    commit();
    return true;
  }

  @override
  void seed() {
    final t = campus.clock.today;
    book.clear();
    final people = campus.people.commuters;
    final d = Dice(73);
    var m = 2;
    // Written from the newest line backwards. Nobody comes in twice without
    // having left in between.
    for (var i = 0; i < 34; i++) {
      final p = people[d.next(people.length)];
      final into = d.chance(.56), after = of(p.id).lastOrNull;
      book.add(
        GateEntry(
          id: 'ge-s$i',
          personId: p.id,
          name: p.name,
          into: after == null ? into : !after.into,
          at: ago(m),
          gate: d.chance(.3) ? University.sideGate : University.mainGate,
        ),
      );
      m += 2 + d.next(11);
    }
    for (final p in campus.outpass.withStatus(PassStatus.out)) {
      book.add(
        GateEntry(
          id: 'ge-${p.id}',
          personId: p.studentId,
          name: campus.people.byId(p.studentId).name,
          into: false,
          at: p.outAt!,
          note: p.code,
        ),
      );
    }
    book.sort((a, b) => b.at.compareTo(a.at));
    final plumber = soon(70), papers = soon(140);
    bool evening(DateTime d) => d.hour >= 17;
    // A time in the early morning, before the kitchen opens. Before seven it
    // is that of the day before.
    DateTime early(int hour, int minute) =>
        DateTime(t.year, t.month, t.day - (now.hour < 7 ? 1 : 0), hour, minute);
    final (stay, came) = switch (now.hour) {
      >= 9 && < 19 => ('Campus tour with family', ago(74)),
      >= 19 && < 22 => ('Dinner with the family', ago(74)),
      final h => (
        'A night at the guest house',
        DateTime(t.year, t.month, t.day - (h < 9 ? 1 : 0), 18, 40),
      ),
    };
    visitors
      ..clear()
      ..addAll([
        Visitor(
          id: 'vs-1',
          name: 'Dr. Radhika Menon',
          phone: '12450 55590',
          purpose: campus.clock.dark
              ? 'Staying at the guest house'
              : (now.hour < 9 ? 'Breakfast before her lecture' : 'Guest lecture on compilers'),
          hostId: Cast.teacher,
          expectedAt: now.add(const Duration(minutes: 25)),
          vehicle: 'KA 03 MN 4471',
          sent: true,
        ),
        Visitor(
          id: 'vs-2',
          name: 'Suresh Kulkarni',
          phone: '12900 55512',
          purpose: evening(plumber) ? 'Geyser on the third floor' : 'Water purifier service',
          hostId: Cast.warden,
          expectedAt: plumber,
        ),
        Visitor(
          id: 'vs-3',
          name: 'Smita Khanna',
          phone: '12110 55547',
          purpose: evening(papers) ? 'Bringing the exam papers' : 'Meeting the registrar',
          hostId: Cast.admin,
          expectedAt: papers,
          vehicle: 'DL 8C 2210',
          sent: true,
        ),
        Visitor(
          id: 'vs-4',
          name: 'Ajit Deshpande',
          phone: '12230 55571',
          purpose: stay,
          hostId: Cast.admissions,
          expectedAt: came.subtract(const Duration(minutes: 6)),
          status: VisitorStatus.inside,
          inAt: came,
          vehicle: 'MH 12 QT 9034',
        ),
        Visitor(
          id: 'vs-5',
          name: 'Shobha Bane',
          phone: '12390 55526',
          purpose: 'Vegetable delivery',
          hostId: Cast.cook,
          expectedAt: early(5, 30),
          status: VisitorStatus.left,
          inAt: early(5, 34),
          outAt: early(6, 5),
        ),
      ]);
    parcels
      ..clear()
      ..addAll([
        Parcel(
          id: 'pc-1',
          personId: Cast.student,
          carrier: 'Hoopoe',
          at: ago(12),
          note: 'Small box',
        ),
        Parcel(
          id: 'pc-2',
          personId: 's-20',
          carrier: 'Town Post',
          at: ago(130),
          note: 'Registered letter',
        ),
        Parcel(
          id: 'pc-3',
          personId: Cast.teacher,
          carrier: 'Paperkite',
          at: ago(310, from: 8, to: 18),
          note: 'Books',
        ),
        Parcel(
          id: 'pc-4',
          personId: 's-52',
          carrier: 'Redstart',
          at: DateTime(t.year, t.month, t.day - 1, 16, 20),
          note: 'Large box',
        ),
        Parcel(
          id: 'pc-5',
          personId: Cast.student,
          carrier: 'Town Post',
          at: DateTime(t.year, t.month, t.day - 6, 11, 5),
          collectedAt: DateTime(t.year, t.month, t.day - 6, 18, 40),
          note: 'Envelope',
        ),
      ]);
    notifyListeners();
  }

  @override
  Json toJson() => {
    'book': [
      for (final e in book)
        {
          'id': e.id,
          'who': e.personId,
          'n': e.name,
          'in': e.into,
          'at': toMs(e.at),
          'g': e.gate,
          'note': e.note,
        },
    ],
    'visitors': [
      for (final v in visitors)
        {
          'id': v.id,
          'n': v.name,
          'ph': v.phone,
          'p': v.purpose,
          'h': v.hostId,
          'e': toMs(v.expectedAt),
          'v': v.vehicle,
          'q': v.sent,
          'ask': v.asked,
          'w': v.welcome,
          's': v.status.name,
          'i': toMs(v.inAt),
          'o': toMs(v.outAt),
        },
    ],
    'parcels': [
      for (final p in parcels)
        {
          'id': p.id,
          'who': p.personId,
          'c': p.carrier,
          'at': toMs(p.at),
          'n': p.note,
          'done': toMs(p.collectedAt),
        },
    ],
  };

  @override
  void fromJson(Json json) {
    book
      ..clear()
      ..addAll(
        listOf(
          json['book'],
          (j) => GateEntry(
            id: j['id'] as String,
            personId: j['who'] as String?,
            name: j['n'] as String,
            into: j['in'] as bool,
            at: fromMs(j['at'])!,
            gate: j['g'] as String,
            note: j['note'] as String,
          ),
        ),
      );
    visitors
      ..clear()
      ..addAll(
        listOf(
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
            asked: j['ask'] == true,
            welcome: j['w'] as bool?,
            status: enumOf(VisitorStatus.values, j['s'], VisitorStatus.expected),
            inAt: fromMs(j['i']),
            outAt: fromMs(j['o']),
            known: _faceOf(j['n'] as String),
          ),
        ),
      );
    parcels
      ..clear()
      ..addAll(
        listOf(
          json['parcels'],
          (j) => Parcel(
            id: j['id'] as String,
            personId: j['who'] as String,
            carrier: j['c'] as String,
            at: fromMs(j['at'])!,
            note: j['n'] as String,
            collectedAt: fromMs(j['done']),
          ),
        ),
      );
    notifyListeners();
  }
}
