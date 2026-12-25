import '../fmt.dart';
import 'finance.dart';
import 'inbox.dart';
import 'link.dart';
import 'people.dart';
import 'store.dart';
import 'university.dart';

/// Applicants grow: an enquiry is a seed, an enrolment is a bloom.
enum Stage {
  enquiry('Enquiry', 'Seed'),
  applied('Applied', 'Sprout'),
  verified('Verified', 'Sapling'),
  offered('Offered', 'Bud'),
  enrolled('Enrolled', 'Bloom');

  const Stage(this.label, this.growth);
  final String label;
  final String growth;

  Stage? get next => index + 1 < values.length ? values[index + 1] : null;
}

class Programme {
  const Programme(this.id, this.name, this.short, this.seats, this.taken);
  final String id;
  final String name;
  final String short;
  final int seats;

  /// Seats filled before today's list.
  final int taken;
}

/// A line somebody wrote into a file, and when.
typedef FileNote = ({String text, DateTime at});

/// The buff file kept for every applicant.
class Applicant {
  Applicant({required this.id, required this.name, required this.programmeId, required this.city, required this.phone, required this.score, required this.source, required this.since, required this.face, this.stage = Stage.enquiry, this.withdrawn = false, Map<String, bool>? papers, List<FileNote>? notes, this.interviewAt, this.admissionNo, this.studentId})
      : papers = papers ?? {for (final p in AdmissionStore.paperNames) p: false},
        notes = notes ?? [];
  final String id;
  final String name;
  final String programmeId;
  final String city;
  final String phone;

  /// Entrance score out of 100.
  final int score;
  final String source;
  final DateTime since;
  final Face face;
  Stage stage;
  bool withdrawn;
  final Map<String, bool> papers;

  /// The newest first.
  final List<FileNote> notes;
  DateTime? interviewAt;
  String? admissionNo;

  /// The student they became. Files from before today have none.
  String? studentId;

  /// The number on their file, until they have one as a student.
  String get fileNo => admissionNo ?? 'AP-${1000 + stableHash(id) % 9000}';

  int get papersIn => papers.values.where((v) => v).length;
  bool get papersComplete => papersIn == papers.length;
}

class AdmissionStore extends CampusStore {
  @override
  String get key => 'admissions';

  static const programmes = [
    Programme('cse', 'B.Tech Computer Science', 'CSE', 120, 96),
    Programme('ece', 'B.Tech Electronics', 'ECE', 90, 58),
    Programme('des', 'B.Des Product Design', 'Design', 40, 31),
    Programme('eco', 'B.A. Economics', 'Economics', 60, 37),
    Programme('bio', 'B.Sc. Botany', 'Botany', 45, 19),
  ];

  static const paperNames = ['Class 12 marksheet', 'Entrance scorecard', 'Photo ID', 'Transfer certificate', 'Photographs'];

  final List<Applicant> all = [];

  /// People waiting at the counter: token number and what they came for.
  final List<(int, String)> counter = [];

  /// The last number called, and what that person came for. [errand] is null
  /// once they have left the counter.
  int serving = 0;
  String? errand;
  int _lastToken = 0;

  Applicant byId(String id) => all.firstWhere((a) => a.id == id);
  Programme programme(String id) => programmes.firstWhere((p) => p.id == id);
  List<Applicant> at(Stage s) => [for (final a in all) if (a.stage == s && !a.withdrawn) a];
  int count(Stage s) => at(s).length;
  int filled(String programmeId) =>
      programme(programmeId).taken +
      all.where((a) => a.programmeId == programmeId && a.stage == Stage.enrolled && !a.withdrawn).length;
  int get enrolledToday => all.where((a) => a.stage == Stage.enrolled && a.admissionNo != null).length;

  /// What still blocks the next stage, or null when the file may move on.
  String? blocker(Applicant a) => switch (a.stage) {
        Stage.applied when !a.papersComplete => '${a.papers.length - a.papersIn} papers still missing',
        Stage.verified when a.interviewAt == null => 'No interview yet',
        Stage.verified when a.interviewAt!.isAfter(now) => 'The interview is ${Fmt.dayTimeIn(a.interviewAt!, now)}',
        Stage.enrolled => 'Already enrolled',
        _ => null,
      };

