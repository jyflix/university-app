import 'inbox.dart';
import 'link.dart';
import 'people.dart';
import 'store.dart';

enum NoticeKind {
  general('General'),
  exam('Exams'),
  hostel('Hostel'),
  event('Events'),
  urgent('Urgent');

  const NoticeKind(this.label);
  final String label;
}

class Notice {
  Notice({required this.id, required this.title, required this.body, required this.byId, required this.at, required this.kind, required this.audience, this.pinned = false, Set<String>? readBy})
      : readBy = readBy ?? {};
  final String id;
  final String title;
  final String body;
  final String byId;
  final DateTime at;
  final NoticeKind kind;

  /// Empty means everyone.
  final Set<Role> audience;
  bool pinned;
  final Set<String> readBy;

  bool reaches(Role role) => audience.isEmpty || audience.contains(role);
}

class CampusEvent {
  CampusEvent({required this.id, required this.title, required this.host, required this.about, required this.place, required this.start, required this.hours, required this.seats, required this.tone, Set<String>? going, this.others = 0})
      : going = going ?? {};
  final String id;
  final String title;
  final String host;
  final String about;
  final String place;
  final DateTime start;
  final double hours;
  final int seats;

  /// Poster colour index.
  final int tone;
  final Set<String> going;

  /// People going who are not in the directory.
  final int others;

  int get count => going.length + others;
  bool get full => count >= seats;
}

class FoundItem {
  FoundItem({required this.id, required this.what, required this.place, required this.at, required this.byId, required this.tone, this.note = '', this.claimedBy, this.returned = false});
  final String id;
  final String what;
  final String place;
  final DateTime at;
  final String byId;
  final int tone;
  final String note;
  String? claimedBy;
  bool returned;
}

/// The notice board, the events wall and the lost-and-found shelf.
class BoardStore extends CampusStore {
  @override
  String get key => 'board';

  final List<Notice> notices = [];
  final List<CampusEvent> events = [];
  final List<FoundItem> found = [];

  Notice notice(String id) => notices.firstWhere((n) => n.id == id);
  CampusEvent event(String id) => events.firstWhere((e) => e.id == id);
  FoundItem foundItem(String id) => found.firstWhere((f) => f.id == id);

  /// Notices for [role], pinned first, then newest.
  List<Notice> noticesFor(Role role) => [for (final n in notices) if (n.reaches(role)) n]
    ..sort((a, b) => a.pinned != b.pinned ? (a.pinned ? -1 : 1) : b.at.compareTo(a.at));
  int unreadNotices(Person who) => noticesFor(who.role).where((n) => !n.readBy.contains(who.id)).length;
  List<CampusEvent> get upcoming =>
      [for (final e in events) if (e.start.add(Duration(minutes: (e.hours * 60).round())).isAfter(now)) e]..sort((a, b) => a.start.compareTo(b.start));

  Notice post({required String title, required String body, required String byId, required NoticeKind kind, Set<Role> audience = const {}, bool pinned = false}) {
    final n = Notice(id: campus.nextId('nt'), title: title, body: body, byId: byId, at: now, kind: kind, audience: audience, pinned: pinned, readBy: {byId});
    notices.insert(0, n);
    for (final role in audience.isEmpty ? Role.values : audience) {
      final to = Cast.byRole[role]!;
      if (to == byId) continue;
      campus.inbox.send(to: to, glyph: InboxGlyph.notice, title: title, body: body, link: AppLink(LinkKind.notice, n.id));
    }
    commit();
    return n;
  }

  void read(String noticeId, String personId) {
    if (notice(noticeId).readBy.add(personId)) commit();
  }

  void setPinned(String noticeId, bool pinned) {
    notice(noticeId).pinned = pinned;
    commit();
  }

  void removeNotice(String id) {
    notices.removeWhere((n) => n.id == id);
    commit();
  }

