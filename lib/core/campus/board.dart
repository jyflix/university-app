import '../fmt.dart';
import 'inbox.dart';
import 'link.dart';
import 'people.dart';
import 'store.dart';

enum NoticeKind {
  general('General'),
  classes('Classes'),
  exam('Exams'),
  hostel('Hostel'),
  event('Events'),
  urgent('Urgent');

  const NoticeKind(this.label);
  final String label;
}

class Notice {
  Notice({
    required this.id,
    required this.title,
    required this.body,
    required this.byId,
    required this.at,
    required this.kind,
    required this.audience,
    this.floor,
    this.section,
    this.pinned = false,
    this.deed,
    Set<String>? readBy,
  }) : readBy = readBy ?? {};
  final String id;
  final String title;
  String body;
  final String byId;
  final DateTime at;
  final NoticeKind kind;

  /// Empty means everyone.
  final Set<Role> audience;

  /// Of the students and their guardians, only those of this floor of the
  /// hostel. Null means all of them.
  final int? floor;

  /// Of the students and their guardians, only those of this section.
  final String? section;
  bool pinned;

  /// What to do about it, by the name it has in the search: `Order food`.
  /// Whoever can do that gets a button.
  final String? deed;
  final Set<String> readBy;
}

class CampusEvent {
  CampusEvent({
    required this.id,
    required this.title,
    required this.host,
    required this.about,
    required this.place,
    required this.start,
    required this.hours,
    required this.seats,
    required this.tone,
    this.byId,
    Set<String>? going,
    Set<String>? inside,
    this.others = 0,
  }) : going = going ?? {},
       inside = inside ?? {};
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

  /// Whoever put the poster up and may take it down.
  final String? byId;
  final Set<String> going;

  /// Those of them whose ticket was torn at the door.
  final Set<String> inside;

  /// People going who are not in the directory.
  final int others;

  DateTime get end => start.add(Duration(minutes: (hours * 60).round()));
  int get count => going.length + others;
  bool get full => count >= seats;
}

class FoundItem {
  FoundItem({
    required this.id,
    required this.what,
    required this.place,
    required this.at,
    required this.byId,
    required this.tone,
    this.note = '',
    this.claimedBy,
    Set<String>? denied,
    this.returned = false,
  }) : denied = denied ?? {};
  final String id;
  final String what;
  final String place;
  final DateTime at;
  final String byId;
  final int tone;
  final String note;
  String? claimedBy;

  /// Who asked for it and could not prove that it is theirs.
  final Set<String> denied;
  bool returned;
}

/// Something somebody misses. They hear it as soon as one is handed in.
class LostNote {
  LostNote({required this.what, required this.words, required this.byId, required this.at});

  /// `Umbrella`
  final String what;

  /// What a finder may call it, in small letters.
  final List<String> words;
  final String byId;
  final DateTime at;

  bool fits(FoundItem f) => words.any(f.what.toLowerCase().contains);
}

/// The notice board, the events wall and the lost-and-found shelf.
class BoardStore extends CampusStore {
  @override
  String get key => 'board';

  final List<Notice> notices = [];
  final List<CampusEvent> events = [];
  final List<FoundItem> found = [];
  final List<LostNote> lost = [];

  Notice notice(String id) => notices.firstWhere((n) => n.id == id);
  CampusEvent event(String id) => events.firstWhere((e) => e.id == id);
  FoundItem foundItem(String id) => found.firstWhere((f) => f.id == id);

  bool reaches(Notice n, Person who) {
    if (n.audience.isNotEmpty && !n.audience.contains(who.role)) return false;
    if (who.role != Role.student && who.role != Role.guardian) return true;
    final student = who.role == Role.student ? who : campus.people.find(who.wardId);
    if (n.section != null && student?.section != n.section) return false;
    return n.floor == null || (student?.room?.startsWith('${n.floor}') ?? false);
  }

