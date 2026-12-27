import '../fmt.dart';
import 'inbox.dart';
import 'link.dart';
import 'people.dart';
import 'store.dart';
import 'university.dart';

/// How far a visit to the clinic is.
enum VisitStatus { booked, waiting, inRoom, done, cancelled }

/// A visit to Neem House, the clinic, from the booking to the doctor's note.
/// [token] is its number in the queue of that day.
class Visit {
  Visit({
    required this.id,
    required this.personId,
    required this.reason,
    required this.at,
    required this.token,
    this.status = VisitStatus.booked,
    this.note,
    this.medicines = const {},
    this.restDays = 0,
    this.temperature,
    this.seenAt,
  });
  final String id;
  final String personId;
  final String reason;
  DateTime at;
  final int token;
  VisitStatus status;
  String? note;

  /// Medicines they were given, and how to take each: `morning and night`.
  Map<String, String> medicines;
  int restDays;
  double? temperature;
  DateTime? seenAt;

  /// Whether it is neither done nor cancelled.
  bool get open =>
      status == VisitStatus.booked || status == VisitStatus.waiting || status == VisitStatus.inRoom;

  /// The first day after the rest.
  DateTime get restUntil => dayPlus(seenAt ?? at, restDays);
}

/// The clinic: visits, the queue in the waiting room, and the medicine shelf.
///
/// Everybody can book a visit. The doctor calls people in, writes the note and
/// restocks the shelf. A note with rest days excuses the student in the
/// registers ([Campus.attendance]), and the teacher and the warden hear about
/// it.
class HealthStore extends CampusStore {
  @override
  String get key => 'health';

  final List<Visit> visits = [];

  /// Strips or bottles left on the shelf, by the name of the medicine.
  final Map<String, int> shelf = {};
  static const lowStock = 10;

  Visit visit(String id) => visits.firstWhere((v) => v.id == id);
  List<Visit> of(String personId) => [
    for (final v in visits)
      if (v.personId == personId) v,
  ];
  List<Visit> withStatus(VisitStatus s) => [
    for (final v in visits)
      if (v.status == s) v,
  ]..sort((a, b) => a.token.compareTo(b.token));
  List<Visit> get queue => withStatus(VisitStatus.waiting);
  Visit? get inRoom => withStatus(VisitStatus.inRoom).firstOrNull;
  List<String> get runningLow => [
    for (final e in shelf.entries)
      if (e.value < lowStock) e.key,
  ];

  /// The note that tells somebody to rest on [day], if there is one.
  Visit? restNote(String personId, DateTime day) => visits
      .where(
        (v) =>
            v.personId == personId &&
            v.restDays > 0 &&
            !day.isBefore(dateOnly(v.seenAt ?? v.at)) &&
            day.isBefore(v.restUntil),
      )
      .firstOrNull;

  int get seenToday => visits
      .where((v) => v.status == VisitStatus.done && v.seenAt != null && sameDay(v.seenAt!, now))
      .length;

  /// The visit of [personId] that is still to come or going on, if there is one.
  Visit? openOf(String personId) =>
      visits.where((v) => v.personId == personId && v.open).firstOrNull;

  /// Adds a visit. With [here] they are in the waiting room already. [by] is the
  /// doctor when they took somebody in themselves: then the patient gets the
  /// message, and otherwise the doctor does.
  Visit book({
    required String personId,
    required String reason,
    required DateTime at,
    bool here = false,
    String? by,
  }) {
    final token =
        visits.where((v) => sameDay(v.at, at)).fold(0, (m, v) => v.token > m ? v.token : m) + 1;
    final v = Visit(
      id: campus.nextId('vt'),
      personId: personId,
      reason: reason,
      at: at,
      token: token,
      status: here ? VisitStatus.waiting : VisitStatus.booked,
    );
    visits.insert(0, v);
    if (by == null) {
      campus.inbox.sendRole(
        Role.health,
        glyph: InboxGlyph.health,
        title:
            '${campus.people.byId(personId).name} ${here ? 'is in the waiting room' : 'booked a visit'}',
        body: reason,
        link: AppLink(LinkKind.visit, v.id),
      );
    } else {
      campus.inbox.send(
        to: personId,
        glyph: InboxGlyph.health,
        title: 'You have token $token',
        body:
            '${campus.people.byId(by).styled} took you in at ${University.clinic}. Sit down on the bench until you are called.',
        link: AppLink(LinkKind.visit, v.id),
      );
    }
    commit();
    return v;
  }