  CampusEvent announce({required String title, required String host, required String about, required String place, required DateTime start, double hours = 2, int seats = 100}) {
    final e = CampusEvent(id: campus.nextId('ev'), title: title, host: host, about: about, place: place, start: start, hours: hours, seats: seats, tone: events.length % 6);
    events.add(e);
    campus.inbox.send(to: Cast.student, glyph: InboxGlyph.event, title: title, body: '$place. Seats are open.', link: AppLink(LinkKind.event, e.id));
    commit();
    return e;
  }

  void toggleGoing(String eventId, String personId) {
    final e = event(eventId);
    if (!e.going.remove(personId) && !e.full) e.going.add(personId);
    commit();
  }

  FoundItem reportFound({required String what, required String place, required String byId, String note = ''}) {
    final f = FoundItem(id: campus.nextId('fd'), what: what, place: place, at: now, byId: byId, tone: found.length % 6, note: note);
    found.insert(0, f);
    commit();
    return f;
  }

  void claim(String id, String personId) {
    final f = foundItem(id)..claimedBy = personId;
    campus.inbox.sendRole(Role.security,
        glyph: InboxGlyph.parcel,
        title: '${campus.people.byId(personId).name} says the ${f.what.toLowerCase()} is theirs',
        body: 'Check and hand it over at the gate.',
        link: AppLink(LinkKind.found, id));
    commit();
  }

  /// Somebody asked for it who is not the owner. It goes back on the shelf.
  void reject(String id) {
    final f = foundItem(id);
    final who = f.claimedBy;
    if (who == null || f.returned) return;
    f.claimedBy = null;
    campus.inbox.send(
        to: who,
        glyph: InboxGlyph.parcel,
        title: 'The ${f.what.toLowerCase()} is not yours',
        body: 'It is back on the shelf. Show the gate something that proves it if you are sure.',
        link: AppLink(LinkKind.found, id));
    commit();
  }

  void handBack(String id) {
    foundItem(id).returned = true;
    commit();
  }

