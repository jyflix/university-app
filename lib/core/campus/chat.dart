import 'inbox.dart';
import 'link.dart';
import 'people.dart';
import 'store.dart';

/// One message in a conversation.
class ChatLine {
  ChatLine(this.fromId, this.text, this.at, {this.about});
  final String fromId;
  final String text;
  final DateTime at;

  /// Something in the app that the message is about. It is shown as a slip under
  /// the text.
  final AppLink? about;
}

/// A conversation between two people. [seen] holds when each of them last
/// looked at it, by person id.
class ChatThread {
  ChatThread({
    required this.id,
    required this.members,
    required this.lines,
    Map<String, DateTime>? seen,
  }) : seen = seen ?? {};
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

/// All conversations. Everybody can write to everybody.
///
/// A message also goes to the inbox of the other person ([Campus.inbox]). When
/// that is somebody nobody can sign in as, the live campus lets them type and
/// write back.
class ChatStore extends CampusStore {
  @override
  String get key => 'chat';

  final List<ChatThread> threads = [];

  /// People typing right now, as `thread:person`.
  final Set<String> typing = {};

  ChatThread thread(String id) => threads.firstWhere((t) => t.id == id);

  /// Conversations of one person, the one with the newest message first. Those
  /// without any message are left out.
  List<ChatThread> of(String personId) => [
    for (final t in threads)
      if (t.lines.isNotEmpty && t.members.contains(personId)) t,
  ]..sort((a, b) => b.lines.last.at.compareTo(a.lines.last.at));

  /// How many conversations have something new for [personId].
  int unread(String personId) =>
      of(personId).fold(0, (s, t) => s + (t.unread(personId) > 0 ? 1 : 0));

  /// Finds the conversation between two people, or starts one.
  ChatThread between(String a, String b) {
    for (final t in threads) {
      if (t.members.contains(a) && t.members.contains(b)) return t;
    }
    final t = ChatThread(id: campus.nextId('ch'), members: [a, b], lines: []);
    threads.add(t);
    return t;
  }

  void send(String threadId, String fromId, String text, {AppLink? about}) {
    final t = thread(threadId);
    t.lines.add(ChatLine(fromId, text, now, about: about));
    t.seen[fromId] = now;
    typing.remove('$threadId:$fromId');
    final to = t.other(fromId);
    campus.inbox.send(
      to: to,
      glyph: InboxGlyph.notice,
      title: campus.people.byId(fromId).styled,
      body: text,
      link: AppLink(LinkKind.thread, threadId),
    );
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
    ChatThread chat(String id, String a, String b, List<(String, DateTime, String)> lines) =>
        ChatThread(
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
          (
            Cast.guardian,
            lastEvening(10),
            'Good evening. Ira says probability is going badly. Is there anything we can do at home?',
          ),
          (
            Cast.teacher,
            lastEvening(42),
            'Good evening. The basics are fine. It is the homework that comes late.',
          ),
          (
            Cast.teacher,
            lastEvening(43),
            'Ten quiet minutes on it every evening would help more than a tutor.',
          ),
          (Cast.guardian, lastEvening(58), 'That we can do. Thank you.'),
        ]),
        chat('ch-2', Cast.student, Cast.teacher, [
          (
            Cast.student,
            ago(330),
            'Ma’am, may I use an array for the stack machine, or does it have to be a linked list?',
          ),
          (Cast.teacher, ago(310), 'Either. Tell me why you chose it and you get the mark.'),
        ]),
        chat('ch-3', Cast.student, Cast.warden, [
          (
            Cast.warden,
            ago(65),
            'Ira, the electrician is coming for your fan after lunch. Is someone in the room?',
          ),
        ]),
        chat('ch-4', Cast.warden, Cast.guard, [
          (
            Cast.guard,
            ago(140),
            'One student is past the time on the pass. GP on file. Shall I call?',
          ),
          (Cast.warden, ago(132), 'I will call the guardian. Please note it in the book.'),
          (Cast.guard, ago(130), 'Noted.'),
        ]),
        chat('ch-5', Cast.admin, Cast.teacher, [
          (Cast.admin, ago(800), 'Could you take one of Dr. Nalini’s classes this week?'),
        ]),
        chat('ch-6', Cast.cook, Cast.warden, [
          (Cast.cook, ago(210), 'Dinner count is up by twenty tonight. Is there a match?'),
          (Cast.warden, ago(200), 'Yes, the final is on. Please keep some food until ten.'),
        ]),
        chat('ch-7', Cast.fixer, Cast.warden, [
          (Cast.fixer, ago(95), 'Fan capacitor for 206 is in stock. I can be there by two.'),
        ]),
        chat('ch-8', Cast.accounts, Cast.guardian, [
          (
            Cast.accounts,
            ago(2900),
            'The mess fee for this quarter is open. You can pay it in two parts if that helps.',
          ),
          (Cast.guardian, ago(2860), 'One payment is fine. I will do it this week.'),
        ]),
        chat('ch-9', Cast.admissions, Cast.admin, [
          (
            Cast.admissions,
            ago(420),
            'Design has nine seats left and eleven offers out. Shall I pause?',
          ),
          (Cast.admin, ago(400), 'Let the offers run. Two always go elsewhere.'),
        ]),
        chat('ch-10', Cast.driver, Cast.guard, [
          (
            Cast.driver,
            ago(50),
            'Lake Road is dug up. I will leave by Palash Gate, please keep it open.',
          ),
          (Cast.guard, ago(48), 'Open. Drive safely.'),
        ]),
        chat('ch-11', Cast.doctor, Cast.warden, [
          (
            Cast.doctor,
            ago(100),
            'Sending one student back with a day of rest. Please keep food in the room.',
          ),
          (Cast.warden, ago(92), 'Done. Thank you, doctor.'),
        ]),
        chat('ch-12', Cast.librarian, Cast.student, [
          (
            Cast.librarian,
            ago(1600),
            'Your algorithms book is due soon and two people have asked about it.',
          ),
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
          'l': [
            for (final l in t.lines)
              [l.fromId, l.text, toMs(l.at), if (l.about != null) '${l.about}'],
          ],
          's': {for (final e in t.seen.entries) e.key: toMs(e.value)},
        },
    ],
  };

  @override
  void fromJson(Json json) {
    typing.clear();
    threads
      ..clear()
      ..addAll(
        listOf(
          json['all'],
          (j) => ChatThread(
            id: j['id'] as String,
            members: (j['m'] as List).cast<String>(),
            lines: [
              for (final l in j['l'] as List)
                ChatLine(
                  l[0] as String,
                  l[1] as String,
                  fromMs(l[2])!,
                  about: (l as List).length > 3 ? AppLink.parse(l[3] as String) : null,
                ),
            ],
            seen: {for (final e in (j['s'] as Map).entries) e.key as String: fromMs(e.value)!},
          ),
        ),
      );
    notifyListeners();
  }
}
