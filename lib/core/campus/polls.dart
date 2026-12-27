import 'dart:math' as math;

import 'inbox.dart';
import 'link.dart';
import 'people.dart';
import 'store.dart';

/// A question that a teacher asks a whole section. [votes] holds the index of
/// the chosen option by person id.
class Poll {
  Poll({
    required this.id,
    required this.byId,
    required this.section,
    required this.question,
    required this.options,
    required this.at,
    this.open = true,
    Map<String, int>? votes,
  }) : votes = votes ?? {};
  final String id;
  final String byId;
  final String section;
  final String question;
  final List<String> options;
  final DateTime at;
  bool open;
  final Map<String, int> votes;

  int countFor(int option) => votes.values.where((v) => v == option).length;
  double share(int option) => votes.isEmpty ? 0 : countFor(option) / votes.length;

  /// The index of the answer most people gave. Null when nobody has answered or
  /// two are level.
  int? get leader {
    final counts = [for (var i = 0; i < options.length; i++) countFor(i)];
    final top = counts.reduce(math.max);
    return top == 0 || counts.where((c) => c == top).length > 1 ? null : counts.indexOf(top);
  }
}

/// Questions that teachers ask during a class. Students answer them, and can
/// change their answer until the teacher closes the poll. It changes no other
/// store, except for the messages that go to [Campus.inbox].
class PollStore extends CampusStore {
  @override
  String get key => 'polls';

  final List<Poll> all = [];

  Poll byId(String id) => all.firstWhere((p) => p.id == id);
  List<Poll> forSection(String section) => [
    for (final p in all)
      if (p.section == section) p,
  ];
  Poll? liveFor(String section) {
    for (final p in all) {
      if (p.section == section && p.open) return p;
    }
    return null;
  }

  Poll ask({
    required String byId,
    required String section,
    required String question,
    required List<String> options,
  }) {
    final p = Poll(
      id: campus.nextId('pl'),
      byId: byId,
      section: section,
      question: question,
      options: options,
      at: now,
    );
    all.insert(0, p);
    if (section == 'CS-2A') {
      campus.inbox.send(
        to: Cast.student,
        glyph: InboxGlyph.classes,
        title: '${campus.people.byId(byId).styled} asked the class a question',
        body: question,
        link: AppLink(LinkKind.poll, p.id),
      );
    }
    commit();
    return p;
  }

  void vote(String pollId, String personId, int option) {
    final p = byId(pollId);
    if (!p.open) return;
    p.votes[personId] = option;
    commit();
  }

  /// Ends a poll. The message that asks the student to answer goes too, if it is
  /// still unread.
  void close(String pollId) {
    final p = byId(pollId);
    if (!p.open) return;
    p.open = false;
    campus.inbox.forget(AppLink(LinkKind.poll, pollId));
    commit();
  }

  @override
  void seed() {
    all.clear();
    final sec = campus.people.section('CS-2A');
    final d = Dice(41);
    all.add(
      Poll(
        id: 'pl-1',
        byId: Cast.teacher,
        section: 'CS-2A',
        question: 'What does popping an empty stack cost you?',
        options: const ['Nothing', 'An underflow error', 'A memory leak', 'A silent zero'],
        at: ago(9),
        votes: {
          for (final p in sec.where((p) => p.id != Cast.student).take(17))
            p.id: d.pick(const [1, 1, 1, 0, 3, 2, 1]),
        },
      ),
    );
    notifyListeners();
  }

  @override
  Json toJson() => {
    'all': [
      for (final p in all)
        {
          'id': p.id,
          'by': p.byId,
          's': p.section,
          'q': p.question,
          'o': p.options,
          'at': toMs(p.at),
          'open': p.open,
          'v': p.votes,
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
          (j) => Poll(
            id: j['id'] as String,
            byId: j['by'] as String,
            section: j['s'] as String,
            question: j['q'] as String,
            options: (j['o'] as List).cast<String>(),
            at: fromMs(j['at'])!,
            open: j['open'] as bool,
            votes: (j['v'] as Map).cast<String, int>(),
          ),
        ),
      );
    notifyListeners();
  }
}
