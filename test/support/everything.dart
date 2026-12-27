import 'dart:math' as math;

import 'package:campus/core/core.dart';

/// Something that is ready to be done, with everything it needs already chosen.
typedef Act = void Function();

/// Every action of every desk, each on something drawn by lot: a new slip, a
/// finished one, or one that was taken back long ago. For tests that let
/// anything happen in any order, together with `impossible` in `sanity.dart`:
///
///     final anything = Everything(campus, seed);
///     for (var i = 0; i < 300; i++) {
///       final name = anything.any();
///       expect(impossible(campus), isEmpty, reason: 'seed $seed, $name');
///     }
///
/// The same seed on the same campus always does the same. An action in a store
/// that is new belongs here too: in [once] if a second tap must change nothing,
/// otherwise in [again].
class Everything {
  Everything(this.c, int seed) : _dice = math.Random(seed);

  final Campus c;
  final math.Random _dice;

  int _n(int max) => _dice.nextInt(max);
  X _one<X>(List<X> from) => from[_n(from.length)];

  /// Draws one of [from] and returns [act] for it, or something that does nothing
  /// when there is none.
  Act _on<X>(Iterable<X> from, void Function(X it) act) {
    final all = from.toList();
    if (all.isEmpty) return () {};
    final it = _one(all);
    return () => act(it);
  }

  static const _words = [
    '',
    'Fine.',
    'For my sister’s wedding, “the big one”',
    'पुस्तकालय, 7th floor',
  ];
  static const _money = [0, 1, 50, 300, 9800];

  String get _text => _one(_words);
  Person get _who => _one(c.people.all.toList());
  Person get _student => _one([c.people.byId(Cast.student), ...c.people.section('CS-2A')]);
  DateTime get _when => c.clock.now.add(Duration(minutes: _n(6000) - 1000));
  ClassSession get _class => _one([
    for (var d = -2; d < 3; d++)
      for (final s in const ['CS-2A', 'CS-2B', 'CS-4A'])
        ...c.timetable.sectionDay(s, dayPlus(c.clock.now, d)),
  ]);

  /// Draws one action out of [once] and [again] and does it. Returns its name.
  String any() {
    final name = _one([...once.keys, ...again.keys]);
    (once[name] ?? again[name])!()();
    return name;
  }

