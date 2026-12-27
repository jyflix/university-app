import '../fmt.dart';
import 'inbox.dart';
import 'link.dart';
import 'people.dart';
import 'store.dart';

/// How far a [Job] has come. It is over when whoever asked for it has
/// confirmed that it works.
enum JobStatus { raised, assigned, started, done, confirmed }

/// What a repair is about.
enum JobKind {
  water('Water'),
  power('Power'),
  furniture('Furniture'),
  network('Wi-Fi'),
  cleaning('Cleaning'),
  other('Something else'),
  bus('Bus'),
  grounds('Outdoors');

  const JobKind(this.label);
  final String label;
}

/// A number of spare parts in words. The name of a part may have its size or
/// packing after a comma: `2 tap washers`, `1 box of bolts`, `3 network cables
/// of 5 m`.
String partCount(int n, String part) {
  final [name, ...more] = Fmt.inside(part).split(', ');
  if (more.firstOrNull == 'box') return '$n ${n == 1 ? 'box' : 'boxes'} of $name';
  return ['$n $name${n == 1 ? '' : 's'}', ...more].join(' of ');
}

/// A repair, from the first complaint until it works again.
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
    this.took = false,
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

  /// The place in words, for example `Kaveri 304`.
  final String place;

  /// The building on the campus map, the id of one of [University.places].
  final String placeId;
  final String raisedBy;
  final DateTime raisedAt;
  bool urgent;
  JobStatus status;
  String? assigneeId;

  /// Whether the technician picked the job themselves. False when it was given
  /// to them.
  bool took;
  DateTime? assignedAt;
  DateTime? startedAt;
  DateTime? doneAt;
  DateTime? confirmedAt;
  String? fixNote;

  /// The spare parts that went into it, and how many of each.
  final Map<String, int> used;

  /// One to five petals, from whoever asked for the repair. Null until then.
  int? rating;

  /// `Used 2 tap washers and 1 door hinge.` Empty when it took no parts.
  String get usedLine {
    final all = [
      for (final MapEntry(key: part, value: n) in used.entries)
        if (n > 0) partCount(n, part),
    ];
    return all.isEmpty ? '' : 'Used ${Fmt.list(all)}.';
  }

  /// What was done and what it took, as one text. Null when nobody wrote it down.
  String? get fixed {
    final all = [fixNote ?? '', usedLine].where((s) => s.isNotEmpty).join(' ');
    return all.isEmpty ? null : all;
  }

  bool get open => status != JobStatus.done && status != JobStatus.confirmed;

  /// Whether it was fixed once, but turned out to be still broken.
  bool get cameBack => open && fixNote != null;
}

/// Repairs all over campus, and the shelf with the spare parts.
///
/// Anybody can ask for a repair. The warden hears of it and gives it to
/// somebody, or a technician picks it. The technician mends it, and whoever
/// asked says whether it works. Each of them hears of the next step through the
/// inbox. A confirmed repair is also reported to [TransitStore], in case it was
/// a bus.
class JobStore extends CampusStore {
  @override
  String get key => 'jobs';

  final List<Job> all = [];

  /// The spare parts on the shelf, and how many there are of each.
  final Map<String, int> parts = {};

  Job byId(String id) => all.firstWhere((j) => j.id == id);
  List<Job> raisedBy(String personId) => [
    for (final j in all)
      if (j.raisedBy == personId) j,
  ];
  List<Job> assignedTo(String personId) => [
    for (final j in all)
      if (j.assigneeId == personId) j,
  ];
  List<Job> withStatus(JobStatus s) => [
    for (final j in all)
      if (j.status == s) j,
  ];
  List<Job> get openJobs => [
    for (final j in all)
      if (j.open) j,
  ];

  /// The title for a message: `Urgent: leaking tap`.
  static String _named(Job j) => j.urgent ? 'Urgent: ${Fmt.inside(j.title)}' : j.title;