  /// Notices for [who], pinned first, then newest.
  List<Notice> noticesFor(Person who) => [
    for (final n in notices)
      if (reaches(n, who)) n,
  ]..sort((a, b) => a.pinned != b.pinned ? (a.pinned ? -1 : 1) : b.at.compareTo(a.at));
  int unreadNotices(Person who) => noticesFor(who).where((n) => !n.readBy.contains(who.id)).length;
  List<CampusEvent> get upcoming => [
    for (final e in events)
      if (e.end.isAfter(now)) e,
  ]..sort((a, b) => a.start.compareTo(b.start));

  Notice post({
    required String title,
    required String body,
    required String byId,
    required NoticeKind kind,
    Set<Role> audience = const {},
    int? floor,
    String? section,
    bool pinned = false,
    String? deed,
  }) {
    final n = Notice(
      id: campus.nextId('nt'),
      title: title,
      body: body,
      byId: byId,
      at: now,
      kind: kind,
      audience: audience,
      floor: floor,
      section: section,
      pinned: pinned,
      deed: deed,
      readBy: {byId},
    );
    notices.insert(0, n);
    for (final role in audience.isEmpty ? Role.values : audience) {
      final to = Cast.byRole[role]!;
      if (to == byId || !reaches(n, campus.people.byId(to))) continue;
      campus.inbox.send(
        to: to,
        glyph: InboxGlyph.notice,
        title: title,
        body: body,
        link: AppLink(LinkKind.notice, n.id),
      );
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

  /// Writes something else on a notice that hangs already.
  void rewrite(String id, String body) {
    final n = notices.where((n) => n.id == id).firstOrNull;
    if (n == null) return;
    n.body = body;
    commit();
  }

  /// Takes a notice down. Whoever has not read about it yet need not.
  void removeNotice(String id) {
    notices.removeWhere((n) => n.id == id);
    campus.inbox.forget(AppLink(LinkKind.notice, id));
    commit();
  }

  CampusEvent announce({
    required String title,
    required String host,
    required String about,
    required String place,
    required DateTime start,
    required String by,
    double hours = 2,
    int seats = 100,
  }) {
    final e = CampusEvent(
      id: campus.nextId('ev'),
      title: title,
      host: host,
      about: about,
      place: place,
      start: start,
      hours: hours,
      seats: seats,
      tone: events.length % 6,
      byId: by,
    );
    events.add(e);
    if (by != Cast.student) {
      campus.inbox.send(
        to: Cast.student,
        glyph: InboxGlyph.event,
        title: title,
        body: '${Fmt.dayTime(start, now)}, $place. Seats are open.',
        link: AppLink(LinkKind.event, e.id),
      );
    }
    commit();
    return e;
  }

  /// The poster comes down, and whoever has a ticket hears why nobody opens.
  void callOff(String eventId) {
    final e = events.where((e) => e.id == eventId).firstOrNull;
    if (e == null) return;
    events.remove(e);
    for (final id in e.going) {
      if (id == e.byId) continue;
      campus.inbox.markSeen(id, AppLink(LinkKind.event, e.id));
      campus.inbox.send(
        to: id,
        glyph: InboxGlyph.event,
        title: '${e.title} is called off',
        body:
            'It was planned for ${Fmt.dayTimeIn(e.start, now)}. Your ticket is not needed any more.',
        link: const AppLink(LinkKind.event),
      );
    }
    commit();
  }

  /// A ticket that was torn at the door cannot be given back.
  void toggleGoing(String eventId, String personId) {
    final e = event(eventId);
    if (e.inside.contains(personId)) return;
    if (!e.going.remove(personId) && !e.full) e.going.add(personId);
    commit();
  }

  /// Tears a ticket at the door. Only one that was not torn before lets
  /// somebody in.
  void admit(String eventId, String personId) {
    final e = event(eventId);
    if (!e.going.contains(personId) || !e.inside.add(personId)) return;
    campus.inbox.send(
      to: personId,
      glyph: InboxGlyph.event,
      title: 'You are in',
      body:
          '${e.title}, ${e.place}. ${e.start.isAfter(now) ? 'It starts at ${Fmt.time(e.start)}.' : 'It has begun.'}',
      link: AppLink(LinkKind.event, eventId),
    );
    commit();
  }

  FoundItem reportFound({
    required String what,
    required String place,
    required String byId,
    String note = '',
  }) {
    final f = FoundItem(
      id: campus.nextId('fd'),
      what: what,
      place: place,
      at: now,
      byId: byId,
      tone: found.length % 6,
      note: note,
    );
    found.insert(0, f);
    if (byId != Cast.guard) {
      _tellAbout(
        f,
        Cast.guard,
        '${campus.people.byId(byId).first} found: ${Fmt.inside(what)}',
        'At $place. They bring it to the gate.',
      );
    }
    for (final n in lost) {
      if (n.byId != byId && n.fits(f)) {
        _tellAbout(f, n.byId, 'Is this what you miss?', '$what, found at $place. Take a look.');
      }
    }
    commit();
    return f;
  }

  void _tellAbout(FoundItem f, String to, String title, String body) => campus.inbox.send(
    to: to,
    glyph: InboxGlyph.parcel,
    title: title,
    body: body,
    link: AppLink(LinkKind.found, f.id),
  );

  /// Somebody misses something that is not on the shelf.
  void miss(String personId, {required String what, required List<String> words}) {
    if (lost.any((n) => n.byId == personId && n.what == what)) return;
    lost.insert(0, LostNote(what: what, words: words, byId: personId, at: now));
    commit();
  }

  /// It turned up, or they gave up on it.
  void stopLooking(String personId, String what) {
    lost.removeWhere((n) => n.byId == personId && n.what == what);
    commit();
  }

  /// Whoever asks first is asked for a proof first.
  void claim(String id, String personId) {
    final f = foundItem(id);
    if (f.claimedBy != null || f.returned) return;
    f.claimedBy = personId;
    campus.inbox.sendRole(
      Role.security,
      glyph: InboxGlyph.parcel,
      title: '${campus.people.byId(personId).name} asks for the ${Fmt.inside(f.what)}',
      body: 'Check and hand it over at the gate.',
      link: AppLink(LinkKind.found, id),
    );
    commit();
  }

  /// Somebody asked for it who is not the owner. It goes back on the shelf.
  void reject(String id) {
    final f = foundItem(id);
    final who = f.claimedBy;
    if (who == null || f.returned) return;
    f
      ..claimedBy = null
      ..denied.add(who);
    _tellAbout(
      f,
      who,
      'Not your ${Fmt.inside(f.what)}',
      'It is back on the shelf. Show the gate something that proves it if you are sure.',
    );
    commit();
  }

  /// It goes home. Its owner stops looking for it, and whoever handed it in
  /// hears that it was worth the way.
  void handBack(String id) {
    final f = foundItem(id), owner = f.claimedBy;
    if (owner == null || f.returned) return;
    f.returned = true;
    lost.removeWhere((n) => n.byId == owner && n.fits(f));
    _tellAbout(f, owner, 'It is back with you', '${f.what}, handed over at the gate.');
    if (f.byId != owner && f.byId != Cast.guard) {
      _tellAbout(
        f,
        f.byId,
        'What you found went home',
        '${f.what}. The owner has it back. Thank you for handing it in.',
      );
    }
    commit();
  }

  /// The day of the example week on which the tank of the hostel is cleaned.
  DateTime get waterOff => dayPlus(now, now.hour < 9 ? 0 : 1);

  @override
  void seed() {
    final t = campus.clock.today;
    DateTime at(int day, int hour, [int minute = 0]) =>
        DateTime(t.year, t.month, t.day + day, hour, minute);
    final dry = waterOff;
    notices
      ..clear()
      ..addAll([
        Notice(
          id: 'nt-1',
          title: 'Mid-semester exams start on ${Fmt.date(campus.exams.exams.first.start)}',
          body: 'The timetable is final. It takes 75 percent attendance in a course to sit its exam, and your hall ticket keeps count. If you are short in one, talk to the teacher this week, not on the day of the exam.',
          byId: Cast.admin,
          at: ago(260, from: 8, to: 18),
          kind: NoticeKind.exam,
          audience: const {},
          pinned: true,
        ),
        Notice(
          id: 'nt-2',
          title: 'No water in Kaveri House on ${Fmt.weekday(dry)}',
          body: 'From 11 to 1 the tank on the east side is being cleaned. Fill a bucket before eleven. The ground-floor taps will keep running.',
          byId: Cast.warden,
          at: ago(95),
          kind: NoticeKind.hostel,
          audience: const {Role.student, Role.warden, Role.facilities, Role.security},
        ),
        Notice(
          id: 'nt-3',
          title: 'The gulmohars are out',
          body: 'Two hundred and eleven trees are in flower this week. Botany is running a walk at 6:30 every morning from the Clock Tower. Come before the crows do.',
          byId: Cast.admin,
          at: ago(1500),
          kind: NoticeKind.general,
          audience: const {},
        ),
        Notice(
          id: 'nt-4',
          title: 'Library stays open all night',
          body: 'From tonight until the last exam. Bring your card, the side door is locked after ten.',
          byId: Cast.librarian,
          at: ago(2900),
          kind: NoticeKind.general,
          audience: const {},
        ),
        Notice(
          id: 'nt-5',
          title: 'Staff meeting moved to Thursday',
          body: 'Four o’clock, Clock Tower, second floor. The agenda is the winter timetable.',
          byId: Cast.admin,
          at: ago(3300),
          kind: NoticeKind.general,
          audience: const {
            Role.teacher,
            Role.warden,
            Role.librarian,
            Role.accounts,
            Role.admissions,
            Role.health,
          },
        ),
      ]);
    // Whoever wrote one knows what it says.
    for (final n in notices) {
      n.readBy.add(n.byId);
    }
    events
      ..clear()
      ..addAll([
        CampusEvent(
          id: 'ev-1',
          title: 'Monsoon Raga',
          host: 'Music Society',
          about: 'Two hours of ragas for the rains, from Megh to Desh. Sit on the floor, bring a shawl.',
          place: 'Ashoka Auditorium',
          start: at(1, 18, 30),
          hours: 2,
          seats: 320,
          tone: 0,
          others: 207,
          going: {Cast.student},
        ),
        CampusEvent(
          id: 'ev-2',
          title: 'Build a kite, lose a kite',
          host: 'Design Club',
          about: 'Paper, bamboo and glue at four. Fighting starts at five.',
          place: 'Palash Grounds',
          start: at(3, 16),
          hours: 3,
          seats: 80,
          tone: 1,
          others: 58,
        ),
        CampusEvent(
          id: 'ev-3',
          title: 'Hackathon: fix the campus',
          host: 'CS Department',
          about: 'Twenty-four hours, one real problem from the facilities desk. Food is on us.',
          place: 'Banyan Block, Lab 3',
          start: at(5, 9),
          hours: 24,
          seats: 60,
          tone: 2,
          others: 44,
        ),
        CampusEvent(
          id: 'ev-4',
          title: 'Inter-hostel cricket final',
          host: 'Sports Council',
          about: 'Kaveri against Narmada. Twelve overs a side, floodlights on.',
          place: 'Palash Grounds',
          start: at(2, 19),
          hours: 2.5,
          seats: 500,
          tone: 3,
          others: 341,
        ),
        CampusEvent(
          id: 'ev-5',
          title: 'Guest lecture: how compilers think',
          host: 'CS Department',
          about: 'Dr. Radhika Menon on forty years of making code faster.',
          place: 'Seminar 1',
          start: at(0, 17),
          hours: 1.5,
          seats: 120,
          tone: 4,
          others: 73,
        ),
        CampusEvent(
          id: 'ev-6',
          title: 'Open mic',
          host: 'Literary Society',
          about: 'Poems, stories, stand-up. Three minutes each, no phones.',
          place: 'Annapurna Canteen terrace',
          start: at(6, 20),
          hours: 2,
          seats: 90,
          tone: 5,
          others: 39,
        ),
      ]);
    lost.clear();
    found
      ..clear()
      ..addAll([
        FoundItem(
          id: 'fd-1',
          what: 'Steel water bottle',
          place: 'Banyan 204',
          at: ago(190),
          byId: Cast.guard,
          tone: 1,
          note: 'Dent near the base, a sticker of a cat.',
        ),
        FoundItem(
          id: 'fd-2',
          what: 'Scientific calculator',
          place: 'Exam Hall 1',
          at: ago(1300),
          byId: 'p-babu',
          tone: 2,
          note: 'Initials scratched on the back.',
        ),
        FoundItem(
          id: 'fd-3',
          what: 'Blue umbrella',
          place: 'Peepal Library steps',
          at: ago(1700),
          byId: Cast.librarian,
          tone: 4,
        ),
        FoundItem(
          id: 'fd-4',
          what: 'Bunch of keys',
          place: 'Palash Grounds',
          at: ago(4100),
          byId: Cast.guard,
          tone: 5,
          note: 'Four keys, one very old.',
          claimedBy: 's-22',
        ),
        FoundItem(
          id: 'fd-5',
          what: 'Left earbud',
          place: 'GU 07, back row',
          at: ago(300),
          byId: Cast.driver,
          tone: 0,
        ),
      ]);
    notifyListeners();
  }

  @override
  Json toJson() => {
    'notices': [
      for (final n in notices)
        {
          'id': n.id,
          't': n.title,
          'b': n.body,
          'by': n.byId,
          'at': toMs(n.at),
          'k': n.kind.name,
          'a': [for (final r in n.audience) r.name],
          'f': n.floor,
          's': n.section,
          'p': n.pinned,
          'd': n.deed,
          'r': n.readBy.toList(),
        },
    ],
    'events': [
      for (final e in events)
        {
          'id': e.id,
          't': e.title,
          'h': e.host,
          'a': e.about,
          'p': e.place,
          's': toMs(e.start),
          'hr': e.hours,
          'n': e.seats,
          'c': e.tone,
          'by': e.byId,
          'g': e.going.toList(),
          'i': e.inside.toList(),
          'o': e.others,
        },
    ],
    'found': [
      for (final f in found)
        {
          'id': f.id,
          'w': f.what,
          'p': f.place,
          'at': toMs(f.at),
          'by': f.byId,
          'c': f.tone,
          'n': f.note,
          'cl': f.claimedBy,
          'dn': f.denied.toList(),
          'r': f.returned,
        },
    ],
    'lost': [
      for (final n in lost) {'w': n.what, 'ws': n.words, 'by': n.byId, 'at': toMs(n.at)},
    ],
  };

  @override
  void fromJson(Json json) {
    notices
      ..clear()
      ..addAll(
        listOf(
          json['notices'],
          (j) => Notice(
            id: j['id'] as String,
            title: j['t'] as String,
            body: j['b'] as String,
            byId: j['by'] as String,
            at: fromMs(j['at'])!,
            kind: enumOf(NoticeKind.values, j['k'], NoticeKind.general),
            audience: {for (final r in j['a'] as List) enumOf(Role.values, r, Role.student)},
            floor: j['f'] as int?,
            section: j['s'] as String?,
            pinned: j['p'] as bool,
            deed: j['d'] as String?,
            readBy: (j['r'] as List).cast<String>().toSet(),
          ),
        ),
      );
    events
      ..clear()
      ..addAll(
        listOf(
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
            byId: j['by'] as String?,
            going: (j['g'] as List).cast<String>().toSet(),
            inside: (j['i'] as List).cast<String>().toSet(),
            others: j['o'] as int,
          ),
        ),
      );
    found
      ..clear()
      ..addAll(
        listOf(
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
            denied: (j['dn'] as List).cast<String>().toSet(),
            returned: j['r'] as bool,
          ),
        ),
      );
    lost
      ..clear()
      ..addAll(
        listOf(
          json['lost'],
          (j) => LostNote(
            what: j['w'] as String,
            words: (j['ws'] as List).cast<String>(),
            byId: j['by'] as String,
            at: fromMs(j['at'])!,
          ),
        ),
      );
    notifyListeners();
  }
}
