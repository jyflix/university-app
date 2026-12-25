import '../fmt.dart';
import 'inbox.dart';
import 'link.dart';
import 'people.dart';
import 'store.dart';

enum PaperKind {
  bonafide('Bonafide certificate', 'Proof that you study here'),
  transcript('Transcript', 'Grades for every semester so far'),
  idCard('New ID card', 'Lost, broken or out of date'),
  nameChange('Name correction', 'Fix a spelling on record');

  const PaperKind(this.label, this.line);
  final String label;
  final String line;
}

enum PaperStatus { asked, sealed, refused }

/// A document a student asks the registrar for.
class PaperRequest {
  PaperRequest({required this.id, required this.studentId, required this.kind, required this.why, required this.at, this.status = PaperStatus.asked, this.decidedAt, this.declineReason});
  final String id;
  final String studentId;
  final PaperKind kind;
  final String why;
  final DateTime at;
  PaperStatus status;
  DateTime? decidedAt;
  String? declineReason;
  String get serial => 'GU/REG/${1000 + stableHash(id) % 9000}';
}

class PaperStore extends CampusStore {
  @override
  String get key => 'papers';

  final List<PaperRequest> all = [];

  PaperRequest byId(String id) => all.firstWhere((p) => p.id == id);
  List<PaperRequest> of(String personId) => [for (final p in all) if (p.studentId == personId) p];
  List<PaperRequest> get pending => [for (final p in all) if (p.status == PaperStatus.asked) p];

  PaperRequest ask(String studentId, PaperKind kind, String why) {
    final p = PaperRequest(id: campus.nextId('pp'), studentId: studentId, kind: kind, why: why, at: now);
    all.insert(0, p);
    campus.inbox.sendRole(Role.admin,
        glyph: InboxGlyph.paper,
        title: '${campus.people.byId(studentId).name} needs a ${Fmt.inside(kind.label)}',
        body: why,
        link: AppLink(LinkKind.paper, p.id));
    commit();
    return p;
  }

  /// Takes back a request the registrar has not answered.
  void withdraw(String id) {
    all.removeWhere((p) => p.id == id && p.status == PaperStatus.asked);
    campus.inbox.forget(AppLink(LinkKind.paper, id));
    commit();
  }

  /// Gives [withId] a copy to look at.
  void share(String id, String withId) {
    final p = byId(id);
    campus.inbox.send(
        to: withId,
        glyph: InboxGlyph.paper,
        title: '${campus.people.byId(p.studentId).first} shares a ${Fmt.inside(p.kind.label)}',
        body: 'Sealed by the registrar, number ${p.serial}.',
        link: AppLink(LinkKind.paper, id));
  }

  /// Seals the paper, or says no and why.
  void decide(String id, {required bool seal, String? reason}) {
    final p = pending.where((p) => p.id == id).firstOrNull;
    if (p == null) return;
    p
      ..status = seal ? PaperStatus.sealed : PaperStatus.refused
      ..declineReason = seal ? null : reason
      ..decidedAt = now;
    campus.inbox.send(
        to: p.studentId,
        glyph: InboxGlyph.paper,
        title: seal ? '${p.kind.label} is ready' : '${p.kind.label} was declined',
        body: seal ? 'Sealed by the registrar. It is in your papers.' : p.declineReason ?? 'Visit the Clock Tower office to talk about it.',
        link: AppLink(LinkKind.paper, id));
    commit();
  }

  @override
  void seed() {
    all
      ..clear()
      ..addAll([
        PaperRequest(id: 'pp-1', studentId: 's-24', kind: PaperKind.bonafide, why: 'Education loan at the bank', at: ago(210)),
        PaperRequest(id: 'pp-2', studentId: 's-77', kind: PaperKind.transcript, why: 'Applying for a master’s abroad', at: ago(600)),
        PaperRequest(id: 'pp-3', studentId: Cast.student, kind: PaperKind.bonafide, why: 'Student rail pass', at: ago(20000), status: PaperStatus.sealed, decidedAt: ago(18800, from: 9, to: 17)),
      ]);
    notifyListeners();
  }

  @override
  Json toJson() => {
        'all': [
          for (final p in all)
            {'id': p.id, 'who': p.studentId, 'k': p.kind.name, 'w': p.why, 'at': toMs(p.at), 's': p.status.name, 'd': toMs(p.decidedAt), 'no': p.declineReason},
        ],
      };

  @override
  void fromJson(Json json) {
    all
      ..clear()
      ..addAll(listOf(
          json['all'],
          (j) => PaperRequest(
              id: j['id'] as String,
              studentId: j['who'] as String,
              kind: enumOf(PaperKind.values, j['k'], PaperKind.bonafide),
              why: j['w'] as String,
              at: fromMs(j['at'])!,
              status: enumOf(PaperStatus.values, j['s'], PaperStatus.asked),
              decidedAt: fromMs(j['d']),
              declineReason: j['no'] as String?)));
    notifyListeners();
  }
}