  Applicant enquire({required String name, required String programmeId, required String city, required String phone, required String source, int score = 0, Face? face}) {
    final a = Applicant(id: campus.nextId('ap'), name: name, programmeId: programmeId, city: city, phone: phone, source: source, score: score, since: now, face: face ?? Face.seeded(name.length * 131 + city.length));
    all.insert(0, a);
    commit();
    return a;
  }

  bool advance(String id) {
    final a = byId(id);
    final next = a.stage.next;
    if (next == null || blocker(a) != null) return false;
    a.stage = next;
    if (next == Stage.enrolled) _enrol(a);
    commit();
    return true;
  }

  void _enrol(Applicant a) {
    final p = programme(a.programmeId);
    a.admissionNo = 'GU-${now.year}-${1000 + stableHash(a.id) % 9000}';
    final person = campus.people.enrol(name: a.name, title: '1st year, ${p.short}', face: a.face, phone: a.phone);
    a.studentId = person.id;
    campus.finance.raise(
      studentId: person.id,
      title: 'Admission fee',
      lines: const [InvoiceLine('Admission', 15000), InvoiceLine('Caution deposit', 5000)],
      due: dayPlus(now, 10),
    );
    campus.inbox.sendRole(Role.admin,
        glyph: InboxGlyph.admission,
        title: '${a.name} joined ${University.short}',
        body: '${p.name}. ${p.seats - filled(p.id)} seats left.',
        link: AppLink(LinkKind.applicant, a.id));
  }

  void stepBack(String id) {
    final a = byId(id);
    if (a.stage.index == 0 || a.stage == Stage.enrolled) return;
    a.stage = Stage.values[a.stage.index - 1];
    commit();
  }

  void setPaper(String id, String paper, {required bool received}) {
    byId(id).papers[paper] = received;
    commit();
  }

  void schedule(String id, DateTime at) {
    byId(id).interviewAt = at;
    commit();
  }

  /// They came sooner than planned, or it was done on the phone.
  void interviewed(String id) => schedule(id, now);

  void note(String id, String text) {
    byId(id).notes.insert(0, (text: text, at: now));
    commit();
  }

  void withdraw(String id) {
    byId(id).withdrawn = true;
    commit();
  }

  void takeToken(String why) {
    counter.add((++_lastToken, why));
    commit();
  }

  /// Calls the next person to the counter.
  void callNext() {
    if (counter.isEmpty) return;
    final (number, why) = counter.removeAt(0);
    serving = number;
    errand = why;
    commit();
  }

  /// Whoever stood at the counter has been helped.
  void counterFree() {
    errand = null;
    commit();
  }

  @override
  void seed() {
    const cities = ['Manali', 'Kochi', 'Indore', 'Jaipur', 'Guwahati', 'Nagpur', 'Mysuru', 'Patna', 'Surat', 'Shillong', 'Madurai', 'Ranchi'];
    const names = [
      'Aditi Bhatt', 'Faisal Mir', 'Geeta Soren', 'Harshit Verma', 'Irfan Lone', 'Jaya Subramanian', 'Kunal Baruah', 'Lobsang Dorje',
      'Mitali Joshi', 'Naveen Kumar', 'Oviya Selvam', 'Parth Trivedi', 'Ritika Chawla', 'Sameer Wani', 'Tanvi Kelkar', 'Utkarsh Singh',
      'Varun Nambiar', 'Wasim Ansari', 'Yamini Rao', 'Zubin Mistry', 'Bhavesh Solanki', 'Charu Rawat', 'Deepa Oraon', 'Elvin Fernandes',
      'Gurleen Kaur', 'Hemant Ghosh',
    ];
    const hair = [
      Hair.long, Hair.crop, Hair.braid, Hair.side, Hair.crop, Hair.bun, Hair.side, Hair.crop, //
      Hair.long, Hair.side, Hair.braid, Hair.curls, Hair.bob, Hair.crop, Hair.long, Hair.side,
      Hair.crop, Hair.side, Hair.braid, Hair.curls, Hair.side, Hair.bob, Hair.bun, Hair.curls,
      Hair.braid, Hair.crop,
    ];
    const sources = ['Website', 'School visit', 'Phone call', 'Friend', 'Education fair'];
    final stages = [
      for (final (s, n) in const [(Stage.enquiry, 9), (Stage.applied, 7), (Stage.verified, 5), (Stage.offered, 3), (Stage.enrolled, 2)])
        for (var i = 0; i < n; i++) s,
    ];
    all.clear();
    for (final (i, name) in names.indexed) {
      final d = Dice(i * 61 + 5);
      final s = stages[i];
      final since = ago(50 + i * 410, from: 8, to: 19);
      final papers = {
        for (final p in paperNames) p: s.index >= Stage.verified.index || (s == Stage.applied && d.chance(i.isEven ? .95 : .55)),
      };
      all.add(Applicant(
        id: 'ap-s$i',
        name: name,
        programmeId: programmes[d.next(programmes.length)].id,
        city: cities[i % cities.length],
        phone: '97${20 + i}0 555${10 + i * 3 % 90}',
        score: 58 + d.next(40),
        source: sources[d.next(sources.length)],
        since: since,
        face: Face.seeded(900 + i, hair: hair[i]),
        stage: s,
        papers: papers,
        interviewAt: switch (s) {
          Stage.offered || Stage.enrolled => _workday(-2 - i % 4, 11),
          Stage.verified => _interview(i),
          _ => null,
        },
        admissionNo: s == Stage.enrolled ? 'GU-${now.year}-${1000 + i * 37}' : null,
        notes: d.chance(.4) ? [(text: d.pick(const ['Asked about hostel seats.', 'Parents want to visit on a weekend.', 'Has a district swimming medal.', 'Comparing with one other university.']), at: since)] : null,
      ));
    }
    counter
      ..clear()
      ..addAll(const [(24, 'Document check'), (25, 'Fee question'), (26, 'New enquiry'), (27, 'Hostel form')]);
    serving = 23;
    errand = 'New enquiry';
    _lastToken = 27;
    _night();
    notifyListeners();
  }