  @override
  void seed() {
    final t = campus.clock.today;
    DateTime at(int day, int hour, [int minute = 0]) => DateTime(t.year, t.month, t.day + day, hour, minute);
    notices
      ..clear()
      ..addAll([
        Notice(id: 'nt-1', title: 'Mid-semester exams start in nine days', body: 'The timetable is final. Hall tickets open in the app once attendance in every course is above 75 percent. If you are short in one course, talk to the teacher this week, not on the day of the exam.', byId: Cast.admin, at: ago(260, from: 8, to: 18), kind: NoticeKind.exam, audience: const {}, pinned: true),
        Notice(id: 'nt-2', title: 'No water in Kaveri House from 11 to 1', body: 'The tank on the east side is being cleaned. Fill a bucket before eleven. The ground-floor taps will keep running.', byId: Cast.warden, at: ago(95), kind: NoticeKind.hostel, audience: const {Role.student, Role.warden, Role.facilities, Role.security}),
        Notice(id: 'nt-3', title: 'The gulmohars are out', body: 'Two hundred and eleven trees are in flower this week. Botany is running a walk at 6:30 every morning from the Clock Tower. Come before the crows do.', byId: Cast.admin, at: ago(1500), kind: NoticeKind.general, audience: const {}),
        Notice(id: 'nt-4', title: 'Library stays open until midnight', body: 'From tonight until the last exam. Bring your card, the side door is locked after ten.', byId: Cast.librarian, at: ago(2900), kind: NoticeKind.general, audience: const {}),
        Notice(id: 'nt-5', title: 'Staff meeting moved to Thursday', body: 'Four o’clock, Clock Tower, second floor. The agenda is the winter timetable.', byId: Cast.admin, at: ago(3300), kind: NoticeKind.general, audience: const {Role.teacher, Role.warden, Role.librarian, Role.accounts, Role.admissions, Role.health}),
      ]);
    events
      ..clear()
      ..addAll([
        CampusEvent(id: 'ev-1', title: 'Monsoon Raga', host: 'Music Society', about: 'Two hours of ragas for the rains, from Megh to Desh. Sit on the floor, bring a shawl.', place: 'Ashoka Auditorium', start: at(1, 18, 30), hours: 2, seats: 320, tone: 0, others: 207, going: {Cast.student}),
        CampusEvent(id: 'ev-2', title: 'Build a kite, lose a kite', host: 'Design Club', about: 'Paper, bamboo and glue at four. Fighting starts at five.', place: 'Palash Grounds', start: at(3, 16), hours: 3, seats: 80, tone: 1, others: 58),
        CampusEvent(id: 'ev-3', title: 'Hackathon: fix the campus', host: 'CS Department', about: 'Twenty-four hours, one real problem from the facilities desk. Food is on us.', place: 'Banyan Block, Lab 3', start: at(5, 9), hours: 24, seats: 60, tone: 2, others: 44),
        CampusEvent(id: 'ev-4', title: 'Inter-hostel cricket final', host: 'Sports Council', about: 'Kaveri against Narmada. Twelve overs a side, floodlights on.', place: 'Palash Grounds', start: at(2, 19), hours: 2.5, seats: 500, tone: 3, others: 341),
        CampusEvent(id: 'ev-5', title: 'Guest lecture: how compilers think', host: 'CS Department', about: 'Dr. Radhika Menon on forty years of making code faster.', place: 'Seminar 1', start: at(0, 17), hours: 1.5, seats: 120, tone: 4, others: 73),
        CampusEvent(id: 'ev-6', title: 'Open mic', host: 'Literary Society', about: 'Poems, stories, stand-up. Three minutes each, no phones.', place: 'Annapurna Canteen terrace', start: at(6, 20), hours: 2, seats: 90, tone: 5, others: 39),
      ]);
    found
      ..clear()
      ..addAll([
        FoundItem(id: 'fd-1', what: 'Steel water bottle', place: 'Banyan 204', at: ago(190), byId: Cast.guard, tone: 1, note: 'Dent near the base, a sticker of a cat.'),
        FoundItem(id: 'fd-2', what: 'Scientific calculator', place: 'Exam Hall 1', at: ago(1300), byId: 'p-babu', tone: 2, note: 'Initials scratched on the back.'),
        FoundItem(id: 'fd-3', what: 'Blue umbrella', place: 'Peepal Library steps', at: ago(1700), byId: Cast.librarian, tone: 4),
        FoundItem(id: 'fd-4', what: 'Bunch of keys', place: 'Palash Grounds', at: ago(4100), byId: Cast.guard, tone: 5, note: 'Four keys, one very old.', claimedBy: 's-22'),
        FoundItem(id: 'fd-5', what: 'Left earbud', place: 'GU 07, back row', at: ago(300), byId: Cast.driver, tone: 0),
      ]);
    notifyListeners();
  }

  @override
  Json toJson() => {
        'notices': [
          for (final n in notices)
            {'id': n.id, 't': n.title, 'b': n.body, 'by': n.byId, 'at': toMs(n.at), 'k': n.kind.name, 'a': [for (final r in n.audience) r.name], 'p': n.pinned, 'r': n.readBy.toList()},
        ],
        'events': [
          for (final e in events)
            {'id': e.id, 't': e.title, 'h': e.host, 'a': e.about, 'p': e.place, 's': toMs(e.start), 'hr': e.hours, 'n': e.seats, 'c': e.tone, 'g': e.going.toList(), 'o': e.others},
        ],
        'found': [
          for (final f in found)
            {'id': f.id, 'w': f.what, 'p': f.place, 'at': toMs(f.at), 'by': f.byId, 'c': f.tone, 'n': f.note, 'cl': f.claimedBy, 'r': f.returned},
        ],
      };

