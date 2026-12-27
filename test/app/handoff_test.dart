import 'package:campus/core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/journey.dart';
import '../support/shots.dart';

/// One kind of slip at a moment at which it waits for somebody.
class _Step {
  const _Step(
    this.what,
    this.set, {
    required this.next,
    required this.from,
    required this.there,
    this.at,
  });

  /// The name of the test, like `an outpass to sign`.
  final String what;

  /// Brings the campus to that moment, and returns the link to the slip.
  final AppLink Function(Campus c) set;

  /// Who has to act.
  final Role next;

  /// Everybody else who has it on a desk or in a message. For all of them the
  /// slip has to name [next]. The first one also taps and follows it there.
  final Set<Role> from;

  /// What [next] has to find on the page they arrive at: words, a pattern or a
  /// finder, as `Journey.look` takes them.
  final Object there;

  /// The hour of the test, or null for the usual Tuesday morning.
  final DateTime? at;
}

AppLink _pass(Campus c, int steps) {
  final o = c.outpass,
      id = o.of(Cast.student).firstWhere((p) => p.status == PassStatus.requested).id;
  for (final step in [() => o.consent(id), () => o.approve(id), () => o.punchOut(id)].take(steps)) {
    step();
  }
  return AppLink(LinkKind.outpass, id);
}

AppLink _order(Campus c, int steps) {
  final o = c.canteen.place(Cast.student, {'dosa': 1})!;
  for (var i = 0; i < steps; i++) {
    c.canteen.advance(o.id);
  }
  return AppLink(LinkKind.order, o.id);
}

AppLink _job(Campus c, int steps, {String by = Cast.student}) {
  final jobs = c.jobs,
      j = jobs.raise(
        kind: JobKind.water,
        title: 'Leaking tap',
        detail: 'It drips.',
        place: 'Kaveri 206',
        by: by,
      );
  for (final step in [
    () => jobs.assign(j.id, Cast.fixer),
    () => jobs.start(j.id),
    () => jobs.finish(j.id),
  ].take(steps)) {
    step();
  }
  return AppLink(LinkKind.job, j.id);
}

AppLink _guest(Campus c, {String host = Cast.student, bool inside = false}) {
  final v = c.gate.invite(
    name: 'Asha Rao',
    phone: '9845055512',
    purpose: 'Friend',
    hostId: host,
    expectedAt: c.clock.now.add(const Duration(minutes: 10)),
    by: host,
  );
  if (inside) c.gate.checkIn(v.id);
  return AppLink(LinkKind.visitor, v.id);
}

AppLink _alert(Campus c, {bool answered = false}) {
  final a = c.safety.raise(personId: Cast.student, place: 'Banyan Block');
  if (answered) c.safety.respond(a.id, Cast.guard);
  return AppLink(LinkKind.alert, a.id);
}

AppLink _visit(Campus c, {bool called = false}) {
  final v = c.health.book(personId: Cast.student, reason: 'Fever', at: c.clock.now, here: true);
  if (called) c.health.callNext(v.id);
  return AppLink(LinkKind.visit, v.id);
}

/// Takes the file of an applicant whom nothing holds back [steps] steps further
/// on the way to an offer, and returns the link to it.
AppLink _offer(Campus c, int steps) {
  final store = c.admissions,
      id = store.at(Stage.verified).firstWhere((a) => store.blocker(a) == null).id;
  for (final step in [
    () => store.signOffer(id),
    () => store.sealOffer(id),
    () => store.advance(id),
  ].take(steps)) {
    step();
  }
  return AppLink(LinkKind.applicant, id);
}