  /// Actions by name that change nothing when they are done a second time. Calling
  /// one draws what it is done to, and calling the [Act] it returns does it.
  late final once = <String, Act Function()>{
    'cancel a class': () => _in(_class, c.timetable.cancel),
    'send a substitute': () => _in((
      _class,
      _one(c.people.ofRole(Role.teacher)),
    ), (it) => c.leave.free(it.$2.id, it.$1) ? c.timetable.substitute(it.$1, it.$2.id) : null),
    'move a class': () => _in((
      _class,
      _one(const ['Banyan 101', 'Lab 1']),
    ), (it) => c.timetable.moveRoom(it.$1, it.$2, by: Cast.admin)),
    'restore a class': () => _in(_class, c.timetable.restore),
    'grant leave': () => _on(c.leave.all, (l) => c.leave.decide(l.id, approve: true)),
    'refuse leave': () =>
        _on(c.leave.all, (l) => c.leave.decide(l.id, approve: false, reason: 'Exams')),
    'mark somebody': () => _in((
      _class,
      _student,
      _one(Mark.values),
    ), (it) => c.attendance.mark(it.$1, it.$2.id, it.$3)),
    'unmark somebody': () => _in((_class, _student), (it) => c.attendance.unmark(it.$1, it.$2.id)),
    'mark the rest': () => _in(_class, (it) => c.attendance.markRest(it, Mark.present)),
    'close a register': () => _in(_class, c.attendance.submit),
    'ask about a mark': () =>
        _in((_class, _student, _text), (it) => c.attendance.question(it.$1, it.$2.id, it.$3)),
    'change a mark': () => _in((
      _class,
      _student,
      _one(Mark.values),
    ), (it) => c.attendance.correct(it.$1, it.$2.id, it.$3)),
    'keep a mark': () =>
        _in((_class, _student, _text), (it) => c.attendance.uphold(it.$1, it.$2.id, it.$3)),
    'hand work in': () => _in((
      _one(c.work.all),
      _student,
      _text,
    ), (it) => c.work.submit(it.$1.id, it.$2.id, fileName: 'sheet.pdf', note: it.$3)),
    'take work back': () =>
        _in((_one(c.work.all), _student), (it) => c.work.withdraw(it.$1.id, it.$2.id)),
    'mark work': () => _in((
      _one(c.work.all),
      _student,
      _n(20),
    ), (it) => c.work.grade(it.$1.id, it.$2.id, score: it.$3, feedback: 'Neat')),
    'open a result': () => _on(ExamStore.terms, (t) => c.exams.open(t.id)),
    'vote': () =>
        _in((_one(c.polls.all), _student, _n(3)), (it) => c.polls.vote(it.$1.id, it.$2.id, it.$3)),
    'turn a book wish down': () =>
        _on(c.library.wishes, (w) => c.library.turnDown(w.id, 'Out of print')),
    'close a poll': () => _on(c.polls.all, (p) => c.polls.close(p.id)),
    'sign a pass': () => _on(
      c.outpass.all,
      (p) => c.outpass.consent(
        p.id,
        ink: const [
          [(1.25, 2.5, 3), (4, 5, 6)],
        ],
      ),
    ),
    'stamp a pass': () =>
        _on(c.outpass.all, (p) => c.outpass.approve(p.id, stamp: (x: .52, y: .41, turn: -.1))),
    'decline a pass': () => _on(
      c.outpass.all,
      (p) => c.outpass.decline(
        p.id,
        by: _one(const [Role.guardian, Role.warden]),
        reason: 'Not this week',
      ),
    ),
    'take a pass back': () => _on(c.outpass.all, (p) => c.outpass.cancel(p.id)),
    'punch out': () => _on(c.outpass.all, (p) => c.outpass.punchOut(p.id)),
    'punch in': () => _on(c.outpass.all, (p) => c.outpass.punchIn(p.id)),
    'see somebody at home': () => _in((
      _one(c.hostel.residents),
      _one(const [Presence.room, Presence.campus]),
    ), (it) => c.hostel.setPresence(it.$1.id, it.$2)),
    'count somebody': () => _in((
      _one(c.hostel.residents),
      _dice.nextBool(),
    ), (it) => c.hostel.tick(it.$1.id, present: it.$2)),
    'count everyone in': () => c.hostel.tickEveryoneIn,
    'close the roll': () => c.hostel.closeRoll,
    'open the roll again': () => c.hostel.reopenRoll,
    'ring for the roll': () => c.hostel.startRoll,
    'ask for a bed': () => _in((
      _who,
      _text,
    ), (it) => it.$1.role == Role.student ? c.hostel.askForBed(it.$1.id, why: it.$2) : null),
    'give a bed': () => _in((
      _one(c.people.students),
      _one(c.hostel.residents).room!,
    ), (it) => c.hostel.moveTo(it.$1.id, it.$2)),
    'give a free bed': () {
      final room = c.hostel.freeBeds.firstOrNull ?? '508';
      return _on(c.hostel.toHouse, (b) => c.hostel.moveTo(b.personId, room));
    },
    'refuse a bed': () => _on(c.hostel.beds, (b) => c.hostel.refuseBed(b.id, 'Every bed is taken')),
    'take back a wish for a bed': () => _on(c.hostel.beds, (b) => c.hostel.cancelBed(b.id)),
    'give a job away': () => _in((
      _one(c.jobs.all),
      _one(c.people.ofRole(Role.facilities)),
      _one([null, true, false]),
    ), (it) => c.jobs.assign(it.$1.id, it.$2.id, urgent: it.$3)),
    'pick a job up': () => _in((
      _one(c.jobs.all),
      _one(c.people.ofRole(Role.facilities)),
    ), (it) => c.jobs.take(it.$1.id, it.$2.id)),
    'begin a job': () => _on(c.jobs.all, (j) => c.jobs.start(j.id)),
    'finish a job': () => _in((
      _one(c.jobs.all),
      _text,
    ), (it) => c.jobs.finish(it.$1.id, note: it.$2, used: const {'Tap washer': 1})),
    'thank for a job': () =>
        _in((_one(c.jobs.all), 1 + _n(5)), (it) => c.jobs.confirm(it.$1.id, it.$2)),
    'send a job back': () => _on(c.jobs.all, (j) => c.jobs.reopen(j.id)),
    'send a guest their pass': () => _on(c.gate.visitors, (v) => c.gate.markSent(v.id)),
    'withdraw a guest': () => _on(c.gate.visitors, (v) => c.gate.withdraw(v.id, by: v.hostId)),
    'let a guest in': () => _on(c.gate.visitors, (v) => c.gate.checkIn(v.id)),
    'see a guest out': () => _on(c.gate.visitors, (v) => c.gate.checkOut(v.id)),
    'answer the gate': () => _in((
      _one(c.gate.visitors),
      _dice.nextBool(),
    ), (it) => c.gate.answer(it.$1.id, welcome: it.$2)),
    'turn a guest away': () => _on(c.gate.visitors, (v) => c.gate.turnAway(v.id)),
    'hand a parcel over': () => _on(c.gate.parcels, (p) => c.gate.handOver(p.id, p.otp)),
    'go to an alert': () => _on(c.safety.alerts, (a) => c.safety.respond(a.id, Cast.guard)),
    'end an alert': () =>
        _on(c.safety.alerts, (a) => c.safety.resolve(a.id, by: _one([Cast.guard, a.personId]))),
    'be safe': () => _in(_who, (p) => c.safety.markSafe(p.id)),
    'stand down': () => c.safety.standDown,
    'tag a place': () => _on(c.safety.patrol, (p) => c.safety.tag(p.id)),
    'begin a round': () => c.safety.newPatrol,
    'mend what was written down': () => _in((
      _one(c.safety.incidents),
      _one(c.jobs.all),
    ), (it) => c.safety.mend(it.$1.id, it.$2.id)),
    'cancel an order': () => _in((
      _one(c.canteen.orders),
      _one([null, 'Out of rice']),
    ), (it) => c.canteen.cancel(it.$1.id, why: it.$2)),
    'rate an order': () =>
        _in((_one(c.canteen.orders), 1 + _n(5)), (it) => c.canteen.rate(it.$1.id, it.$2)),
    'count a dish': () =>
        _in((_one(c.canteen.menu), _n(60)), (it) => c.canteen.setStock(it.$1.id, it.$2)),
    'price a dish': () =>
        _in((_one(c.canteen.menu), 5 + _n(200)), (it) => c.canteen.setPrice(it.$1.id, it.$2)),
    'eat or skip': () => _in((
      _one(Meal.values),
      _student,
      _dice.nextBool(),
    ), (it) => c.canteen.rsvp(it.$1, it.$2.id, yes: it.$3)),
    'cap a wallet': () =>
        _in((_student, _one(_money)), (it) => c.wallet.setDailyLimit(it.$1.id, it.$2)),
    'pay a bill': () => _in((
      _one(c.finance.all),
      _one(const ['UPI', 'Cash']),
    ), (it) => c.finance.pay(it.$1.id, method: it.$2, byId: Cast.guardian)),
    'remind of a bill': () => _on(c.finance.all, (i) => c.finance.remind(i.id)),
    'take something off a bill': () => _in((
      _one(c.finance.all),
      _one(_money),
    ), (it) => c.finance.concede(it.$1.id, it.$2, 'Sports quota')),
    'give a book back': () => _in((
      _one(c.library.loans),
      _dice.nextBool(),
    ), (it) => c.library.giveBack(it.$1.id, finePaid: it.$2)),
    'pay a fine': () => _on(c.library.loans, (l) => c.library.payFine(l.id)),
    'buy a wished book': () =>
        _on(c.library.wishes, (w) => c.library.fulfil(w.id, c.library.books.first)),
    'settle a fine': () => _on(c.library.loans, (l) => c.library.settleFine(l.id)),
    'remind of a book': () => _on(c.library.loans, (l) => c.library.remind(l.id)),
    'reserve a book': () => _in((
      _one(c.library.books),
      _student,
      _dice.nextBool(),
    ), (it) => c.library.reserve(it.$1.id, it.$2.id, atDesk: it.$3)),
    'unreserve a book': () =>
        _in((_one(c.library.books), _student), (it) => c.library.unreserve(it.$1.id, it.$2.id)),
    'sit down': () =>
        _in((_n(c.library.seatsTotal), _student), (it) => c.library.sit(it.$1, it.$2.id)),
    'leave a seat': () => _in(_student, (p) => c.library.leaveSeat(p.id)),
    'free a seat': () => _in(_n(c.library.seatsTotal), c.library.freeSeat),
    'look at a bus': () => _in((
      _bus,
      _one(TransitStore.checklist),
      _dice.nextBool(),
    ), (it) => c.transit.check(it.$1, it.$2, ok: it.$3)),
    'start a bus': () => _in(_bus, c.transit.start),
    'board a bus': () => _in((
      _bus,
      _student,
      _dice.nextBool(),
    ), (it) => c.transit.board(it.$1, it.$2.id, on: it.$3)),
    'be late with a bus': () =>
        _in((_bus, 5 + _n(20)), (it) => c.transit.reportDelay(it.$1, it.$2, 'Cows on the road')),
    'catch up with a bus': () => _in(_bus, c.transit.clearDelay),
    'park a bus': () => _in(_bus, c.transit.park),
    'cancel a visit': () => _on(c.health.visits, (v) => c.health.cancel(v.id)),
    'come to a visit': () => _on(c.health.visits, (v) => c.health.arrive(v.id)),
    'call for a visit': () => _on(c.health.visits, (v) => c.health.callNext(v.id)),
    'end a visit': () => _in(
      (_one(c.health.visits), _n(4)),
      (it) => c.health.finish(
        it.$1.id,
        note: 'Rest.',
        medicines: const {'Paracetamol 500': 'at night'},
        restDays: it.$2,
        temperature: 37.4,
      ),
    ),
    'take a paper in': () => _in((
      _one(c.admissions.all),
      _one(AdmissionStore.paperNames),
      _dice.nextBool(),
    ), (it) => c.admissions.setPaper(it.$1.id, it.$2, received: it.$3)),
    'plan an interview': () =>
        _in((_one(c.admissions.all), _when), (it) => c.admissions.schedule(it.$1.id, it.$2)),
    'interview somebody': () => _on(c.admissions.all, (a) => c.admissions.interviewed(a.id)),
    'sign an offer': () => _on(c.admissions.all, (a) => c.admissions.signOffer(a.id)),
    'seal an offer': () => _on(c.admissions.all, (a) => c.admissions.sealOffer(a.id)),
    'send an offer back': () =>
        _on(c.admissions.all, (a) => c.admissions.returnOffer(a.id, 'Why?')),
    'close a file': () => _on(c.admissions.all, (a) => c.admissions.withdraw(a.id)),
    'free the counter': () => c.admissions.counterFree,
    'read a notice': () =>
        _in((_one(c.board.notices), _who), (it) => c.board.read(it.$1.id, it.$2.id)),
    'pin a notice': () =>
        _in((_one(c.board.notices), _dice.nextBool()), (it) => c.board.setPinned(it.$1.id, it.$2)),
    'take a notice down': () => _n(4) == 0 && c.board.notices.length > 3
        ? _on(c.board.notices, (n) => c.board.removeNotice(n.id))
        : () {},
    'tear a ticket': () =>
        _in((_one(c.board.events), _student), (it) => c.board.admit(it.$1.id, it.$2.id)),
    'call an event off': () => _n(4) == 0 && c.board.events.length > 3
        ? _on(c.board.events, (e) => c.board.callOff(e.id))
        : () {},
    'claim a thing': () =>
        _in((_one(c.board.found), _student), (it) => c.board.claim(it.$1.id, it.$2.id)),
    'deny a claim': () => _on(c.board.found, (f) => c.board.reject(f.id)),
    'miss a thing': () => _in((
      _student,
      _one(const ['Umbrella', 'Keys']),
    ), (it) => c.board.miss(it.$1.id, what: it.$2, words: [it.$2.toLowerCase()])),
    'stop looking': () => _in((
      _student,
      _one(const ['Umbrella', 'Keys']),
    ), (it) => c.board.stopLooking(it.$1.id, it.$2)),
    'hand a thing back': () => _on(c.board.found, (f) => c.board.handBack(f.id)),
    'read a chat': () =>
        _in((_one(c.chat.threads), _who), (it) => c.chat.markSeen(it.$1.id, it.$2.id)),
    'type in a chat': () => _in((
      _one(c.chat.threads),
      _dice.nextBool(),
    ), (it) => c.chat.setTyping(it.$1.id, it.$1.members.first, on: it.$2)),
    'withdraw a paper': () => _on(c.papers.all, (p) => c.papers.withdraw(p.id)),
    'seal a paper': () => _on(c.papers.all, (p) => c.papers.decide(p.id, seal: true)),
    'refuse a paper': () =>
        _on(c.papers.all, (p) => c.papers.decide(p.id, seal: false, reason: 'Fees are open')),
    'plant a tree': () =>
        _in((_one(const [25, 45]), _one(const ['', 'CS201'])), (it) => c.grove.begin(it.$1, it.$2)),
    'leave a tree': () => c.grove.giveUp,
    'finish a tree': () => c.grove.finish,
    'read a message': () => _in(_who, (p) => c.inbox.markAllRead(p.id)),
    'switch something on again': () => _on(c.outages.all, (o) => c.outages.switchOn(o.id)),
    'put a name right': () => _in(_student, (p) => c.people.rename(p.id, '${p.first} Banerjee')),
    'be on duty': () =>
        _in((_one(c.people.staff), _dice.nextBool()), (it) => c.people.setActive(it.$1.id, it.$2)),
  };