  /// Nobody waits in the hall while the campus sleeps.
  void _night() {
    if (!campus.clock.night) return;
    counter.clear();
    errand = null;
  }

  @override
  void turned(Duration by) {
    _night();
    notifyListeners();
  }

  /// Two of the five have been to the Clock Tower, two come tomorrow, and one
  /// has no time yet.
  DateTime? _interview(int i) => switch (i) {
        16 => _workday(-1, 11),
        17 => null,
        20 => _workday(-2, 15),
        _ => _workday(1, 11 + i % 4),
      };

  /// Nobody is asked to come on a Sunday.
  DateTime _workday(int days, int hour) {
    final sunday = dayPlus(now, days).weekday == DateTime.sunday;
    return dayPlus(now, days + (sunday ? days.sign : 0), hour * 60);
  }

  @override
  Json toJson() => {
        'serving': serving,
        'errand': errand,
        'last': _lastToken,
        'counter': [for (final c in counter) [c.$1, c.$2]],
        'all': [
          for (final a in all)
            {
              'id': a.id,
              'n': a.name,
              'p': a.programmeId,
              'c': a.city,
              'ph': a.phone,
              'sc': a.score,
              'src': a.source,
              'at': toMs(a.since),
              'f': a.face.toJson(),
              's': a.stage.name,
              'w': a.withdrawn,
              'd': a.papers,
              'nt': [for (final n in a.notes) [n.text, toMs(n.at)]],
              'i': toMs(a.interviewAt),
              'no': a.admissionNo,
              'st': a.studentId,
            },
        ],
      };

  @override
  void fromJson(Json json) {
    serving = json['serving'] as int;
    errand = json['errand'] as String?;
    _lastToken = json['last'] as int;
    counter
      ..clear()
      ..addAll([for (final c in json['counter'] as List) (c[0] as int, c[1] as String)]);
    all
      ..clear()
      ..addAll(listOf(
          json['all'],
          (j) => Applicant(
                id: j['id'] as String,
                name: j['n'] as String,
                programmeId: j['p'] as String,
                city: j['c'] as String,
                phone: j['ph'] as String,
                score: j['sc'] as int,
                source: j['src'] as String,
                since: fromMs(j['at'])!,
                face: Face.fromJson(j['f'] as List),
                stage: enumOf(Stage.values, j['s'], Stage.enquiry),
                withdrawn: j['w'] as bool,
                papers: (j['d'] as Map).cast<String, bool>(),
                notes: [for (final n in j['nt'] as List) (text: n[0] as String, at: fromMs(n[1])!)],
                interviewAt: fromMs(j['i']),
                admissionNo: j['no'] as String?,
                studentId: j['st'] as String?,
              )));
    notifyListeners();
  }
}
