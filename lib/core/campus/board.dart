import '../fmt.dart';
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
  Notice({required this.id, required this.title, required this.body, required this.byId, required this.at, required this.kind, required this.audience, this.pinned = false, this.deed, Set<String>? readBy})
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

  /// What to do about it, by the name it has in the search: `Order food`.
  /// Whoever can do that gets a button.
  final String? deed;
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

  Notice post({required String title, required String body, required String byId, required NoticeKind kind, Set<Role> audience = const {}, bool pinned = false, String? deed}) {
    final n = Notice(id: campus.nextId('nt'), title: title, body: body, byId: byId, at: now, kind: kind, audience: audience, pinned: pinned, deed: deed, readBy: {byId});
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
        title: '${campus.people.byId(personId).name} asks for the ${Fmt.inside(f.what)}',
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
        title: 'Not your ${Fmt.inside(f.what)}',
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
    final dry = at(now.hour < 9 ? 0 : 1, 11);
    notices
      ..clear()
      ..addAll([
        Notice(id: 'nt-1', title: 'Mid-semester exams start on ${Fmt.date(campus.exams.exams.first.start)}', body: 'The timetable is final. Hall tickets open in the app once attendance in every course is above 75 percent. If you are short in one course, talk to the teacher this week, not on the day of the exam.', byId: Cast.admin, at: ago(260, from: 8, to: 18), kind: NoticeKind.exam, audience: const {}, pinned: true),
        Notice(id: 'nt-2', title: 'No water in Kaveri House on ${Fmt.weekday(dry)}', body: 'From 11 to 1 the tank on the east side is being cleaned. Fill a bucket before eleven. The ground-floor taps will keep running.', byId: Cast.warden, at: ago(95), kind: NoticeKind.hostel, audience: const {Role.student, Role.warden, Role.facilities, Role.security}),
        Notice(id: 'nt-3', title: 'The gulmohars are out', body: 'Two hundred and eleven trees are in flower this week. Botany is running a walk at 6:30 every morning from the Clock Tower. Come before the crows do.', byId: Cast.admin, at: ago(1500), kind: NoticeKind.general, audience: const {}),
        Notice(id: 'nt-4', title: 'Library stays open all night', body: 'From tonight until the last exam. Bring your card, the side door is locked after ten.', byId: Cast.librarian, at: ago(2900), kind: NoticeKind.general, audience: const {}),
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
            {'id': n.id, 't': n.title, 'b': n.body, 'by': n.byId, 'at': toMs(n.at), 'k': n.kind.name, 'a': [for (final r in n.audience) r.name], 'p': n.pinned, 'd': n.deed, 'r': n.readBy.toList()},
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
              deed: j['d'] as String?,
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