  /// Asks for a repair. The warden hears of it.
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
    campus.inbox.sendRole(
      Role.warden,
      glyph: InboxGlyph.job,
      title: '${_named(j)}, $place',
      body: 'From ${campus.people.byId(by).name}.${detail.isEmpty ? '' : ' $detail'}',
      link: AppLink(LinkKind.job, j.id),
    );
    commit();
    return j;
  }

  /// Gives a job that nobody has begun to [personId], who hears about it. If
  /// somebody else had it before, they hear that it is off their list.
  void assign(String id, String personId, {bool? urgent}) {
    final j = byId(id), before = j.assigneeId;
    if (j.status != JobStatus.raised && j.status != JobStatus.assigned) return;
    if (before == personId && (urgent ?? j.urgent) == j.urgent) return;
    if (urgent != null) j.urgent = urgent;
    final link = AppLink(LinkKind.job, id);
    if (before != null && before != personId) {
      campus.inbox.send(
        to: before,
        glyph: InboxGlyph.job,
        title: '${j.title} is off your list',
        body: '${campus.people.byId(personId).first} has the card now.',
        link: link,
      );
    }
    campus.inbox.send(
      to: personId,
      glyph: InboxGlyph.job,
      title: _named(j),
      body: j.place,
      link: link,
    );
    _give(j, personId);
  }

  /// Lets [personId] pick a job that nobody has yet. The first one gets it.
  void take(String id, String personId) {
    final j = byId(id);
    if (j.status == JobStatus.raised) _give(j, personId, took: true);
  }

  void _give(Job j, String personId, {bool took = false}) {
    j
      ..status = JobStatus.assigned
      ..assigneeId = personId
      ..took = took
      ..assignedAt = now;
    commit();
  }

  void start(String id) {
    final j = byId(id);
    if (j.status != JobStatus.assigned) return;
    j
      ..status = JobStatus.started
      ..startedAt = now;
    commit();
  }

  /// Marks a job as done, takes the parts off the shelf and asks whoever raised
  /// it to try it. If it had to be done again, [note] and [used] are added to
  /// those of the first time.
  void finish(String id, {String note = '', Map<String, int> used = const {}}) {
    final j = byId(id);
    if (j.status != JobStatus.assigned && j.status != JobStatus.started) return;
    j
      ..status = JobStatus.done
      ..startedAt ??= now
      ..doneAt = now;
    j.fixNote = [j.fixNote ?? '', note].where((s) => s.isNotEmpty).join(' ');
    used.forEach((part, n) {
      parts[part] = ((parts[part] ?? 0) - n).clamp(0, 999);
      j.used[part] = (j.used[part] ?? 0) + n;
    });
    campus.inbox.send(
      to: j.raisedBy,
      glyph: InboxGlyph.job,
      title: 'Fixed: ${Fmt.inside(j.title)}',
      body: 'Tell us how it went.',
      link: AppLink(LinkKind.job, id),
    );
    commit();
  }

  /// Closes a job that works again, with a [rating] of one to five petals.
  /// Whoever fixed it hears of it.
  void confirm(String id, int rating) {
    final j = byId(id);
    if (j.status != JobStatus.done) return;
    j
      ..status = JobStatus.confirmed
      ..confirmedAt = now
      ..rating = rating;
    if (j.assigneeId != null) {
      campus.inbox.send(
        to: j.assigneeId!,
        glyph: InboxGlyph.job,
        title: 'It works again: ${Fmt.inside(j.title)}',
        body:
            '${campus.people.byId(j.raisedBy).first} gave it $rating ${rating == 1 ? 'petal' : 'petals'} out of 5.',
        link: AppLink(LinkKind.job, id),
      );
    }
    campus.transit.mended(id);
    commit();
  }

  /// Gives a job back to the same technician, because it is still broken.
  void reopen(String id) {
    final j = byId(id);
    if (j.status != JobStatus.done) return;
    j
      ..status = JobStatus.assigned
      ..assignedAt = now
      ..startedAt = null
      ..doneAt = null;
    if (j.assigneeId != null) {
      campus.inbox.send(
        to: j.assigneeId!,
        glyph: InboxGlyph.job,
        title: 'Still broken: ${Fmt.inside(j.title)}',
        body: '${campus.people.byId(j.raisedBy).first} tried it in ${j.place}.',
        link: AppLink(LinkKind.job, id),
      );
    }
    commit();
  }

  /// Puts [n] more of a spare part on the shelf.
  void restock(String part, int n) {
    parts[part] = (parts[part] ?? 0) + n;
    commit();
  }

  @override
  void seed() {
    all
      ..clear()
      ..addAll([
        Job(
          id: 'jb-1',
          kind: JobKind.water,
          title: 'Leaking tap',
          detail: 'Drips all night and the drain is slow.',
          place: 'Kaveri 304',
          raisedBy: 's-39',
          raisedAt: ago(70),
        ),
        Job(
          id: 'jb-2',
          kind: JobKind.network,
          title: 'No Wi-Fi in the corner room',
          detail: 'Signal drops every few minutes near the window.',
          place: 'Kaveri 508',
          raisedBy: 's-79',
          raisedAt: ago(200),
        ),
        Job(
          id: 'jb-3',
          kind: JobKind.power,
          title: 'Fan makes a grinding noise',
          detail: 'Worse at speed 4 and 5.',
          place: 'Kaveri 206',
          raisedBy: Cast.student,
          raisedAt: ago(1500),
          status: JobStatus.assigned,
          assigneeId: Cast.fixer,
          assignedAt: ago(1380),
        ),
        Job(
          id: 'jb-4',
          kind: JobKind.water,
          title: 'Water cooler not cooling',
          detail: 'Second floor, next to the stairs.',
          place: 'Banyan Block',
          placeId: 'banyan',
          raisedBy: Cast.teacher,
          raisedAt: ago(400),
          urgent: true,
          status: JobStatus.assigned,
          assigneeId: Cast.fixer,
          assignedAt: ago(390),
        ),
        Job(
          id: 'jb-5',
          kind: JobKind.power,
          title: 'Reading lamp out',
          detail: 'Desk 14 by the window.',
          place: 'Peepal Library',
          placeId: 'library',
          raisedBy: Cast.librarian,
          raisedAt: ago(600),
          status: JobStatus.started,
          assigneeId: Cast.fixer,
          assignedAt: ago(520),
          startedAt: ago(35),
        ),
        Job(
          id: 'jb-6',
          kind: JobKind.furniture,
          title: 'Broken bench',
          detail: 'One leg is loose near the serving counter.',
          place: 'Annapurna Canteen',
          placeId: 'canteen',
          raisedBy: Cast.cook,
          raisedAt: ago(2600),
          status: JobStatus.done,
          assigneeId: Cast.fixer,
          assignedAt: ago(2400),
          startedAt: ago(1500),
          doneAt: ago(1420),
          fixNote: 'New bolt and bracket.',
          used: {'Bolts, box': 1},
        ),
        Job(
          id: 'jb-7',
          kind: JobKind.water,
          title: 'Geyser not heating',
          detail: 'Third floor bathroom.',
          place: 'Kaveri 3rd floor',
          raisedBy: 's-44',
          raisedAt: ago(5200),
          status: JobStatus.confirmed,
          assigneeId: 'p-vinay',
          assignedAt: ago(4900),
          startedAt: ago(4300),
          doneAt: ago(4100),
          confirmedAt: ago(3900),
          fixNote: 'Replaced the element.',
          used: {'Geyser element': 1},
          rating: 5,
        ),
        Job(
          id: 'jb-8',
          kind: JobKind.cleaning,
          title: 'Pigeon nest above the stairs',
          detail: 'Moved with care, please.',
          place: 'Kaveri 5th floor',
          raisedBy: 's-71',
          raisedAt: ago(8800),
          status: JobStatus.confirmed,
          assigneeId: Cast.fixer,
          assignedAt: ago(8500),
          startedAt: ago(7600),
          doneAt: ago(7300),
          confirmedAt: ago(7200),
          fixNote: 'Nest moved to the neem tree.',
          rating: 4,
        ),
      ]);
    parts
      ..clear()
      ..addAll({
        'Tap washer': 24,
        'LED tube': 11,
        'Fan capacitor': 3,
        'Door hinge': 16,
        'Network cable, 5 m': 7,
        'Geyser element': 2,
        'Bolts, box': 9,
      });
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
          'tk': j.took,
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
      ..addAll(
        listOf(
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
            took: j['tk'] == true,
            assignedAt: fromMs(j['as']),
            startedAt: fromMs(j['st']),
            doneAt: fromMs(j['dn']),
            confirmedAt: fromMs(j['cf']),
            fixNote: j['n'] as String?,
            used: {...?(j['ps'] as Map?)?.cast<String, int>()},
            rating: j['r'] as int?,
          ),
        ),
      );
    notifyListeners();
  }
}