  /// Actions by name that do something each time: they make another thing, or take
  /// one a step further. They are called like those in [once].
  late final again = <String, Act Function()>{
    'ask for leave': () => _in(
      (_one(c.people.staff), _when, _n(4), _text),
      (it) => c.leave.ask(
        personId: it.$1.id,
        from: it.$2,
        to: dayPlus(it.$2, it.$3),
        reason: it.$4,
        coverId: it.$3 == 1 ? Cast.teacher : null,
      ),
    ),
    'set work': () => _in(
      (_when, _text),
      (it) => c.work.post(
        code: 'CS201',
        section: 'CS-2A',
        title: 'Queues',
        brief: it.$2,
        due: it.$1,
        points: 20,
      ),
    ),
    'ask the class': () => _in(
      _text,
      (it) => c.polls.ask(
        byId: Cast.teacher,
        section: 'CS-2A',
        question: it,
        options: const ['Yes', 'No', 'Sometimes'],
      ),
    ),
    'miss a book': () => _in(
      (_who, _text),
      (it) => c.library.miss(
        title: 'The Guide',
        author: 'R. K. Narayan',
        personId: it.$1.id,
        why: it.$2,
      ),
    ),
    'switch something off': () => _in(
      (_one(Supply.values), _one(OutageStore.concerns.keys.toList()), 10 + _n(200), _text),
      (it) => c.outages.switchOff(
        it.$1,
        it.$2,
        until: c.clock.now.add(Duration(minutes: it.$3)),
        why: it.$4,
        byId: Cast.fixer,
      ),
    ),
    'take longer': () =>
        _on(c.outages.all, (o) => c.outages.extend(o.id, const Duration(minutes: 30))),
    'pause the kitchen': () =>
        _in(_n(3), (n) => n == 0 ? c.canteen.reopen() : c.canteen.pause(10 * n)),
    'keep a blackboard': () => _in(
      (_class, _text, _n(900)),
      (it) => c.blackboards.keep(
        it.$1,
        title: 'Queues',
        byId: it.$1.teacherId,
        marks: [
          BoardLine(_one(ChalkColor.values), [100, 100, it.$3, 400]),
          BoardWord(ChalkColor.pink, it.$2, it.$3, 300),
        ],
      ),
    ),
    'ask to go out': () => _in(
      (_one(c.hostel.residents), _one(PassKind.values), _when, 1 + _n(40), _text),
      (it) => c.outpass.request(
        studentId: it.$1.id,
        kind: it.$2,
        reason: it.$5,
        destination: 'Old Town',
        leaveAt: it.$3,
        backBy: it.$3.add(Duration(hours: it.$4)),
      ),
    ),
    'ask for a repair': () => _in(
      (_who, _one(JobKind.values), _text, _dice.nextBool()),
      (it) => c.jobs.raise(
        kind: it.$2,
        title: 'Door will not close',
        detail: it.$3,
        place: 'Kaveri 206',
        by: it.$1.id,
        urgent: it.$4,
      ),
    ),
    'stock a part': () =>
        _in((_one(c.jobs.parts.keys.toList()), _n(9)), (it) => c.jobs.restock(it.$1, it.$2)),
    'write in the gate book': () => _on(
      c.people.commuters,
      (p) => c.gate.log(personId: p.id, into: !(c.gate.of(p.id).firstOrNull?.into ?? false)),
    ),
    'invite a guest': () => _in(
      (_who, _when, _text),
      (it) => c.gate.invite(
        name: 'Asha Rao',
        phone: '12450 55501',
        purpose: it.$3,
        hostId: it.$1.id,
        expectedAt: it.$2,
        by: Cast.warden,
      ),
    ),
    'take a parcel in': () => _in(_who, (p) => c.gate.receive(personId: p.id, carrier: 'Redstart')),
    'call for help': () => _in(_who, (p) => c.safety.raise(personId: p.id, place: 'Kaveri House')),
    'warn everyone': () =>
        _n(5) == 0 ? () => c.safety.broadcast('Stay inside.', Cast.guard) : () {},
    'write an incident': () => _in(
      _text,
      (it) =>
          c.safety.report(title: 'Loose tile', place: 'Banyan Block', detail: it, byId: Cast.guard),
    ),
    'order food': () => _in((
      _student,
      _one(c.canteen.menu),
      1 + _n(3),
      _text,
    ), (it) => c.canteen.place(it.$1.id, {it.$2.id: it.$3}, note: it.$4)),
    'buy at the counter': () =>
        _in((_who, _one(c.canteen.menu)), (it) => c.canteen.walkIn(it.$1.id, {it.$2.id: 1})),
    'cook on': () => _on(c.canteen.orders, (o) => c.canteen.advance(o.id)),
    'fill a wallet': () =>
        _in((_student, 50 + _n(500)), (it) => c.wallet.topUp(it.$1.id, it.$2, byId: Cast.guardian)),
    'spend': () =>
        _in((_student, 10 + _n(100)), (it) => c.wallet.pay(it.$1.id, it.$2, 'Photocopies')),
    'close the day': () =>
        () => c.finance.closeDay(Cast.accounts),
    'write a bill': () => _in(
      (_student, _when),
      (it) => c.finance.raise(
        studentId: it.$1.id,
        title: 'Lab coat',
        lines: const [InvoiceLine('Coat', 450)],
        due: it.$2,
      ),
    ),
    'lend a book': () =>
        _in((_one(c.library.books), _student), (it) => c.library.issue(it.$1.id, it.$2.id)),
    'renew a book': () => _on(c.library.loans, (l) => c.library.renew(l.id)),
    'buy a book': () => _in(
      _text,
      (it) => c.library.addBook(
        title: 'Emma',
        author: it,
        shelf: 'LT 20',
        copies: 2,
        tone: 3,
        height: .7,
        thick: .4,
      ),
    ),
    'roll a bus': () => _in(_bus, (id) => c.transit.roll(id, .4)),
    'reach a stop': () => _in(_bus, c.transit.arrive),
    'fill a tank': () => _in(_bus, (id) => c.transit.refuel(id, 12.5)),
    'book a visit': () => _in((
      _who,
      _when,
      _text,
    ), (it) => c.health.book(personId: it.$1.id, reason: it.$3, at: it.$2)),
    'stock a medicine': () =>
        _in((_one(c.health.shelf.keys.toList()), _n(20)), (it) => c.health.restock(it.$1, it.$2)),
    'ask about a place': () => _in(
      (_one(AdmissionStore.programmes), _n(100)),
      (it) => c.admissions.enquire(
        name: 'Asmi Rana',
        programmeId: it.$1.id,
        city: 'Leh',
        phone: '13120 55512',
        source: 'Website',
        score: it.$2,
      ),
    ),
    'move a file on': () => _on(c.admissions.all, (a) => c.admissions.advance(a.id)),
    'move a file back': () => _on(c.admissions.all, (a) => c.admissions.stepBack(a.id)),
    'write on a file': () =>
        _in((_one(c.admissions.all), _text), (it) => c.admissions.note(it.$1.id, it.$2)),
    'print a token': () =>
        () => c.admissions.takeToken('Fee question'),
    'call a token': () => c.admissions.callNext,
    'pin up a notice': () => _in(
      (_one(c.people.staff), _text, _one(NoticeKind.values), _dice.nextBool()),
      (it) => c.board.post(
        title: 'Lights out at ten',
        body: it.$2,
        byId: it.$1.id,
        kind: it.$3,
        audience: it.$4 ? const {Role.student, Role.warden} : const {},
        deed: 'Order food',
      ),
    ),
    'announce something': () => _in(
      (_when, _n(3)),
      (it) => c.board.announce(
        title: 'Kite day',
        host: 'Sports Council',
        about: 'Bring string.',
        place: 'Palash Grounds',
        start: it.$1,
        by: Cast.admin,
        seats: 1 + it.$2,
      ),
    ),
    'go or not': () =>
        _in((_one(c.board.events), _student), (it) => c.board.toggleGoing(it.$1.id, it.$2.id)),
    'find a thing': () => _in(
      (_who, _text),
      (it) => c.board.reportFound(what: 'Umbrella', place: 'Bus Bay', byId: it.$1.id, note: it.$2),
    ),
    'write to somebody': () => _in((
      _student,
      _one(c.people.staff),
      _text,
    ), (it) => c.chat.send(c.chat.between(it.$1.id, it.$2.id).id, it.$1.id, it.$3)),
    'print a new card': () => _in(_student, (p) => c.people.newCard(p.id)),
    'ask for a paper': () => _in((
      _student,
      _one(PaperKind.values),
      _text,
    ), (it) => c.papers.ask(it.$1.id, it.$2, it.$3)),
  };

  String get _bus => _one(TransitStore.routes).id;

  Act _in<X>(X it, void Function(X it) act) =>
      () => act(it);
}