  @override
  void fromJson(Json json) {
    notices
      ..clear()
      ..addAll(listOf(
          json['notices'],
          (j) => Notice(
              id: j['id'] as String,
              title: j['t'] as String,
              body: j['b'] as String,
              byId: j['by'] as String,
              at: fromMs(j['at'])!,
              kind: enumOf(NoticeKind.values, j['k'], NoticeKind.general),
              audience: {for (final r in j['a'] as List) enumOf(Role.values, r, Role.student)},
              pinned: j['p'] as bool,
              readBy: (j['r'] as List).cast<String>().toSet())));
    events
      ..clear()
      ..addAll(listOf(
          json['events'],
          (j) => CampusEvent(
              id: j['id'] as String,
              title: j['t'] as String,
              host: j['h'] as String,
              about: j['a'] as String,
              place: j['p'] as String,
              start: fromMs(j['s'])!,
              hours: (j['hr'] as num).toDouble(),
              seats: j['n'] as int,
              tone: j['c'] as int,
              going: (j['g'] as List).cast<String>().toSet(),
              others: j['o'] as int)));
    found
      ..clear()
      ..addAll(listOf(
          json['found'],
          (j) => FoundItem(
              id: j['id'] as String,
              what: j['w'] as String,
              place: j['p'] as String,
              at: fromMs(j['at'])!,
              byId: j['by'] as String,
              tone: j['c'] as int,
              note: j['n'] as String,
              claimedBy: j['cl'] as String?,
              returned: j['r'] as bool)));
    notifyListeners();
  }
}

class ChatLine {
  ChatLine(this.fromId, this.text, this.at);
  final String fromId;
  final String text;
  final DateTime at;
}

class ChatThread {
  ChatThread({required this.id, required this.members, required this.lines, Map<String, DateTime>? seen}) : seen = seen ?? {};
  final String id;
  final List<String> members;
  final List<ChatLine> lines;
  final Map<String, DateTime> seen;

  String other(String me) => members.firstWhere((m) => m != me, orElse: () => me);
  int unread(String me) {
    final since = seen[me];
    return lines.where((l) => l.fromId != me && (since == null || l.at.isAfter(since))).length;
  }
}

class ChatStore extends CampusStore {
  @override
  String get key => 'chat';

  final List<ChatThread> threads = [];

  /// People typing right now, as `thread:person`.
  final Set<String> typing = {};

  ChatThread thread(String id) => threads.firstWhere((t) => t.id == id);

  /// Conversations of one person, newest first. One without a first line does
  /// not count yet.
  List<ChatThread> of(String personId) =>
      [for (final t in threads) if (t.lines.isNotEmpty && t.members.contains(personId)) t]..sort((a, b) => b.lines.last.at.compareTo(a.lines.last.at));
  int unread(String personId) => of(personId).fold(0, (s, t) => s + (t.unread(personId) > 0 ? 1 : 0));

  /// Finds the conversation between two people, or starts one.
  ChatThread between(String a, String b) {
    for (final t in threads) {
      if (t.members.contains(a) && t.members.contains(b)) return t;
    }
    final t = ChatThread(id: campus.nextId('ch'), members: [a, b], lines: []);
    threads.add(t);
    return t;
  }

  void send(String threadId, String fromId, String text) {
    final t = thread(threadId);
    t.lines.add(ChatLine(fromId, text, now));
    t.seen[fromId] = now;
    typing.remove('$threadId:$fromId');
    final to = t.other(fromId);
    campus.inbox.send(
        to: to,
        glyph: InboxGlyph.notice,
        title: campus.people.byId(fromId).styled,
        body: text,
        link: AppLink(LinkKind.thread, threadId));
    commit();
  }

  void setTyping(String threadId, String personId, {required bool on}) {
    on ? typing.add('$threadId:$personId') : typing.remove('$threadId:$personId');
    notifyListeners();
  }

  void markSeen(String threadId, String personId) {
    final t = thread(threadId);
    if (t.unread(personId) == 0) return;
    t.seen[personId] = now;
    commit();
  }

