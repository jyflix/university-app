import 'dart:convert';

import 'package:campus/core/campus/admissions.dart';
import 'package:campus/core/campus/attendance.dart';
import 'package:campus/core/campus/campus.dart';
import 'package:campus/core/campus/canteen.dart';
import 'package:campus/core/campus/clock.dart';
import 'package:campus/core/campus/finance.dart';
import 'package:campus/core/campus/gate.dart';
import 'package:campus/core/campus/health.dart';
import 'package:campus/core/campus/hostel.dart';
import 'package:campus/core/campus/jobs.dart';
import 'package:campus/core/campus/live.dart';
import 'package:campus/core/campus/outpass.dart';
import 'package:campus/core/campus/papers.dart';
import 'package:campus/core/campus/people.dart';
import 'package:campus/core/campus/session.dart';
import 'package:campus/core/campus/timetable.dart';
import 'package:campus/core/campus/transit.dart';
import 'package:campus/core/campus/work.dart';
import 'package:campus/core/fmt.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

/// A Tuesday, twenty past ten.
final tuesday = DateTime(2026, 7, 14, 10, 20);

Campus campusAt(DateTime at) => Campus(clock: CampusClock.fixed(at), persist: false)..reset();

void main() {
  group('outpass', () {
    test('travels from student to guardian to warden to gate and back', () {
      final c = campusAt(tuesday);
      final p = c.outpass.request(
        studentId: Cast.student,
        kind: PassKind.outing,
        reason: 'Dentist',
        destination: 'Civil Lines',
        leaveAt: tuesday.add(const Duration(hours: 1)),
        backBy: tuesday.add(const Duration(hours: 5)),
      );
      expect(p.waitingOn, Role.guardian);
      expect(c.inbox.of(Cast.guardian).first.link!.id, p.id);

      c.outpass.punchOut(p.id);
      expect(p.status, PassStatus.requested, reason: 'the gate cannot skip the queue');

      c.outpass.consent(p.id);
      expect(p.waitingOn, Role.warden);
      expect(c.inbox.of(Cast.warden).first.link!.id, p.id);

      c.outpass.approve(p.id);
      expect(p.waitingOn, Role.security);
      expect(c.outpass.byCode(p.code), same(p));

      c.outpass.punchOut(p.id);
      expect(c.hostel.presenceOf(Cast.student), Presence.out);
      expect(c.gate.book.first.into, isFalse);
      expect(c.inbox.of(Cast.guardian).first.title, contains('left campus'));

      c.outpass.punchIn(p.id);
      expect(p.status, PassStatus.returned);
      expect(c.hostel.presenceOf(Cast.student), Presence.campus);
    });

    test('leaving far too early is written down and the warden hears of it', () {
      final c = campusAt(tuesday);
      final soon = c.outpass.byId('op-5'), later = c.outpass.byId('op-6');
      expect(soon.earlyAt(tuesday), isFalse);
      c.outpass.punchOut(soon.id);
      expect(c.gate.book.first.note, soon.code);
      expect(c.inbox.of(Cast.warden).where((i) => i.title.endsWith('left early')), isEmpty);
      expect(later.earlyAt(tuesday), isTrue);
      expect(later.earlyAt(later.leaveAt.subtract(Outpass.grace)), isFalse);
      c.outpass.punchOut(later.id);
      expect(c.gate.book.first.note, '${later.code}, early');
      expect(c.inbox.of(Cast.warden).first.title, endsWith('left early'));
      expect(c.inbox.of(Cast.warden).first.link!.id, later.id);
    });

    test('a student past the time counts as late', () {
      final c = campusAt(tuesday);
      expect(c.outpass.late.map((p) => p.id), ['op-8']);
      expect(c.hostel.presenceOf('s-19'), Presence.late);
    });
  });

  group('canteen and wallet', () {
    test('an order takes money and stock, and cancelling returns both', () {
      final c = campusAt(tuesday);
      final money = c.wallet.balance(Cast.student);
      final stock = c.canteen.dish('dosa').stock;
      final o = c.canteen.place(Cast.student, {'dosa': 2})!;
      expect(c.wallet.balance(Cast.student), money - 110);
      expect(c.canteen.dish('dosa').stock, stock - 2);
      c.canteen.cancel(o.id);
      expect(c.wallet.balance(Cast.student), money);
      expect(c.canteen.dish('dosa').stock, stock);
    });

    test('the guardian’s daily limit is enforced', () {
      final c = campusAt(tuesday);
      c.wallet.setDailyLimit(Cast.student, 100);
      expect(c.canteen.place(Cast.student, {'biryani': 1}), isNull);
      expect(c.wallet.refusal(Cast.student, 120), contains('daily limit'));
      expect(c.canteen.place(Cast.student, {'thali': 1}), isNotNull);
    });

    test('ready orders tell the person waiting', () {
      final c = campusAt(tuesday);
      final o = c.canteen.place(Cast.student, {'chai': 1})!;
      c.canteen.advance(o.id);
      c.canteen.advance(o.id);
      expect(o.status, OrderStatus.ready);
      expect(c.inbox.of(Cast.student).first.title, 'Token ${o.token} is ready');
    });
  });

  group('attendance', () {
    test('submitting a register updates tallies and tells the guardian', () {
      final c = campusAt(tuesday);
      final open = c.attendance.openRegisters(Cast.teacher);
      expect(open, isNotEmpty);
      final s = open.firstWhere((s) => s.slot.section == 'CS-2A');
      final before = c.attendance.tally(Cast.student, 'CS201');
      final held = before.held;
      final present = before.present;
      c.attendance.mark(s, Cast.student, Mark.absent);
      c.attendance.markRest(s, Mark.present);
      c.attendance.submit(s);
      expect(c.attendance.tally(Cast.student, 'CS201').held, held + 1);
      expect(c.attendance.tally(Cast.student, 'CS201').present, present);
      expect(c.inbox.of(Cast.guardian).first.title, contains('missed Data Structures'));
      expect(c.attendance.openRegisters(Cast.teacher), isNot(contains(s)));
    });

    test('bunk maths', () {
      expect(Tally(20, 16).canMiss, 1);
      expect(Tally(20, 15).canMiss, 0);
      expect(Tally(20, 12).mustAttend, 12);
      expect(Tally(32, 24).mustAttend, 0);
    });

    test('a teacher has a register to finish on every day of the week', () {
      for (var d = 0; d < 7; d++) {
        for (final hour in [1, 8, 13, 22]) {
          final c = campusAt(DateTime(2026, 7, 13 + d, hour));
          expect(c.attendance.openRegisters(Cast.teacher), isNotEmpty, reason: 'day $d, hour $hour');
        }
      }
    });
  });

  test('approved leave cancels classes, or hands them to a colleague', () {
    final c = campusAt(tuesday);
    final l = c.leave.ask(personId: Cast.teacher, from: tuesday.add(const Duration(days: 1)), to: tuesday.add(const Duration(days: 1)), reason: 'Travel');
    c.leave.decide(l.id, approve: true);
    final wed = c.timetable.teacherDay(Cast.teacher, tuesday.add(const Duration(days: 1)));
    expect(wed.every((s) => s.cancelled), isTrue);
    final cover = c.leave.byId('lv-1')..coverId = 'p-arvind';
    c.leave.decide(cover.id, approve: true);
    final thu = c.timetable.sectionDay('CS-2A', cover.from).where((s) => s.slot.code == 'MA202');
    expect(thu.every((s) => s.teacherId == 'p-arvind'), isTrue);
  });

  test('a no comes with its reason, on the paper and in the inbox', () {
    final c = campusAt(tuesday);
    c.leave.decide('lv-1', approve: false, reason: 'It is an exam week');
    expect(c.leave.byId('lv-1').declineReason, 'It is an exam week');
    expect(c.inbox.of('p-nusrat').first.body, 'It is an exam week');
    expect(c.timetable.teacherDay('p-nusrat', c.leave.byId('lv-1').from).every((s) => s.change == null), isTrue);

    final p = c.papers.ask(Cast.student, PaperKind.idCard, 'Lost it');
    c.papers.decide(p.id, seal: false, reason: 'A bill is still open');
    expect(p.declineReason, 'A bill is still open');
    expect(c.inbox.of(Cast.student).first.body, 'A bill is still open');
  });

  test('a class can move and have a cover at once, and everybody in it hears', () {
    final c = campusAt(tuesday);
    ClassSession lecture() => c.timetable.sessionById('a11@2026-7-15')!;
    expect(lecture().teacherId, Cast.teacher);
    c.timetable.substitute(lecture(), 'p-thomas', by: Cast.admin);
    c.timetable.moveRoom(lecture(), 'Seminar 1', by: Cast.admin);
    expect((lecture().teacherId, lecture().room, lecture().cancelled), ('p-thomas', 'Seminar 1', false));
    expect(c.inbox.of(Cast.student).first.title, 'Data Structures moved to Seminar 1');
    expect(c.inbox.of(Cast.student).first.body, startsWith('Tomorrow, 11:10\u00A0am'));
    expect(c.inbox.of(Cast.teacher).first.body, startsWith('CS-2A. Tomorrow'));
    expect(c.inbox.of('p-thomas').first.title, 'Data Structures moved to Seminar 1');

    c.timetable.restore(lecture());
    expect(lecture().change, isNull);
    expect(c.inbox.of(Cast.student).first.title, 'Data Structures is back as planned');
    final told = c.inbox.of(Cast.student).length;
    c.timetable.restore(lecture());
    expect(c.inbox.of(Cast.student), hasLength(told), reason: 'nothing to put back');

    c.timetable.cancel(lecture());
    expect(c.inbox.of(Cast.teacher).first.title, isNot(contains('is cancelled')), reason: 'they did it themselves');
  });

  test('lost things: the wrong person is told, and the thing can be asked for again', () {
    final c = campusAt(tuesday);
    c.board.claim('fd-5', Cast.student);
    c.board.reject('fd-5');
    expect(c.board.foundItem('fd-5').claimedBy, isNull);
    expect(c.inbox.of(Cast.student).first.title, 'Not your left earbud');
    c.board.claim('fd-5', Cast.teacher);
    c.board.handBack('fd-5');
    c.board.reject('fd-5');
    expect(c.board.foundItem('fd-5').claimedBy, Cast.teacher, reason: 'handed over is handed over');
  });

  test('marking work tells the student and the guardian', () {
    final c = campusAt(tuesday);
    c.work.submit('w-2', Cast.student, fileName: 'stack.pdf');
    expect(c.work.stateOf(c.work.byId('w-2'), Cast.student), WorkState.submitted);
    c.work.grade('w-2', Cast.student, score: 18, feedback: 'Neat.');
    expect(c.inbox.of(Cast.student).first.title, contains('18 out of 20'));
    expect(c.inbox.of(Cast.guardian).first.title, contains('18 out of 20'));
  });

  test('fees: paying stamps the invoice and reaches accounts', () {
    final c = campusAt(tuesday);
    final before = c.finance.collected;
    c.finance.pay('iv-2', method: 'UPI', byId: Cast.guardian);
    expect(c.finance.byId('iv-2').status, InvoiceStatus.paid);
    expect(c.finance.collected, before + 9800);
    expect(c.inbox.of(Cast.accounts).first.title, contains('paid'));
  });

  test('admissions: a file cannot skip papers or the interview', () {
    final c = campusAt(tuesday);
    final a = c.admissions.enquire(name: 'Test Person', programmeId: 'cse', city: 'Pune', phone: '', source: 'Website');
    expect(c.admissions.advance(a.id), isTrue);
    expect(c.admissions.advance(a.id), isFalse);
    for (final p in AdmissionStore.paperNames) {
      c.admissions.setPaper(a.id, p, received: true);
    }
    expect(c.admissions.advance(a.id), isTrue);
    expect(c.admissions.advance(a.id), isFalse);
    c.admissions.schedule(a.id, tuesday.add(const Duration(days: 1)));
    expect(c.admissions.blocker(a), 'The interview is tomorrow at 10:20\u00A0am');
    expect(c.admissions.advance(a.id), isFalse, reason: 'nobody has talked to them');
    c.admissions.interviewed(a.id);
    expect(c.admissions.advance(a.id), isTrue);
    final people = c.people.all.length;
    expect(c.admissions.advance(a.id), isTrue);
    expect(a.stage, Stage.enrolled);
    expect(a.admissionNo, isNotNull);
    expect(c.people.all.length, people + 1);
  });

  test('somebody can have an offer from the start, whatever the day', () {
    for (var d = 0; d < 7; d++) {
      for (final hour in [1, 8, 13, 22]) {
        final c = campusAt(DateTime(2026, 7, 13 + d, hour));
        final waiting = c.admissions.at(Stage.verified);
        expect(waiting.where((a) => c.admissions.blocker(a) == null), isNotEmpty, reason: 'day $d, hour $hour');
        expect(waiting.where((a) => a.interviewAt?.isAfter(c.clock.now) ?? false), isNotEmpty);
        expect(waiting.where((a) => a.interviewAt == null), isNotEmpty);
        expect(waiting.where((a) => a.interviewAt?.weekday == DateTime.sunday), isEmpty);
      }
    }
  });

  test('library: renewals stop at two and at a waiting reader', () {
    final c = campusAt(tuesday);
    expect(c.library.renew('ln-2'), isTrue);
    expect(c.library.renew('ln-2'), isTrue);
    expect(c.library.renew('ln-2'), isFalse);
    c.library.reserve('b1', 's-3');
    expect(c.library.renew('ln-1'), isFalse);
    expect(c.library.overdue.length, 4);
    expect(c.library.loan('ln-3').fine(tuesday), 10);
  });

  test('library: nobody sits on two chairs', () {
    final c = campusAt(tuesday);
    expect(c.library.seats.values.toSet(), hasLength(c.library.seatsTaken));
    final seat = c.library.seats.keys.first;
    c.library.freeSeat(seat);
    expect(c.library.seats, isNot(contains(seat)));
  });

  test('health: one person in the room at a time, rest reaches the teacher', () {
    final c = campusAt(tuesday);
    final first = c.health.callNext()!;
    expect(first.token, 7);
    expect(c.health.callNext(), isNull);
    c.health.finish(first.id, note: 'Rest.', restDays: 2, medicines: {'Paracetamol 500': 'when needed'});
    expect(c.inbox.of(Cast.teacher).first.title, contains('rest for 2 days'));
    expect(c.health.shelf['Paracetamol 500'], 63);
    expect(c.health.callNext()!.token, 8);
  });

  test('parcels need the right code', () {
    final c = campusAt(tuesday);
    final p = c.gate.parcel('pc-1');
    expect(c.gate.handOver('pc-1', '0000'), isFalse);
    expect(c.gate.handOver('pc-1', p.otp), isTrue);
    expect(p.waiting, isFalse);
  });

  test('a guest who is turned away leaves a time, and the host hears', () {
    final c = campusAt(tuesday);
    c.gate.turnAway('vs-2');
    expect(c.gate.visitor('vs-2').outAt, tuesday);
    expect(c.inbox.of(Cast.warden).first.title, 'Suresh Kulkarni was turned away');
  });

  test('a bus that caught up says so once', () {
    final c = campusAt(tuesday);
    c.transit.reportDelay('r-lake', 10, 'Cattle on the road');
    expect(c.inbox.of(Cast.student).first.title, contains('10 min late'));
    c.transit.clearDelay('r-lake');
    expect(c.transit.trip('r-lake').delay, 0);
    expect(c.inbox.of(Cast.student).first.title, contains('on time again'));
    final told = c.inbox.of(Cast.student).length;
    c.transit.clearDelay('r-lake');
    expect(c.inbox.of(Cast.student), hasLength(told));
  });

  test('a job somebody takes themselves does not ring for them', () {
    final c = campusAt(tuesday);
    final before = c.inbox.of(Cast.fixer).length;
    c.jobs.take('jb-1', Cast.fixer);
    expect((c.jobs.byId('jb-1').status, c.jobs.byId('jb-1').assigneeId), (JobStatus.assigned, Cast.fixer));
    expect(c.inbox.of(Cast.fixer), hasLength(before));
    c.jobs.assign('jb-2', Cast.fixer, urgent: true);
    expect(c.inbox.of(Cast.fixer).first.title, startsWith('Urgent: '));
  });

  test('jobs go from complaint to stars', () {
    final c = campusAt(tuesday);
    final j = c.jobs.raise(kind: JobKind.power, title: 'Dead socket', detail: '', place: 'Kaveri 206', by: Cast.student);
    c.jobs.assign(j.id, Cast.fixer);
    c.jobs.start(j.id);
    c.jobs.finish(j.id, used: {'Bolts, box': 1});
    expect(c.jobs.parts['Bolts, box'], 8);
    c.jobs.confirm(j.id, 5);
    expect(j.open, isFalse);
  });

  test('a repair done twice keeps both notes and all its parts', () {
    final c = campusAt(tuesday);
    final stock = c.jobs.parts['Tap washer']!;
    c.jobs
      ..finish('jb-1', note: 'New washer.', used: {'Tap washer': 1})
      ..reopen('jb-1');
    final j = c.jobs.byId('jb-1');
    expect(j.status, JobStatus.assigned);
    expect(j.fixed, 'New washer. Used 1 tap washer.', reason: 'the next one sees what was tried');
    c.jobs.finish('jb-1', note: 'New seat as well.', used: {'Tap washer': 2, 'Bolts, box': 1});
    expect(j.fixed, 'New washer. New seat as well. Used 3 tap washers and 1 box of bolts.');
    expect(c.jobs.parts['Tap washer'], stock - 3);
  });

  test('a day that is closed opens again when money comes in', () {
    final at = ValueNotifier(tuesday);
    final c = Campus(clock: CampusClock(source: () => at.value), persist: false)..reset();
    final f = c.finance;
    expect(f.closedAt, isNull);
    f.closeDay(Cast.accounts);
    expect(f.closedAt, tuesday);
    expect(c.inbox.of(Cast.admin).first.title, 'The day is closed');
    at.value = tuesday.add(const Duration(minutes: 5));
    f.pay('iv-2', method: 'UPI');
    expect(f.closedAt, isNull);
    f.closeDay(Cast.accounts);
    expect(f.closedAt, at.value);
    expect(f.rollsToday, hasLength(2));
    at.value = tuesday.add(const Duration(days: 1));
    expect((f.closedAt, f.rollsToday.length), (null, 0));
  });

  test('whenever the app is opened, nobody works at night in the example day', () {
    for (var hour = 0; hour < 24; hour++) {
      final c = campusAt(DateTime(2026, 7, 14, hour, 25)), now = c.clock.now;
      void awake(DateTime? d, String what) {
        if (d == null || now.difference(d).inMinutes < 180) return;
        expect(d.hour, allOf(greaterThanOrEqualTo(6), lessThan(23)), reason: '$what at $d, opened at $hour');
        expect(d.isAfter(now), isFalse, reason: '$what at $d, opened at $hour');
      }

      for (final j in c.jobs.all) {
        for (final d in [j.raisedAt, j.assignedAt, j.startedAt, j.doneAt, j.confirmedAt]) {
          awake(d, j.title);
        }
        final order = [j.raisedAt, ?j.assignedAt, ?j.startedAt, ?j.doneAt, ?j.confirmedAt];
        for (var i = 1; i < order.length; i++) {
          expect(order[i].isBefore(order[i - 1]), isFalse, reason: '${j.title} goes back in time, opened at $hour');
        }
      }
      for (final p in c.outpass.all) {
        for (final d in [p.requestedAt, p.consentAt, p.approvedAt, p.outAt]) {
          awake(d, p.reason);
        }
        final order = [p.requestedAt, ?p.consentAt, ?p.approvedAt, ?p.outAt, ?p.inAt];
        for (var i = 1; i < order.length; i++) {
          expect(order[i].isBefore(order[i - 1]), isFalse, reason: '${p.reason} goes back in time, opened at $hour');
        }
        if (p.status == PassStatus.out) expect(p.backBy.isAfter(p.outAt!), isTrue, reason: '${p.reason}, opened at $hour');
      }
      for (final n in c.board.notices) {
        awake(n.at, n.title);
      }
      for (final a in c.admissions.all) {
        awake(a.since, a.name);
      }
      for (final t in c.chat.threads) {
        for (final (i, l) in t.lines.indexed) {
          awake(l.at, l.text);
          if (i > 0) expect(l.at.isBefore(t.lines[i - 1].at), isFalse, reason: '${l.text} opened at $hour');
        }
      }
      for (final p in c.gate.parcels) {
        awake(p.at, p.carrier);
      }
      for (final f in c.board.found) {
        awake(f.at, f.what);
      }
    }
  });

  test('families pay while the accounts officer looks on, those just reminded first', () {
    final c = campusAt(tuesday);
    final session = Session(c, persist: false)..enter(Role.accounts);
    final late = c.finance.outstanding.firstWhere((i) => i.studentId != Cast.student);
    c.finance.remind(late.id);
    final live = LiveCampus(c, session, seed: 5);
    final before = c.finance.paid.length;
    for (var i = 0; i < 400; i++) {
      live.beat();
    }
    expect(late.status, InvoiceStatus.paid);
    expect(c.finance.paid.length, greaterThan(before));
    expect(c.finance.outstanding.where((i) => i.studentId == Cast.student), hasLength(2), reason: 'the Sens pay by themselves');
    expect(c.finance.outstanding.length, greaterThan(4), reason: 'there is work left');
  });

  test('the hostel has eighty beds, seventy-nine of them taken', () {
    final c = campusAt(tuesday);
    expect(c.hostel.residents.length, 79);
    for (var f = 1; f <= 5; f++) {
      for (var r = 0; r < 8; r++) {
        final n = c.people.inRoom(HostelStore.roomNo(f, r)).length;
        expect(n, f == 5 && r == 7 ? 1 : 2, reason: HostelStore.roomNo(f, r));
      }
    }
  });

  test('a saved campus reads back exactly', () {
    final c = campusAt(tuesday);
    c.outpass.consent('op-2');
    c.canteen.place(Cast.student, {'chai': 2});
    c.finance.pay('iv-3', method: 'Card');
    c.safety.broadcast('Drill at noon', Cast.admin);
    c.leave.decide('lv-1', approve: false, reason: 'It is an exam week');
    c.papers.decide('pp-1', seal: false, reason: 'A bill is still open');
    c.gate.turnAway('vs-2');
    c.timetable.substitute(c.timetable.sessionById('a11@2026-7-15')!, 'p-thomas');
    c.admissions.enquire(name: 'A B', programmeId: 'des', city: 'Leh', phone: '1', source: 'Friend');
    final offered = c.admissions.at(Stage.offered).first;
    c.admissions.advance(offered.id);
    c.library.addBook(title: 'Riyaz', author: 'A. Teacher', shelf: 'LT 40', copies: 1, tone: 3, height: .8, thick: .4);
    final raw = c.encode();
    final d = Campus(clock: CampusClock.fixed(tuesday), persist: false);
    expect(d.decode(raw), isTrue);
    expect(jsonDecode(d.encode()), jsonDecode(raw));
    expect(d.nextId('x'), c.nextId('x'));
    final student = d.people.byId(d.admissions.byId(offered.id).studentId!);
    expect([student.name, student.phone, ...student.face.toJson()], [offered.name, offered.phone, ...offered.face.toJson()]);
    expect(d.library.books.first.tone, 3);
    final tomorrow = Campus(clock: CampusClock.fixed(tuesday.add(const Duration(days: 1))), persist: false);
    expect(tomorrow.decode(raw), isFalse, reason: 'every day starts fresh');
  });

  group('live campus', () {
    test('runs for an hour as every role without breaking', () {
      for (final role in Role.values) {
        var t = tuesday;
        final c = Campus(clock: CampusClock(source: () => t), persist: false)..reset();
        final s = Session(c, persist: false)..enter(role);
        final live = LiveCampus(c, s, seed: 7);
        for (var i = 0; i < 1200; i++) {
          t = t.add(LiveCampus.beatLength);
          live.beat();
        }
        expect(c.canteen.rail.length, lessThan(30), reason: role.name);
        jsonDecode(c.encode());
      }
    });

    test('cooks for the student but leaves the rail to the cook', () {
      var t = tuesday;
      final c = Campus(clock: CampusClock(source: () => t), persist: false)..reset();
      final s = Session(c, persist: false)..enter(Role.student);
      final live = LiveCampus(c, s, seed: 1);
      final o = c.canteen.place(Cast.student, {'chai': 1})!;
      for (var i = 0; i < 12; i++) {
        t = t.add(LiveCampus.beatLength);
        live.beat();
      }
      expect(o.status, OrderStatus.ready);
      s.enter(Role.cafeteria);
      final next = c.canteen.walkIn('s-3', {'chai': 1});
      for (var i = 0; i < 12; i++) {
        t = t.add(LiveCampus.beatLength);
        live.beat();
      }
      expect(next.status, OrderStatus.placed);
    });

    test('answers a message once', () {
      var t = tuesday;
      final c = Campus(clock: CampusClock(source: () => t), persist: false)..reset();
      final s = Session(c, persist: false)..enter(Role.student);
      final live = LiveCampus(c, s, seed: 1);
      c.chat.send('ch-2', Cast.student, 'Can we meet today?');
      final n = c.chat.thread('ch-2').lines.length;
      for (var i = 0; i < 20; i++) {
        t = t.add(LiveCampus.beatLength);
        live.beat();
      }
      expect(c.chat.thread('ch-2').lines.length, n + 1);
      expect(c.chat.typing, isEmpty);
    });
  });

  test('buses: progress runs from the first stop to the last', () {
    final c = campusAt(tuesday);
    c.transit.start('r-lake');
    expect(c.transit.progress('r-lake'), 0);
    for (var i = 0; i < 5; i++) {
      c.transit.roll('r-lake', 1);
      c.transit.arrive('r-lake');
    }
    expect(c.transit.trip('r-lake').status, TripStatus.finished);
    expect(c.transit.progress('r-lake'), 1);
  });

  test('gate counts only today', () {
    final c = campusAt(tuesday);
    final before = c.gate.inToday;
    c.gate.log(personId: 's-3', into: true);
    expect(c.gate.inToday, before + 1);
    expect(c.gate.visitorsWith(VisitorStatus.expected).length, 3);
  });

  test('formatting', () {
    expect(Fmt.count(1250000), '12,50,000');
    expect(Fmt.rupees(9800), '₹9,800');
    expect(Fmt.rupeesShort(1420000), '₹14.2 lakh');
    expect(Fmt.time(DateTime(2026, 1, 1, 0, 5)), '12:05\u00A0am');
    expect(Fmt.time(DateTime(2026, 1, 1, 14, 5)), '2:05\u00A0pm');
    expect(Fmt.day(tuesday.add(const Duration(days: 1)), tuesday), 'Tomorrow');
    expect(Fmt.ago(tuesday.subtract(const Duration(minutes: 12)), tuesday), '12 min ago');
    expect(Fmt.until(tuesday.add(const Duration(minutes: 90)), tuesday), 'in 1 h 30 min');
    expect([Fmt.list(const []), Fmt.list(const ['Ira']), Fmt.list(const ['Ira', 'Kabir']), Fmt.list(const ['Ira', 'Kabir', 'Meera'])], ['', 'Ira', 'Ira and Kabir', 'Ira, Kabir and Meera']);
    expect([for (final s in ['New ID card', 'LED tube', '']) Fmt.inside(s)], ['new ID card', 'LED tube', '']);
    expect(listFood(const ['Hakka noodles', 'Manchurian', 'Fried rice']), 'Hakka noodles, Manchurian and fried rice');
    expect(listFood(const ['Idli', 'Sambar'], inside: true), 'idli and sambar');
  });

  test('every class belongs to a known course and teacher', () {
    final c = campusAt(tuesday);
    for (final s in TimetableStore.slots) {
      expect(c.people.find(c.timetable.course(s.code).teacherId), isNotNull);
    }
    // Nobody teaches two rooms at once.
    for (var d = 1; d <= 6; d++) {
      for (final t in c.people.ofRole(Role.teacher)) {
        final day = c.timetable.teacherDay(t.id, DateTime(2026, 7, 12 + d));
        for (var i = 1; i < day.length; i++) {
          expect(day[i].start.isBefore(day[i - 1].end), isFalse, reason: '${t.name}, day $d');
        }
      }
    }
  });

  test('health queue is ordered by token', () {
    final c = campusAt(tuesday);
    expect(c.health.queue.map((v) => v.token), [7, 8]);
    expect(c.health.withStatus(VisitStatus.booked).length, 2);
  });
}