final _steps = [
  _Step(
    'an outpass to sign',
    (c) => _pass(c, 0),
    next: Role.guardian,
    from: {Role.student, Role.warden, Role.security},
    there: 'Sign for me',
  ),
  _Step(
    'an outpass to stamp',
    (c) => _pass(c, 1),
    next: Role.warden,
    from: {Role.student, Role.guardian, Role.security},
    there: 'Stamp it',
  ),
  _Step(
    'an outpass to go out with',
    (c) => _pass(c, 2),
    next: Role.security,
    from: {Role.student, Role.guardian, Role.warden},
    there: 'Hold to let Ira out early',
  ),
  _Step(
    'an outpass to come back with',
    (c) => _pass(c, 3),
    next: Role.security,
    from: {Role.student, Role.guardian, Role.warden},
    there: 'Ira is here now',
  ),
  _Step(
    'a token to cook',
    (c) => _order(c, 0),
    next: Role.cafeteria,
    from: {Role.student},
    there: 'Start cooking',
  ),
  _Step(
    'a token on the stove',
    (c) => _order(c, 1),
    next: Role.cafeteria,
    from: {Role.student},
    there: 'Put it on the counter',
  ),
  _Step(
    'a token to pick up',
    (c) => _order(c, 2),
    next: Role.student,
    from: {Role.cafeteria},
    there: 'Tear off the stub and collect',
  ),
  _Step(
    'work to hand in',
    (c) => const AppLink(LinkKind.work, 'w-2'),
    next: Role.student,
    from: {Role.teacher},
    there: RegExp('hand|Hand'),
  ),
  _Step(
    'work to mark',
    (c) {
      c.work.submit('w-2', Cast.student, fileName: 'stack.pdf');
      return const AppLink(LinkKind.work, 'w-2');
    },
    next: Role.teacher,
    from: {Role.student},
    there: RegExp('^Mark '),
  ),
  _Step(
    'results in their envelope',
    (c) => const AppLink(LinkKind.result, 't3'),
    next: Role.student,
    from: {Role.guardian},
    there: find.byWidgetPredicate(
      (w) => w is Semantics && (w.properties.label ?? '').startsWith('Sealed envelope'),
    ),
  ),
  _Step(
    'a bill',
    (c) => AppLink(LinkKind.invoice, c.finance.dueFor(Cast.student).first.id),
    next: Role.guardian,
    from: {Role.student, Role.accounts},
    there: RegExp('^Pay '),
  ),
  const _Step(
    'a guest who is expected',
    _guest,
    next: Role.security,
    from: {Role.student},
    there: 'Let Asha in',
  ),
  _Step(
    'a guest of Kavya who is expected',
    (c) => _guest(c, host: Cast.teacher),
    next: Role.security,
    from: {Role.teacher},
    there: 'Let Asha in',
  ),
  _Step(
    'a guest who is not on the list',
    (c) {
      final v = c.gate.invite(
        name: 'Nitin Joshi',
        phone: '9845055512',
        purpose: 'Delivery',
        hostId: Cast.teacher,
        expectedAt: c.clock.now,
        by: Cast.guard,
      );
      return AppLink(LinkKind.visitor, v.id);
    },
    next: Role.teacher,
    from: {Role.security},
    there: 'Turn them away',
  ),
  _Step(
    'a guest inside',
    (c) => _guest(c, inside: true),
    next: Role.security,
    from: {Role.student},
    there: 'See Asha out',
  ),
  _Step(
    'a parcel on the shelf',
    (c) => const AppLink(LinkKind.parcel, 'pc-1'),
    next: Role.security,
    from: {Role.student},
    there: RegExp('four digits'),
  ),
  _Step(
    'a code to read out',
    (c) => const AppLink(LinkKind.parcel, 'pc-1'),
    next: Role.student,
    from: {Role.security},
    there: RegExp('code'),
  ),
  const _Step(
    'a call for help',
    _alert,
    next: Role.security,
    from: {Role.student},
    there: 'I am on my way',
  ),
  _Step(
    'help on its way',
    (c) => _alert(c, answered: true),
    next: Role.security,
    from: {Role.student, Role.warden, Role.health},
    there: 'Ira is safe now',
  ),
  _Step(
    'a repair for somebody',
    (c) => _job(c, 0),
    next: Role.warden,
    from: {Role.student},
    there: 'Give to Suraj',
  ),
  _Step(
    'a repair to begin',
    (c) => _job(c, 1),
    next: Role.facilities,
    from: {Role.student, Role.warden},
    there: 'Start',
  ),
  _Step(
    'a repair to finish',
    (c) => _job(c, 2),
    next: Role.facilities,
    from: {Role.student, Role.warden},
    there: 'Done',
  ),
  _Step(
    'a repair to try',
    (c) => _job(c, 3),
    next: Role.student,
    from: {Role.facilities, Role.warden},
    there: 'It works',
  ),
  _Step(
    'a repair for Kavya to try',
    (c) => _job(c, 3, by: Cast.teacher),
    next: Role.teacher,
    from: {Role.facilities, Role.warden},
    there: 'It works',
  ),
  _Step(
    'a file with a place to offer',
    (c) => _offer(c, 0),
    next: Role.admissions,
    from: {Role.admin},
    there: 'Write the offer',
  ),
  _Step(
    'an offer to seal',
    (c) => _offer(c, 1),
    next: Role.admin,
    from: {Role.admissions},
    there: 'Hold to seal',
  ),
  _Step(
    'an offer that came back',
    (c) {
      final link = _offer(c, 1);
      c.admissions.returnOffer(link.id!, 'How did the interview go?');
      return link;
    },
    next: Role.admissions,
    from: {Role.admin},
    there: 'Write the offer',
  ),
  _Step(
    'an offer that is out',
    (c) => _offer(c, 2),
    next: Role.admissions,
    from: {Role.admin},
    there: RegExp('^Enrol '),
  ),
  _Step(
    'an admission fee',
    (c) => _offer(c, 3),
    next: Role.accounts,
    from: {Role.admissions},
    there: RegExp('in cash'),
  ),
  _Step(
    'a book that is out',
    (c) => const AppLink(LinkKind.loan, 'ln-1'),
    next: Role.librarian,
    from: {Role.student},
    there: RegExp('back'),
  ),
  _Step(
    'a book that is late',
    (c) {
      c.clock.shift += const Duration(days: 4);
      return const AppLink(LinkKind.loan, 'ln-1');
    },
    next: Role.student,
    from: {Role.librarian},
    there: RegExp('late'),
  ),
  _Step(
    'a fine',
    (c) {
      c.clock.shift += const Duration(days: 4);
      c.library.giveBack('ln-1');
      return const AppLink(LinkKind.loan, 'ln-1');
    },
    next: Role.student,
    from: {Role.librarian},
    there: RegExp('^Pay '),
  ),
  const _Step(
    'a visit to the doctor',
    _visit,
    next: Role.health,
    from: {Role.student},
    there: 'Call Ira in',
  ),
  _Step(
    'somebody in the room of the doctor',
    (c) => _visit(c, called: true),
    next: Role.health,
    from: {Role.student},
    there: 'Next',
  ),
  _Step(
    'days off',
    (c) => AppLink(
      LinkKind.leave,
      c.leave
          .ask(
            personId: Cast.teacher,
            from: dayPlus(c.clock.now, 2),
            to: dayPlus(c.clock.now, 2),
            reason: 'Moving house',
          )
          .id,
    ),
    next: Role.admin,
    from: {Role.teacher},
    there: RegExp('^Grant'),
  ),
  _Step(
    'a certificate',
    (c) => AppLink(
      LinkKind.paper,
      c.papers.ask(Cast.student, PaperKind.values.first, 'Education loan').id,
    ),
    next: Role.admin,
    from: {Role.student},
    there: 'Hold to seal',
  ),
  _Step(
    'a thing somebody asks for',
    (c) {
      final f = c.board.reportFound(
        what: 'Brown wallet',
        place: 'Peepal Library',
        byId: Cast.librarian,
      );
      c.board.claim(f.id, Cast.student);
      return AppLink(LinkKind.found, f.id);
    },
    next: Role.security,
    from: {Role.student, Role.librarian},
    there: 'Hand it to Ira',
  ),
  _Step(
    'a question to the class',
    (c) => AppLink(
      LinkKind.poll,
      c.polls
          .ask(
            byId: Cast.teacher,
            section: 'CS-2A',
            question: 'How is the pace?',
            options: const ['Too fast', 'Just right'],
          )
          .id,
    ),
    next: Role.student,
    from: {Role.teacher},
    there: 'Just right',
  ),
  _Step(
    'a question that is answered',
    (c) {
      final p = c.polls.ask(
        byId: Cast.teacher,
        section: 'CS-2A',
        question: 'How is the pace?',
        options: const ['Too fast', 'Just right'],
      );
      c.polls.vote(p.id, Cast.student, 1);
      return AppLink(LinkKind.poll, p.id);
    },
    next: Role.teacher,
    from: {Role.student},
    there: 'Stop and show the result',
  ),
  _Step(
    'a bed',
    (c) => AppLink(LinkKind.bed, c.hostel.askForBed(Cast.student, why: 'It is loud at night').id),
    next: Role.warden,
    from: {Role.student},
    there: 'Give it to Ira',
  ),
  _Step(
    'a bed for somebody new',
    (c) {
      final link = _offer(c, 3), a = c.admissions.byId(link.id!);
      return AppLink(
        LinkKind.bed,
        c.hostel.askForBed(c.people.all.firstWhere((p) => p.name == a.name).id, why: 'New here').id,
      );
    },
    next: Role.warden,
    from: {Role.admissions},
    there: RegExp('^Give it to '),
  ),
  _Step(
    'a ticket on the day',
    (c) {
      c.board.toggleGoing('ev-5', Cast.student);
      return const AppLink(LinkKind.event, 'ev-5');
    },
    next: Role.security,
    from: {Role.student},
    there: 'Check the tickets',
    at: DateTime(2026, 7, 14, 16, 40),
  ),
];