  @override
  void seed() {
    ChatThread chat(String id, String a, String b, List<(String, DateTime, String)> lines) => ChatThread(
          id: id,
          members: [a, b],
          lines: [for (final (who, at, text) in lines) ChatLine(who, text, at)],
          seen: {lines.last.$1: lines.last.$2},
        );
    final t = campus.clock.today;
    DateTime lastEvening(int minute) => DateTime(t.year, t.month, t.day - 1, 19, minute);
    typing.clear();
    threads
      ..clear()
      ..addAll([
        chat('ch-1', Cast.guardian, Cast.teacher, [
          (Cast.guardian, lastEvening(10), 'Good evening. Ira says probability is going badly. Is there anything we can do at home?'),
          (Cast.teacher, lastEvening(42), 'Good evening. The basics are fine. It is the homework that comes late.'),
          (Cast.teacher, lastEvening(43), 'Ten quiet minutes on it every evening would help more than a tutor.'),
          (Cast.guardian, lastEvening(58), 'That we can do. Thank you.'),
        ]),
        chat('ch-2', Cast.student, Cast.teacher, [
          (Cast.student, ago(330), 'Ma’am, may I use an array for the stack machine, or does it have to be a linked list?'),
          (Cast.teacher, ago(310), 'Either. Tell me why you chose it and you get the mark.'),
        ]),
        chat('ch-3', Cast.student, Cast.warden, [
          (Cast.warden, ago(65), 'Ira, the electrician is coming for your fan after lunch. Is someone in the room?'),
        ]),
        chat('ch-4', Cast.warden, Cast.guard, [
          (Cast.guard, ago(140), 'One student is past the time on the pass. GP on file. Shall I call?'),
          (Cast.warden, ago(132), 'I will call the guardian. Please note it in the book.'),
          (Cast.guard, ago(130), 'Noted.'),
        ]),
        chat('ch-5', Cast.admin, Cast.teacher, [
          (Cast.admin, ago(800), 'Could you take one of Dr. Nusrat’s classes this week?'),
        ]),
        chat('ch-6', Cast.cook, Cast.warden, [
          (Cast.cook, ago(210), 'Dinner count is up by twenty tonight. Is there a match?'),
          (Cast.warden, ago(200), 'Yes, the final is on. Please keep some food until ten.'),
        ]),
        chat('ch-7', Cast.fixer, Cast.warden, [
          (Cast.fixer, ago(95), 'Fan capacitor for 206 is in stock. I can be there by two.'),
        ]),
        chat('ch-8', Cast.accounts, Cast.guardian, [
          (Cast.accounts, ago(2900), 'The mess fee for this quarter is open. You can pay it in two parts if that helps.'),
          (Cast.guardian, ago(2860), 'One payment is fine. I will do it this week.'),
        ]),
        chat('ch-9', Cast.admissions, Cast.admin, [
          (Cast.admissions, ago(420), 'Design has nine seats left and eleven offers out. Shall I pause?'),
          (Cast.admin, ago(400), 'Let the offers run. Two always go elsewhere.'),
        ]),
        chat('ch-10', Cast.driver, Cast.guard, [
          (Cast.driver, ago(50), 'Lake Road is dug up. I will leave by Palash Gate, please keep it open.'),
          (Cast.guard, ago(48), 'Open. Drive safely.'),
        ]),
        chat('ch-11', Cast.doctor, Cast.warden, [
          (Cast.doctor, ago(100), 'Sending one student back with a day of rest. Please keep food in the room.'),
          (Cast.warden, ago(92), 'Done. Thank you, doctor.'),
        ]),
        chat('ch-12', Cast.librarian, Cast.student, [
          (Cast.librarian, ago(1600), 'Your algorithms book is due soon and two people have asked about it.'),
        ]),
      ]);
    notifyListeners();
  }

  @override
  Json toJson() => {
        'all': [
          for (final t in threads)
            {
              'id': t.id,
              'm': t.members,
              'l': [for (final l in t.lines) [l.fromId, l.text, toMs(l.at)]],
              's': {for (final e in t.seen.entries) e.key: toMs(e.value)},
            },
        ],
      };

  @override
  void fromJson(Json json) {
    typing.clear();
    threads
      ..clear()
      ..addAll(listOf(
          json['all'],
          (j) => ChatThread(
                id: j['id'] as String,
                members: (j['m'] as List).cast<String>(),
                lines: [for (final l in j['l'] as List) ChatLine(l[0] as String, l[1] as String, fromMs(l[2])!)],
                seen: {for (final e in (j['s'] as Map).entries) e.key as String: fromMs(e.value)!},
              )));
    notifyListeners();
  }
}