  @override
  void turned(Duration by) {
    for (final v in [...queue, ?inRoom]) {
      v.at = v.at.add(by);
    }
    notifyListeners();
  }

  /// Cancels a visit, as long as the doctor has not called them in. When it was
  /// done [by] somebody else, the patient hears about it.
  void cancel(String id, {String? by}) {
    final v = visit(id);
    if (v.status != VisitStatus.booked && v.status != VisitStatus.waiting) return;
    v.status = VisitStatus.cancelled;
    if (by != null && by != v.personId) {
      campus.inbox.send(
        to: v.personId,
        glyph: InboxGlyph.health,
        title: 'Token ${v.token} is off the list',
        body:
            '${campus.people.byId(by).styled} cancelled the visit. You can book again at any time.',
        link: AppLink(LinkKind.visit, id),
      );
    }
    commit();
  }

  void arrive(String id) {
    final v = visit(id);
    if (v.status != VisitStatus.booked) return;
    v.status = VisitStatus.waiting;
    commit();
  }

  /// Calls the next person into the room, or the one whose visit is [id]. Returns
  /// null when the room is taken or nobody is waiting.
  Visit? callNext([String? id]) {
    if (inRoom != null) return null;
    final next = id == null ? queue.firstOrNull : queue.where((v) => v.id == id).firstOrNull;
    if (next == null) return null;
    next.status = VisitStatus.inRoom;
    campus.inbox.send(
      to: next.personId,
      glyph: InboxGlyph.health,
      title: 'It is your turn',
      body: 'Token ${next.token}. Neem House, room 1.',
      link: AppLink(LinkKind.visit, next.id),
    );
    commit();
    return next;
  }

  /// Ends a visit with the doctor's [note]. The medicines are taken from the
  /// shelf, and patient and guardian get the note. With [restDays] a student is
  /// excused from classes, and the teacher and the warden hear about it.
  void finish(
    String id, {
    required String note,
    Map<String, String> medicines = const {},
    int restDays = 0,
    double? temperature,
  }) {
    final v = visit(id);
    if (v.status == VisitStatus.done || v.status == VisitStatus.cancelled) return;
    v
      ..status = VisitStatus.done
      ..note = note
      ..medicines = medicines
      ..restDays = restDays
      ..temperature = temperature
      ..seenAt = now;
    for (final m in medicines.keys) {
      if (shelf.containsKey(m)) shelf[m] = (shelf[m]! - 1).clamp(0, 999);
    }
    final p = campus.people.byId(v.personId);
    final days = Fmt.plural(restDays, 'day'),
        advice = [note, if (restDays > 0) 'Rest for $days.'].join(' ');
    campus.inbox.send(
      to: v.personId,
      glyph: InboxGlyph.health,
      title: 'Your note from Neem House',
      body: advice,
      link: AppLink(LinkKind.visit, id),
    );
    if (p.guardianId != null) {
      campus.inbox.send(
        to: p.guardianId!,
        glyph: InboxGlyph.health,
        title: '${p.first} saw the doctor',
        body: advice,
        link: AppLink(LinkKind.visit, id),
      );
    }
    if (restDays > 0 && p.section != null) {
      campus.attendance.excuse(p.id);
      if (campus.timetable.teaches(Cast.teacher, p.section!)) {
        campus.inbox.send(
          to: Cast.teacher,
          glyph: InboxGlyph.health,
          title: '${p.name} rests for $days',
          body:
              'Excused in your register until ${Fmt.dayIn(v.restUntil, now)}. Signed by ${campus.people.persona(Role.health).styled}.',
          link: AppLink(LinkKind.visit, id),
        );
      }
    }
    if (restDays > 0 && p.room != null) {
      campus.inbox.send(
        to: Cast.warden,
        glyph: InboxGlyph.health,
        title: '${p.name} rests for $days',
        body: 'Room ${p.room}. Signed by ${campus.people.persona(Role.health).styled}.',
        link: AppLink(LinkKind.visit, id),
      );
    }
    commit();
  }

