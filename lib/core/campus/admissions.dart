import '../fmt.dart';
import 'finance.dart';
import 'inbox.dart';
import 'link.dart';
import 'people.dart';
import 'store.dart';
import 'university.dart';

/// How far an applicant has come. In the greenhouse of the admission desk each
/// stage is a plant of its own, from seed to bloom: that is [growth].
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

/// A degree that people apply for, and how many seats it has.
class Programme {
  const Programme(this.id, this.name, this.short, this.seats, this.taken);
  final String id;
  final String name;
  final String short;
  final int seats;

  /// Seats filled by students who have no file in [AdmissionStore.all].
  final int taken;
}

/// A line somebody wrote into a file, and when.
typedef FileNote = ({String text, DateTime at});

/// The buff file kept for every applicant.
class Applicant {
  Applicant({
    required this.id,
    required this.name,
    required this.programmeId,
    required this.city,
    required this.phone,
    required this.score,
    required this.source,
    required this.since,
    required this.face,
    this.stage = Stage.enquiry,
    this.withdrawn = false,
    Map<String, bool>? papers,
    List<FileNote>? notes,
    this.interviewAt,
    this.signedAt,
    this.sealedAt,
    this.admissionNo,
    this.studentId,
  }) : papers = papers ?? {for (final p in AdmissionStore.paperNames) p: false},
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

  /// When the desk signed the offer. It lies with the registrar until it has
  /// its seal.
  DateTime? signedAt;
  DateTime? sealedAt;
  String? admissionNo;

  /// The id in the directory of the student they became. Null until they enrol,
  /// and in the example files of those who had enrolled before.
  String? studentId;

  /// The number on their file: the admission number once they have enrolled, and
  /// an application number before that.
  String get fileNo => admissionNo ?? 'AP-${1000 + stableHash(id) % 9000}';

  bool get atRegistrar => stage == Stage.verified && signedAt != null && !withdrawn;
  int get papersIn => papers.values.where((v) => v).length;
  bool get papersComplete => papersIn == papers.length;
}