enum PaperKind {
  bonafide('Bonafide certificate', 'Proof that you study here'),
  transcript('Transcript', 'Grades for every term so far'),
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
        title: '${campus.people.byId(studentId).name} needs a ${kind.label.toLowerCase()}',
        body: why,
        link: AppLink(LinkKind.paper, p.id));
    commit();
    return p;
  }

  /// Takes back a request the registrar has not answered.
  void withdraw(String id) {
    all.removeWhere((p) => p.id == id && p.status == PaperStatus.asked);
    commit();
  }

  /// Seals the paper, or says no and why.
  void decide(String id, {required bool seal, String? reason}) {
    final p = byId(id)
      ..status = seal ? PaperStatus.sealed : PaperStatus.refused
      ..declineReason = seal ? null : reason
      ..decidedAt = now;
    campus.inbox.send(
        to: p.studentId,
        glyph: InboxGlyph.paper,
        title: seal ? '${p.kind.label} is ready' : '${p.kind.label} was refused',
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

/// Focus sessions. Each finished one plants a tree in the student's grove.
class GroveStore extends CampusStore {
  @override
  String get key => 'grove';

  /// (minutes, finished at, course code or empty)
  final List<(int, DateTime, String)> trees = [];

  /// The session that is running: (minutes, started at, course code or empty).
  /// It is saved, so the tree goes on growing while the app is closed.
  (int, DateTime, String)? growing;

  /// When the tree that is growing will be done.
  DateTime? get doneAt => growing?.$2.add(Duration(minutes: growing!.$1));

  int get minutesToday => trees.where((t) => sameDay(t.$2, now)).fold(0, (s, t) => s + t.$1);
  int get minutesTotal => trees.fold(0, (s, t) => s + t.$1);

  /// Days in a row with at least one tree, today included if there is one.
  int get streak {
    var n = 0;
    var d = dateOnly(now);
    if (!trees.any((t) => sameDay(t.$2, d))) d = DateTime(d.year, d.month, d.day - 1);
    while (trees.any((t) => sameDay(t.$2, d))) {
      n++;
      d = DateTime(d.year, d.month, d.day - 1);
    }
    return n;
  }

  void begin(int minutes, String code) {
    growing = (minutes, now, code);
    commit();
  }

  void giveUp() {
    growing = null;
    commit();
  }

  /// Puts the tree that was growing into the grove.
  void finish() {
    if (growing case (final minutes, final from, final code)?) {
      final done = from.add(Duration(minutes: minutes));
      growing = null;
      trees.add((minutes, done.isBefore(now) ? done : now, code));
      commit();
    }
  }

  /// Does so for a tree nobody is watching, once its time is over.
  void ripen() {
    if (doneAt case final at? when !at.isAfter(now)) finish();
  }

  void plant(int minutes, String code) {
    trees.add((minutes, now, code));
    commit();
  }

  @override
  void seed() {
    trees.clear();
    growing = null;
    final t = campus.clock.today;
    const plan = [(6, 25, 'MA202'), (5, 45, 'CS201'), (4, 25, 'CS203'), (4, 25, 'CS201'), (3, 50, 'HS204'), (2, 25, 'CS205'), (2, 45, 'CS201'), (1, 25, 'MA202'), (1, 25, 'MA202')];
    for (final (i, (day, min, code)) in plan.indexed) {
      trees.add((min, DateTime(t.year, t.month, t.day - day, 18 + i % 4, i * 7 % 60), code));
    }
    notifyListeners();
  }

  @override
  Json toJson() => {
        't': [for (final t in trees) [t.$1, toMs(t.$2), t.$3]],
        if (growing case (final minutes, final from, final code)?) 'g': [minutes, toMs(from), code],
      };

  @override
  void fromJson(Json json) {
    trees
      ..clear()
      ..addAll([for (final t in json['t'] as List) (t[0] as int, fromMs(t[1])!, t[2] as String)]);
    growing = switch (json['g']) {
      [final int minutes, final int from, final String code] => (minutes, fromMs(from)!, code),
      _ => null,
    };
    notifyListeners();
    ripen();
  }
}
