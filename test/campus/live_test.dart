import 'package:campus/core/campus/answers.dart';
import 'package:campus/core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/sanity.dart';

final _tuesday = DateTime(2026, 7, 14, 10, 20);

/// A campus that lives by itself around somebody who holds the phone as [role].
class _Day {
  _Day(this.role, {DateTime? at, int seed = 7}) : _at = at ?? _tuesday {
    c = Campus(clock: CampusClock(source: () => _at), persist: false)..reset();
    session = Session(c, persist: false)..enter(role);
    _live = LiveCampus(c, session, seed: seed);
    c.inbox.arrivals.listen((i) {
      if (i.to == session.me.id) heard.add((i.at, i.title));
    });
  }

  final Role role;
  DateTime _at;
  late final Campus c;
  late final Session session;
  late final LiveCampus _live;

  /// The messages that dropped in from the top of the screen, and when.
  final heard = <(DateTime, String)>[];

  Future<void> run(int beats, [void Function()? each]) async {
    for (var i = 0; i < beats; i++) {
      _at = _at.add(LiveCampus.beatLength);
      _live.beat();
      each?.call();
      if (i % 40 == 0) expect(impossible(c), isEmpty, reason: '${role.name} at $_at');
    }
    await pumpEventQueue();
  }

  /// The most messages in any ten minutes.
  int get rush => [
    for (final (from, _) in heard)
      heard.where((h) => !h.$1.isBefore(from) && h.$1.difference(from).inMinutes < 10).length,
  ].fold(0, (a, b) => a > b ? a : b);
}

/// The next piece of work for [role], or null when nothing waits.
void Function()? _work(Campus c, Role role) {
  void Function()? first<X>(Iterable<X> all, void Function(X it) act) =>
      all.isEmpty ? null : () => act(all.first);
  return switch (role) {
    Role.warden =>
      first(c.outpass.toStamp, (p) => c.outpass.approve(p.id)) ??
          first(c.jobs.withStatus(JobStatus.raised), (j) => c.jobs.assign(j.id, 'p-vinay')),
    Role.facilities => first(
      c.jobs.withStatus(JobStatus.raised),
      (j) => c.jobs
        ..take(j.id, Cast.fixer)
        ..finish(j.id),
    ),
    Role.admin =>
      first(c.papers.pending, (p) => c.papers.decide(p.id, seal: true)) ??
          first(c.leave.pending, (l) => c.leave.decide(l.id, approve: true)),
    Role.librarian => first(
      c.library.holds.where(c.library.kept),
      (h) => c.library.issue(h.bookId, h.personId),
    ),
    Role.security =>
      first(c.gate.visitorsWith(VisitorStatus.expected), (v) => c.gate.checkIn(v.id)) ??
          first(c.gate.visitorsWith(VisitorStatus.inside), (v) => c.gate.checkOut(v.id)),
    Role.health => first(c.health.queue, (v) {
      c.health
        ..callNext(v.id)
        ..finish(v.id, note: 'Rest.');
    }),
    Role.admissions => first(c.admissions.at(Stage.enquiry), (a) => c.admissions.advance(a.id)),
    Role.accounts => first(
      c.finance.overdue.where((i) => !i.remindedToday(c.clock.now)),
      (i) => c.finance.remind(i.id),
    ),
    Role.cafeteria => first(c.canteen.rail, (o) => c.canteen.advance(o.id)),
    Role.teacher => first([
      for (final a in c.work.byTeacher(Cast.teacher)) ...c.work.unmarked(a.id),
    ], (s) => c.work.grade(s.assignmentId, s.studentId, score: 9)),
    Role.student || Role.guardian || Role.transport => null,
  };
}