/// Whoever has a slip in front of them gets to the person who has to act on it
/// next with one tap, and lands on that very slip.
void main() {
  setUpAll(loadFonts);

  for (final step in _steps) {
    testWidgets(step.what, (tester) async {
      late final AppLink link;
      final j = await Journey.begin(
        tester,
        step.from.first,
        at: step.at,
        before: (c) => link = step.set(c),
      );
      final wrong = <String>[];
      for (final role in step.from.toList().reversed) {
        if (j.session.role != role) {
          j.session.enter(role);
          await j.wait(300);
        }
        tester.element(find.byType(BloomNavBar)).openLink(link);
        await j.wait();
        final all = find.byType(Handoff);
        for (var i = 0; i < 8 && all.evaluate().isEmpty; i++) {
          await tester.drag(
            find.byType(CustomScrollView).last,
            const Offset(0, -300),
            warnIfMissed: false,
          );
          await j.wait(300);
        }
        final to = [for (final w in tester.widgetList<Handoff>(all)) w.to];
        if (!to.contains(step.next)) {
          wrong.add(
            '${role.name} is sent to ${to.isEmpty ? 'nobody' : to.map((r) => r.name).join(', ')}: ${j.script()}',
          );
        }
        if (role != step.from.first) await j.home();
      }
      expect(wrong, isEmpty);
      await j.handOver(step.next);
      await j.look(step.there);
    });
  }
}