  void restock(String medicine, int n) {
    shelf[medicine] = (shelf[medicine] ?? 0) + n;
    commit();
  }

  @override
  void seed() {
    final t = campus.clock.today;
    // The clinic is open all night, so these times are not moved out of it.
    DateTime min(int ago) => now.subtract(Duration(minutes: ago));
    visits
      ..clear()
      ..addAll([
        Visit(
          id: 'vt-1',
          personId: 's-9',
          reason: 'Fever since last night',
          at: min(18),
          token: 7,
          status: VisitStatus.waiting,
        ),
        Visit(
          id: 'vt-2',
          personId: 's-16',
          reason: 'Sore throat, hard to swallow',
          at: min(11),
          token: 8,
          status: VisitStatus.waiting,
        ),
        Visit(id: 'vt-3', personId: 's-70', reason: 'Allergy, itchy eyes', at: soon(35), token: 9),
        Visit(
          id: 'vt-4',
          personId: 'p-anjali',
          reason: 'Blood pressure check',
          at: soon(70),
          token: 10,
        ),
        Visit(
          id: 'vt-5',
          personId: 's-31',
          reason: 'Stomach ache',
          at: min(75),
          token: 6,
          status: VisitStatus.done,
          note: 'Mild food upset. Plain food and water.',
          medicines: const {'ORS sachet': 'morning, noon and night'},
          seenAt: min(60),
        ),
        Visit(
          id: 'vt-6',
          personId: 's-17',
          reason: 'Headache',
          at: min(110),
          token: 5,
          status: VisitStatus.done,
          note: 'Lack of sleep. Rest and a glass of water every hour.',
          medicines: const {'Paracetamol 500': 'when needed'},
          restDays: 1,
          seenAt: min(98),
          temperature: 37.1,
        ),
        Visit(
          id: 'vt-7',
          personId: Cast.student,
          reason: 'Sore throat',
          at: DateTime(t.year, t.month, t.day - 21, 17),
          token: 4,
          status: VisitStatus.done,
          note: 'Viral. Warm water, no cold drinks for a week.',
          medicines: const {'Lozenges': 'morning, noon and night'},
          temperature: 37.6,
          seenAt: DateTime(t.year, t.month, t.day - 21, 17, 20),
        ),
      ]);
    shelf
      ..clear()
      ..addAll({
        'Paracetamol 500': 64,
        'Lozenges': 28,
        'ORS sachet': 42,
        'Cetirizine 10': 9,
        'Amoxicillin 250': 18,
        'Crepe bandage': 14,
        'Antiseptic, 100 ml': 6,
        'Ibuprofen 400': 22,
      });
    notifyListeners();
  }

  @override
  Json toJson() => {
    'shelf': shelf,
    'visits': [
      for (final v in visits)
        {
          'id': v.id,
          'who': v.personId,
          'r': v.reason,
          'at': toMs(v.at),
          't': v.token,
          's': v.status.name,
          'n': v.note,
          'm': v.medicines,
          'd': v.restDays,
          'c': v.temperature,
          'x': toMs(v.seenAt),
        },
    ],
  };

  @override
  void fromJson(Json json) {
    shelf
      ..clear()
      ..addAll((json['shelf'] as Map).cast<String, int>());
    visits
      ..clear()
      ..addAll(
        listOf(
          json['visits'],
          (j) => Visit(
            id: j['id'] as String,
            personId: j['who'] as String,
            reason: j['r'] as String,
            at: fromMs(j['at'])!,
            token: j['t'] as int,
            status: enumOf(VisitStatus.values, j['s'], VisitStatus.booked),
            note: j['n'] as String?,
            medicines: (j['m'] as Map).cast<String, String>(),
            restDays: j['d'] as int,
            temperature: (j['c'] as num?)?.toDouble(),
            seenAt: fromMs(j['x']),
          ),
        ),
      );
    notifyListeners();
  }
}
