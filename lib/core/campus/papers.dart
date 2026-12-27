import '../fmt.dart';
import 'inbox.dart';
import 'link.dart';
import 'people.dart';
import 'store.dart';

/// The documents a student can ask for.
enum PaperKind {
  bonafide('Bonafide certificate'),
  transcript('Transcript'),
  idCard('New ID card'),
  nameChange('Name correction');

  const PaperKind(this.label);
  final String label;
}

/// What the registrar has decided about a request.
enum PaperStatus { asked, sealed, refused }

/// A document a student asks the registrar for.
class PaperRequest {
  PaperRequest({
    required this.id,
    required this.studentId,
    required this.kind,
    required this.why,
    required this.at,
    this.status = PaperStatus.asked,
    this.decidedAt,
    this.declineReason,
  });
  final String id;
  final String studentId;
  final PaperKind kind;
  final String why;
  final DateTime at;
  PaperStatus status;
  DateTime? decidedAt;
  String? declineReason;

  /// The text of a request to correct a name, kept in [why]. [corrected] reads
  /// the name and the proof back out of it.
  static String correction(String name, String proof) => 'It should read $name, as on the $proof.';
  static final _correction = RegExp(r'^It should read (.+), as on the (.+)\.$');
  (String name, String proof)? get corrected {
    final m = kind == PaperKind.nameChange ? _correction.firstMatch(why) : null;
    return m == null ? null : (m.group(1)!, m.group(2)!);
  }

  String get serial => 'GU/REG/${1000 + stableHash(id) % 9000}';
}

/// The registrar's desk for documents: certificates, transcripts, new ID cards
/// and corrected names.
///
/// Students ask, and the registrar seals or refuses. Two kinds change the
/// directory ([Campus.people]) when they are sealed: a new ID card replaces the
/// old one, and a name correction renames the student everywhere.
class PaperStore extends CampusStore {
  @override
  String get key => 'papers';

  final List<PaperRequest> all = [];

  PaperRequest byId(String id) => all.firstWhere((p) => p.id == id);
  List<PaperRequest> of(String personId) => [
    for (final p in all)
      if (p.studentId == personId) p,
  ];
  List<PaperRequest> get pending => [
    for (final p in all)
      if (p.status == PaperStatus.asked) p,
  ];

  PaperRequest ask(String studentId, PaperKind kind, String why) {
    final p = PaperRequest(
      id: campus.nextId('pp'),
      studentId: studentId,
      kind: kind,
      why: why,
      at: now,
    );
    all.insert(0, p);
    campus.inbox.sendRole(
      Role.admin,
      glyph: InboxGlyph.paper,
      title: '${campus.people.byId(studentId).name} needs a ${Fmt.inside(kind.label)}',
      body: why,
      link: AppLink(LinkKind.paper, p.id),
    );
    commit();
    return p;
  }

  /// The student takes back a request that the registrar has not answered.
  void withdraw(String id) {
    all.removeWhere((p) => p.id == id && p.status == PaperStatus.asked);
    campus.inbox.forget(AppLink(LinkKind.paper, id));
    commit();
  }

  /// Sends [withId] a message with a link to a sealed paper.
  void share(String id, String withId) {
    final p = byId(id);
    campus.inbox.send(
      to: withId,
      glyph: InboxGlyph.paper,
      title: '${campus.people.byId(p.studentId).first} shares a ${Fmt.inside(p.kind.label)}',
      body: 'Sealed by the registrar, number ${p.serial}.',
      link: AppLink(LinkKind.paper, id),
    );
  }

  /// The registrar seals a paper, or refuses it with a [reason]. The student
  /// hears about it.
  void decide(String id, {required bool seal, String? reason}) {
    final p = pending.where((p) => p.id == id).firstOrNull;
    if (p == null) return;
    p
      ..status = seal ? PaperStatus.sealed : PaperStatus.refused
      ..declineReason = seal ? null : reason
      ..decidedAt = now;
    final (title, body) = seal
        ? _hand(p)
        : (
            '${p.kind.label} was declined',
            p.declineReason ?? 'Visit the Clock Tower office to talk about it.',
          );
    campus.inbox.send(
      to: p.studentId,
      glyph: InboxGlyph.paper,
      title: title,
      body: body,
      link: AppLink(LinkKind.paper, id),
    );
    commit();
  }

  /// Carries out what was sealed, such as a new name. Returns title and text of
  /// the message to the student.
  (String, String) _hand(PaperRequest p) {
    final people = campus.people;
    switch (p.kind) {
      case PaperKind.idCard:
        people.newCard(p.studentId);
        return (
          'Your new card is ready',
          'Number ${people.byId(p.studentId).cardNo}. The old one has stopped working.',
        );
      case PaperKind.nameChange when p.corrected != null:
        people.rename(p.studentId, p.corrected!.$1);
        return (
          'Your name is put right',
          'It reads ${p.corrected!.$1} on your card and everywhere else.',
        );
      case _:
        return ('${p.kind.label} is ready', 'Sealed by the registrar. It is in your papers.');
    }
  }

  @override
  void seed() {
    all
      ..clear()
      ..addAll([
        PaperRequest(
          id: 'pp-1',
          studentId: 's-24',
          kind: PaperKind.bonafide,
          why: 'Education loan at the bank',
          at: ago(210),
        ),
        PaperRequest(
          id: 'pp-2',
          studentId: 's-77',
          kind: PaperKind.transcript,
          why: 'Applying for a master’s abroad',
          at: ago(600),
        ),
        PaperRequest(
          id: 'pp-3',
          studentId: Cast.student,
          kind: PaperKind.bonafide,
          why: 'Student rail pass',
          at: ago(20000),
          status: PaperStatus.sealed,
          decidedAt: ago(18800, from: 9, to: 17),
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
          'w': p.why,
          'at': toMs(p.at),
          's': p.status.name,
          'd': toMs(p.decidedAt),
          'no': p.declineReason,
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
          (j) => PaperRequest(
            id: j['id'] as String,
            studentId: j['who'] as String,
            kind: enumOf(PaperKind.values, j['k'], PaperKind.bonafide),
            why: j['w'] as String,
            at: fromMs(j['at'])!,
            status: enumOf(PaperStatus.values, j['s'], PaperStatus.asked),
            decidedAt: fromMs(j['d']),
            declineReason: j['no'] as String?,
          ),
        ),
      );
    notifyListeners();
  }
}
