import 'dart:convert';

import 'package:campus/core/campus/admissions.dart';
import 'package:campus/core/campus/campus.dart';
import 'package:campus/core/campus/canteen.dart';
import 'package:campus/core/campus/classroom.dart';
import 'package:campus/core/campus/clock.dart';
import 'package:campus/core/campus/gate.dart';
import 'package:campus/core/campus/health.dart';
import 'package:campus/core/campus/hostel.dart';
import 'package:campus/core/campus/live.dart';
import 'package:campus/core/campus/people.dart';
import 'package:campus/core/campus/session.dart';
import 'package:campus/core/campus/timetable.dart';
import 'package:campus/core/campus/transit.dart';
import 'package:campus/core/fmt.dart';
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
    c.admissions.schedule(a.id, tuesday);
    expect(c.admissions.advance(a.id), isTrue);
    final people = c.people.all.length;
    expect(c.admissions.advance(a.id), isTrue);
    expect(a.stage, Stage.enrolled);
    expect(a.admissionNo, isNotNull);
    expect(c.people.all.length, people + 1);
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
    c.health.finish(first.id, note: 'Rest.', restDays: 2, medicines: ['Paracetamol 500']);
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

  test('jobs go from complaint to stars', () {
    final c = campusAt(tuesday);
    final j = c.jobs.raise(kind: JobKind.power, title: 'Dead socket', detail: '', place: 'Kaveri 206', by: Cast.student);
    c.jobs.assign(j.id, Cast.fixer);
    c.jobs.start(j.id);
    c.jobs.finish(j.id, used: {'Bolts, box': 1});
    expect(c.jobs.parts['Bolts, box'], 8);
    expect(j.waitingOn, Role.student);
    c.jobs.confirm(j.id, 5);
    expect(j.open, isFalse);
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
    expect(Fmt.time(DateTime(2026, 1, 1, 0, 5)), '12:05 am');
    expect(Fmt.time(DateTime(2026, 1, 1, 14, 5)), '2:05 pm');
    expect(Fmt.day(tuesday.add(const Duration(days: 1)), tuesday), 'Tomorrow');
    expect(Fmt.ago(tuesday.subtract(const Duration(minutes: 12)), tuesday), '12 min ago');
    expect(Fmt.until(tuesday.add(const Duration(minutes: 90)), tuesday), 'in 1 h 30 min');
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