/// Everything that is for a person to decide, as it stands. The campus must not
/// decide it for whoever holds the phone.
String _decisions(Campus c) => [
  for (final p in c.outpass.all.reversed.take(9)) '${p.id} ${p.status.name}',
  for (final p in c.papers.all.reversed.take(3)) '${p.id} ${p.status.name}',
  for (final l in c.leave.all.reversed.take(3)) '${l.id} ${l.status.name}',
  for (final j in c.jobs.all.reversed.take(5)) '${j.id} ${j.status.name}',
  for (final v in c.gate.visitors.reversed.take(5)) '${v.id} ${v.status.name}',
  for (final v in c.health.visits.reversed.take(7)) '${v.id} ${v.status.name}',
  for (final p in c.gate.parcels) '${p.id} ${p.waiting}',
  c.library.openLoans.length,
  c.transit.trip('r-lake').status.name,
].join(', ');

/// The campus that goes on by itself, `LiveCampus`: it plays everybody except
/// the person who holds the phone.
void main() {
  group('two hours', () {
    for (final role in Role.values) {
      test('of somebody who only looks, as ${role.name}', () async {
        for (final hour in const [6, 11, 19, 1]) {
          final d = _Day(role, at: DateTime(2026, 7, 14, hour, 10), seed: hour),
              was = _decisions(d.c);
          await d.run(2400);
          // Buses drive by the timetable, whoever sits in them.
          String still(String s) =>
              role == Role.transport ? s : s.replaceAll(RegExp('(parked|running|finished)'), 'bus');
          expect(
            still(_decisions(d.c)),
            still(was),
            reason: 'nobody does the work of the thirteen, from $hour o’clock',
          );
          expect(d.rush, lessThan(8), reason: '$hour o’clock: ${d.heard}');
        }
      });

      test('of somebody who works, as ${role.name}', () async {
        final d = _Day(role);
        var wait = 0, longest = 0, beats = 0;
        await d.run(2400, () {
          if (++beats % 13 > 0) return;
          final next = _work(d.c, role);
          next?.call();
          wait = next == null ? wait + 1 : 0;
          if (wait > longest) longest = wait;
        });
        expect(d.rush, lessThan(9), reason: '${d.heard}');
        if (_work(d.c, role) == null && longest == 0) return;
        const busy = {
          Role.warden,
          Role.facilities,
          Role.admin,
          Role.librarian,
          Role.security,
          Role.health,
          Role.cafeteria,
        };
        if (busy.contains(role)) {
          expect(
            longest * 13 * LiveCampus.beatLength.inSeconds / 60,
            lessThan(25),
            reason: 'minutes without anything to do',
          );
        }
      });
    }
  });

  test('at night the campus sleeps, and only the clinic has a visitor', () async {
    for (final role in Role.values) {
      final d = _Day(role, at: DateTime(2026, 7, 14, 1));
      final book = d.c.gate.book.length;
      await d.run(1200);
      expect(d.c.gate.book.length, book, reason: 'nobody at the gate');
      if (role != Role.health && role != Role.accounts) expect(d.heard, isEmpty, reason: role.name);
      if (role == Role.health) expect(d.heard, isNotEmpty);
    }
  });

  test('the class answers a question, and the teacher closes it', () async {
    final d = _Day(Role.student);
    await d.run(40);
    final poll = d.c.polls.all.first;
    expect((poll.byId, poll.open), ('p-nalini', true));
    expect(poll.votes.length, greaterThan(20));
    await d.run(240);
    expect(poll.open, isFalse);
    expect(poll.votes, isNot(contains(Cast.student)), reason: 'nobody votes for Ira');
  });

  test(
    'a teacher nobody can be marks what Ira hands in, her own teacher waits for the hand',
    () async {
      final d = _Day(Role.student);
      d.c.work
        ..submit('w-4', Cast.student, fileName: 'bayes_ira.pdf')
        ..submit('w-2', Cast.student, fileName: 'stack_ira.pdf');
      await d.run(600);
      final bayes = d.c.work.submission('w-4', Cast.student)!;
      expect(bayes.score, inInclusiveRange(7, 10));
      expect(bayes.feedback, isNotEmpty);
      expect(d.heard.map((h) => h.$2), contains(startsWith('Problem set 5: Bayes: ')));
      expect(d.c.work.submission('w-2', Cast.student)!.marked, isFalse);
    },
  );

  test('families pay while the accounts officer looks on, those just reminded first', () async {
    final d = _Day(Role.accounts), finance = d.c.finance;
    final late = finance.outstanding.firstWhere((i) => i.studentId != Cast.student),
        before = finance.paid.length;
    finance.remind(late.id);
    await d.run(60);
    expect(late.status, InvoiceStatus.paid);
    await d.run(2400);
    expect(finance.paid.length, greaterThan(before + 4));
    expect(
      finance.outstanding.where((i) => i.studentId == Cast.student),
      hasLength(2),
      reason: 'the Sens pay by themselves',
    );
    expect(finance.outstanding.length, greaterThan(4), reason: 'there is work left');
  });

  test('the kitchen cooks for the student but leaves the rail to the cook', () async {
    final d = _Day(Role.student);
    final o = d.c.canteen.place(Cast.student, {'chai': 1})!;
    await d.run(12);
    expect(o.status, OrderStatus.ready);
    d.session.enter(Role.cafeteria);
    final next = d.c.canteen.walkIn('s-3', {'chai': 1});
    await d.run(12);
    expect(next.status, OrderStatus.placed);
  });

  test('nothing happens while nobody is signed in, or when the campus is told to wait', () async {
    final d = _Day(Role.student);
    d.session.leave();
    final before = d.c.encode();
    await d.run(100);
    expect(d.c.encode(), before);
    d.session
      ..enter(Role.student)
      ..live = false;
    await d.run(100);
    expect(d.c.encode(), before);
  });

  group('an answer', () {
    test('comes once, and not at all when all is said', () async {
      final d = _Day(Role.student);
      int lines() => d.c.chat.thread('ch-2').lines.length;
      d.c.chat.send('ch-2', Cast.student, 'Can we meet today?');
      final n = lines();
      await d.run(20);
      expect((lines(), d.c.chat.typing.isEmpty), (n + 1, true));
      d.c.chat.send('ch-2', Cast.student, 'Okay, I will');
      await d.run(20);
      expect((lines(), d.c.chat.typing.isEmpty), (n + 2, true));
    });

    test('fits the person, the words and the hour', () {
      String? of(Role role, String text, [int hour = 10]) {
        final c = Campus(clock: CampusClock.fixed(DateTime(2026, 7, 14, hour)), persist: false)
          ..reset();
        return answer(c.people.persona(role), text, c.clock);
      }

      expect(
        of(Role.teacher, 'Can I meet you today?'),
        'Come by at four, room 210. We will sort it out.',
      );
      expect(of(Role.teacher, 'Can I meet you today?', 17), startsWith('Come by tomorrow at four'));
      expect(
        of(Role.teacher, 'Can I meet you today?', 23),
        'It is late. Ask me again in the morning.',
      );
      expect(of(Role.health, 'Is someone there?', 3), startsWith('Yes.'));
      expect(of(Role.teacher, 'I will miss the next class'), startsWith('Ask a classmate'));
      expect(of(Role.warden, 'May I come back late tonight?'), contains('outpass'));
      expect(of(Role.warden, 'I will come later'), isNot(contains('outpass')));
      expect(of(Role.accounts, 'I have a question about a bill'), contains('under Bills'));
      expect(of(Role.guardian, 'I have a question'), 'Of course. What is it about?');
      expect(of(Role.guardian, 'Thank you!'), 'You’re welcome.');
      for (final over in [
        'Good',
        'Okay, I will',
        'Yes, call now',
        'I will be there',
        'No, sorry',
      ]) {
        expect(of(Role.student, over), isNull, reason: over);
      }
    });
  });
}