/// The admission desk: the files of all applicants, and the people who wait at
/// the counter.
///
/// The admission officer moves a file from stage to stage. Only an offer needs
/// somebody else: the officer signs it, and the registrar seals it or sends it
/// back. Enrolling adds a student to the directory ([Campus.people]), raises
/// the admission fee ([Campus.finance]) and tells accounts and the registrar.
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

  static const paperNames = [
    'Class 12 marksheet',
    'Entrance scorecard',
    'Photo ID',
    'Transfer certificate',
    'Photographs',
  ];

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
  List<Applicant> at(Stage s) => [
    for (final a in all)
      if (a.stage == s && !a.withdrawn) a,
  ];

  /// Offers that wait for the seal of the registrar, longest wait first.
  List<Applicant> get toSeal => [
    for (final a in all)
      if (a.atRegistrar) a,
  ]..sort((a, b) => a.signedAt!.compareTo(b.signedAt!));
  int count(Stage s) => at(s).length;
  int filled(String programmeId) =>
      programme(programmeId).taken +
      all
          .where((a) => a.programmeId == programmeId && a.stage == Stage.enrolled && !a.withdrawn)
          .length;

  /// Seats nobody has yet. Offers that are out do not count.
  int left(String programmeId) => programme(programmeId).seats - filled(programmeId);

  /// What still blocks the next stage, or null when the file may move on.
  String? blocker(Applicant a) => switch (a.stage) {
    Stage.applied when !a.papersComplete => '${a.papers.length - a.papersIn} papers still missing',
    Stage.verified when a.interviewAt == null => 'No interview yet',
    Stage.verified when a.interviewAt!.isAfter(now) =>
      'The interview is ${Fmt.dayTimeIn(a.interviewAt!, now)}',
    Stage.verified when a.signedAt != null => 'The offer waits for the registrar’s seal',
    Stage.offered when left(a.programmeId) <= 0 =>
      'Every seat in ${programme(a.programmeId).short} is taken',
    Stage.enrolled => 'Already enrolled',
    _ => null,
  };

  Applicant enquire({
    required String name,
    required String programmeId,
    required String city,
    required String phone,
    required String source,
    int score = 0,
    Face? face,
  }) {
    final a = Applicant(
      id: campus.nextId('ap'),
      name: name,
      programmeId: programmeId,
      city: city,
      phone: phone,
      source: source,
      score: score,
      since: now,
      face: face ?? Face.seeded(name.length * 131 + city.length),
    );
    all.insert(0, a);
    commit();
    return a;
  }

  /// Moves a file to the next stage, and returns whether that was possible. The
  /// step to an offer is not made here: it takes [signOffer] and [sealOffer].
  bool advance(String id) {
    final a = byId(id);
    final next = a.stage.next;
    if (next == null || a.withdrawn || a.stage == Stage.verified || blocker(a) != null) {
      return false;
    }
    a.stage = next;
    if (next == Stage.enrolled) _enrol(a);
    commit();
    return true;
  }

  void _tell(Role role, Applicant a, String title, String body) => campus.inbox.sendRole(
    role,
    glyph: InboxGlyph.admission,
    title: title,
    body: body,
    link: AppLink(LinkKind.applicant, a.id),
  );

  /// The admission officer signs the offer, and the registrar is asked to seal
  /// it.
  void signOffer(String id) {
    final a = byId(id);
    if (a.withdrawn || a.stage != Stage.verified || blocker(a) != null) return;
    a.signedAt = now;
    _tell(
      Role.admin,
      a,
      'An offer for ${a.name}',
      '${programme(a.programmeId).name}, ${a.score} of 100. It needs your seal.',
    );
    commit();
  }

  /// The registrar seals a signed offer. With that it is out.
  void sealOffer(String id) {
    final a = byId(id);
    if (!a.atRegistrar) return;
    a
      ..stage = Stage.offered
      ..sealedAt = now;
    _tell(
      Role.admissions,
      a,
      'The offer for ${a.name} is out',
      '${campus.people.persona(Role.admin).first} sealed it. Now it is up to them.',
    );
    commit();
  }

  /// The registrar sends a signed offer back unsealed. [why] is written into the
  /// file, and the admission officer hears it.
  void returnOffer(String id, String why) {
    final a = byId(id);
    if (!a.atRegistrar) return;
    a.signedAt = null;
    final by = campus.people.persona(Role.admin).first;
    a.notes.insert(0, (text: '$by sent the offer back: ${Fmt.inside(why)}', at: now));
    _tell(Role.admissions, a, 'The offer for ${a.name} came back', '$by writes: $why');
    commit();
  }

  /// Removes signature and seal. If the registrar has not read about the offer
  /// yet, that message goes too.
  void _takeBack(Applicant a) {
    if (a.signedAt != null) campus.inbox.forget(AppLink(LinkKind.applicant, a.id));
    a
      ..signedAt = null
      ..sealedAt = null;
  }

  void _enrol(Applicant a) {
    final p = programme(a.programmeId);
    a.admissionNo = 'GU-${now.year}-${1000 + stableHash(a.id) % 9000}';
    final person = campus.people.enrol(
      name: a.name,
      title: '1st year, ${p.short}',
      face: a.face,
      phone: a.phone,
    );
    a.studentId = person.id;
    final bill = campus.finance.raise(
      studentId: person.id,
      title: 'Admission fee',
      lines: const [InvoiceLine('Admission', 15000), InvoiceLine('Caution deposit', 5000)],
      due: dayPlus(now, 10),
    );
    campus.inbox.sendRole(
      Role.accounts,
      glyph: InboxGlyph.money,
      title: 'Admission fee for ${a.name}',
      body:
          '${Fmt.rupees(bill.amount)}, due ${Fmt.onDay(bill.due, now)}. They are new in ${p.short}.',
      link: AppLink(LinkKind.invoice, bill.id),
    );
    _tell(Role.admin, a, '${a.name} joined ${University.short}', '${p.name}. ${_seats(p)}');
  }

  String _seats(Programme p) => '${Fmt.plural(left(p.id), 'seat')} left.';

  /// Moves a file back by one stage. The registrar hears about it when an offer
  /// was out already. Nobody who has enrolled can go back.
  void stepBack(String id) {
    final a = byId(id);
    if (a.stage.index == 0 || a.stage == Stage.enrolled || a.withdrawn) return;
    _takeBack(a);
    if (a.stage == Stage.offered) {
      _tell(
        Role.admin,
        a,
        'The offer for ${a.name} was taken back',
        '${campus.people.persona(Role.admissions).first} has the file again.',
      );
    }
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

  /// Notes that the interview has taken place. If it was planned for later, or
  /// not at all, its time is now.
  void interviewed(String id) {
    final planned = byId(id).interviewAt;
    if (planned == null || planned.isAfter(now)) schedule(id, now);
  }

  void note(String id, String text) {
    byId(id).notes.insert(0, (text: text, at: now));
    commit();
  }

  void withdraw(String id) {
    final a = byId(id);
    if (a.withdrawn || a.stage == Stage.enrolled) return;
    _takeBack(a);
    a.withdrawn = true;
    final p = programme(a.programmeId);
    if (a.stage == Stage.offered) {
      _tell(Role.admin, a, '${a.name} declined the offer', '${p.name}. ${_seats(p)}');
    }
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

  /// The person at the counter has been helped and leaves.
  void counterFree() {
    errand = null;
    commit();
  }

  @override
  void seed() {
    const cities = [
      'Manali',
      'Kochi',
      'Indore',
      'Jaipur',
      'Guwahati',
      'Nagpur',
      'Mysuru',
      'Patna',
      'Surat',
      'Shillong',
      'Madurai',
      'Ranchi',
    ];
    const names = [
      'Aditi Bhatt',
      'Eshan Murthy',
      'Geeta Soren',
      'Harshit Verma',
      'Inder Lamba',
      'Jaya Subramanian',
      'Kunal Baruah',
      'Lobsang Dorje',
      'Mitali Joshi',
      'Naveen Kumar',
      'Oviya Selvam',
      'Parth Trivedi',
      'Ritika Chawla',
      'Sumeet Wagle',
      'Tanvi Kelkar',
      'Utkarsh Singh',
      'Varun Nambiar',
      'Vivek Arora',
      'Yamini Rao',
      'Zubin Mistry',
      'Bhavesh Solanki',
      'Charu Rawat',
      'Deepa Oraon',
      'Elvin Fernandes',
      'Gurleen Kaur',
      'Hemant Ghosh',
    ];
    const hair = [
      Hair.long, Hair.crop, Hair.braid, Hair.side, Hair.crop, Hair.bun, Hair.side, Hair.crop, //
      Hair.long, Hair.side, Hair.braid, Hair.curls, Hair.bob, Hair.crop, Hair.long, Hair.side,
      Hair.crop, Hair.side, Hair.braid, Hair.curls, Hair.side, Hair.bob, Hair.bun, Hair.curls,
      Hair.braid, Hair.crop,
    ];
    const sources = ['Website', 'School visit', 'Phone call', 'Friend', 'Education fair'];
    final stages = [
      for (final (s, n) in const [
        (Stage.enquiry, 9),
        (Stage.applied, 7),
        (Stage.verified, 5),
        (Stage.offered, 3),
        (Stage.enrolled, 2),
      ])
        for (var i = 0; i < n; i++) s,
    ];
    all.clear();
    for (final (i, name) in names.indexed) {
      final d = Dice(i * 61 + 5);
      final s = stages[i];
      final since = ago(50 + i * 410, from: 8, to: 19);
      final papers = {
        for (final p in paperNames)
          p:
              s.index >= Stage.verified.index ||
              (s == Stage.applied && d.chance(i.isEven ? .95 : .55)),
      };
      all.add(
        Applicant(
          id: 'ap-s$i',
          name: name,
          programmeId: programmes[d.next(programmes.length)].id,
          city: cities[i % cities.length],
          phone: '13${20 + i}0 555${10 + i * 3 % 90}',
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
          notes: d.chance(.4)
              ? [
                  (
                    text: d.pick(const [
                      'Asked about hostel seats.',
                      'Parents want to visit on a weekend.',
                      'Has a district swimming medal.',
                      'Comparing with one other university.',
                    ]),
                    at: since,
                  ),
                ]
              : null,
        ),
      );
    }
    counter
      ..clear()
      ..addAll(const [
        (24, 'Document check'),
        (25, 'Fee question'),
        (26, 'New enquiry'),
        (27, 'Hostel form'),
      ]);
    serving = 23;
    errand = 'New enquiry';
    _lastToken = 27;
    _sendHome();
    notifyListeners();
  }

  /// People come to the counter a while before it opens and stay on into the
  /// evening.
  bool get hallOpen => campus.clock.hour >= 8 && campus.clock.hour < 22;

  void _sendHome() {
    if (hallOpen) return;
    counter.clear();
    errand = null;
  }

  @override
  void turned(Duration by) {
    _sendHome();
    notifyListeners();
  }

  /// Interviews of the five verified applicants of the example day: two are
  /// over, two are on the next working day, and one has no time yet.
  DateTime? _interview(int i) => switch (i) {
    16 => _workday(-1, 11),
    17 => null,
    20 => _workday(-2, 15),
    _ => _workday(1, 11 + i % 4),
  };

  /// The day [days] from today at [hour]. A Sunday is skipped, in the direction
  /// of [days].
  DateTime _workday(int days, int hour) {
    final sunday = dayPlus(now, days).weekday == DateTime.sunday;
    return dayPlus(now, days + (sunday ? days.sign : 0), hour * 60);
  }

  @override
  Json toJson() => {
    'serving': serving,
    'errand': errand,
    'last': _lastToken,
    'counter': [
      for (final c in counter) [c.$1, c.$2],
    ],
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
          'nt': [
            for (final n in a.notes) [n.text, toMs(n.at)],
          ],
          'i': toMs(a.interviewAt),
          'sg': toMs(a.signedAt),
          'se': toMs(a.sealedAt),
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
      ..addAll(
        listOf(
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
            signedAt: fromMs(j['sg']),
            sealedAt: fromMs(j['se']),
            admissionNo: j['no'] as String?,
            studentId: j['st'] as String?,
          ),
        ),
      );
    notifyListeners();
  }
}
