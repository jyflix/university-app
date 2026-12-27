import 'package:campus/core/core.dart';

/// Everything on [c] that must never be true, whoever did what in which order:
/// more readers than books, somebody at two places, a pass that was used before
/// it was stamped. One line for each, and empty on a campus that makes sense:
///
///     expect(impossible(campus), isEmpty);
///
/// A new store gets its own checks here.
List<String> impossible(Campus c) {
  final wrong = <String>[];
  void check(bool fine, String what) => fine ? null : wrong.add(what);

  /// Checks the times [at] which the steps of one thing were taken. They must be
  /// in order, and after a step that is still missing there must be no other.
  void steps(String of, List<DateTime?> at) {
    final taken = at.takeWhile((d) => d != null).toList();
    check(at.skip(taken.length).every((d) => d == null), '$of leaves a step out');
    for (var i = 1; i < taken.length; i++) {
      check(!taken[i]!.isBefore(taken[i - 1]!), '$of takes step $i before step ${i - 1}');
    }
  }

  void once(String what, Iterable<Object?> all) => check(all.toSet().length == all.length, what);

  final canteen = c.canteen;
  for (final d in canteen.menu) {
    check(d.stock >= 0, '${d.stock} portions of ${d.name}');
  }
  once('a token twice', [for (final o in canteen.orders) o.token]);
  for (final o in canteen.orders) {
    if (o.status == OrderStatus.cancelled) continue;
    steps('order ${o.id}', [o.placedAt, o.startedAt, o.readyAt, o.collectedAt]);
    check(
      (o.startedAt, o.readyAt, o.collectedAt).tells(o.status),
      'order ${o.id} is ${o.status.name}',
    );
  }
  for (final p in c.people.all) {
    check(c.wallet.balance(p.id) >= 0, 'the wallet of ${p.name} is below zero');
  }

  for (final i in c.finance.all) {
    check(i.amount >= 0, '${i.id} is ${i.amount}');
    check((i.paidAt != null) == (i.status == InvoiceStatus.paid), '${i.id} is ${i.status.name}');
  }

  final library = c.library;
  for (final b in library.books) {
    check(library.available(b.id) >= 0, 'more readers than copies of ${b.title}');
  }
  once('somebody borrowed a book twice', [
    for (final l in library.openLoans) (l.bookId, l.personId),
  ]);
  once('somebody waits twice for a book', [for (final h in library.holds) (h.bookId, h.personId)]);
  once('somebody on two seats', library.seats.values.where((who) => who.isNotEmpty));
  check(
    library.seats.keys.every((s) => s >= 0 && s < library.seatsTotal),
    'a seat that is not there',
  );

  for (final r in TransitStore.routes) {
    final t = c.transit.trip(r.id);
    check(t.onBoard.length <= r.seats, '${t.onBoard.length} on the ${r.name} bus');
    check(
      t.status != TripStatus.finished || t.onBoard.isEmpty,
      'people sit on the ${r.name} bus at the end of its way',
    );
    check(
      t.leg >= 0 && t.leg < r.stops.length && t.legProgress >= 0 && t.legProgress <= 1,
      'the ${r.name} bus is off the road',
    );
    check(
      c.transit.progress(r.id) >= 0 && c.transit.progress(r.id) <= 1,
      'the ${r.name} bus drives past the end',
    );
  }

  final outside = <String>[];
  for (final p in c.outpass.all) {
    if (p.outAt != null && p.inAt == null) outside.add(p.studentId);
    // The warden may stamp an urgent one before a guardian signs.
    steps('pass ${p.id}', [
      p.requestedAt,
      if (p.approvedAt == null || p.consentAt != null) p.consentAt,
      p.approvedAt,
      p.outAt,
      p.inAt,
    ]);
    check(
      (p.outAt != null) == (p.status == PassStatus.out || p.status == PassStatus.returned),
      'pass ${p.id} is ${p.status.name}',
    );
    check(p.backBy.isAfter(p.leaveAt), 'pass ${p.id} ends before it begins');
  }
  once('somebody out on two passes', outside);
  for (final id in outside) {
    check(
      c.hostel.presenceOf(id) == Presence.out || c.hostel.presenceOf(id) == Presence.late,
      '$id is out and in the house',
    );
    check(!(c.gate.of(id).firstOrNull?.into ?? false), '$id is out and came in');
  }
  for (final p in c.people.students) {
    // The gate book, oldest line first. Nobody goes out twice without having
    // come back.
    final book = c.gate.of(p.id).reversed.toList();
    for (var i = 1; i < book.length; i++) {
      check(
        book[i].into != book[i - 1].into,
        '${p.id} went ${book[i].into ? 'in' : 'out'} twice, ${book[i - 1].id} and ${book[i].id}',
      );
    }
  }
  for (final v in c.gate.visitors) {
    if (v.status == VisitorStatus.turnedAway) continue;
    steps('visitor ${v.id}', [v.inAt, v.outAt]);
    check(
      (v.inAt != null, v.outAt != null) ==
          switch (v.status) {
            VisitorStatus.inside => (true, false),
            VisitorStatus.left => (true, true),
            _ => (false, false),
          },
      'visitor ${v.id} is ${v.status.name}',
    );
  }
  for (final p in c.gate.parcels) {
    steps('parcel ${p.id}', [p.at, p.collectedAt]);
  }

  for (final a in c.safety.alerts) {
    check(
      (a.status == AlertStatus.resolved) == (a.resolvedAt != null),
      'alert ${a.id} is ${a.status.name}',
    );
  }

  for (final MapEntry(key: part, value: n) in c.jobs.parts.entries) {
    check(n >= 0, '$n of $part');
  }
  for (final j in c.jobs.all) {
    steps('job ${j.id}', [j.raisedAt, j.assignedAt, j.startedAt, j.doneAt, j.confirmedAt]);
    check(
      (j.assigneeId != null) == (j.status != JobStatus.raised),
      'job ${j.id} is ${j.status.name} and with ${j.assigneeId}',
    );
  }

  final health = c.health;
  check(health.withStatus(VisitStatus.inRoom).length <= 1, 'two people in the room of the doctor');
  check(health.shelf.values.every((n) => n >= 0), 'less than nothing on the medicine shelf');
  for (final v in health.visits) {
    check(
      (v.seenAt != null) == (v.status == VisitStatus.done),
      'visit ${v.id} is ${v.status.name}',
    );
  }

  for (final p in c.hostel.residents) {
    check(
      c.people.inRoom(p.room!).length <= HostelStore.bedsPerRoom,
      'too many people in ${p.room}',
    );
  }
  for (final b in c.hostel.beds) {
    check(
      (b.room != null) == (b.status == BedStatus.given),
      'bed ${b.id} is ${b.status.name} and in ${b.room}',
    );
  }

  final admissions = c.admissions;
  for (final p in AdmissionStore.programmes) {
    check(
      admissions.filled(p.id) <= p.seats,
      '${admissions.filled(p.id)} on the ${p.seats} seats of ${p.name}',
    );
  }
  for (final a in admissions.all) {
    check(
      (a.admissionNo != null) == (a.stage == Stage.enrolled),
      'file ${a.id} is ${a.stage.name}',
    );
  }
  once('a number twice at the counter', [
    admissions.serving,
    for (final (n, _) in admissions.counter) n,
  ]);

  for (final e in c.board.events) {
    check(e.count <= e.seats, '${e.count} people for the ${e.seats} seats of ${e.title}');
  }
  for (final l in c.leave.all) {
    check(
      (l.decidedAt != null) == (l.status != LeaveStatus.pending),
      'leave ${l.id} is ${l.status.name}',
    );
    check(!l.to.isBefore(l.from), 'leave ${l.id} ends before it begins');
  }
  for (final p in c.papers.all) {
    check(
      (p.decidedAt != null) == (p.status != PaperStatus.asked),
      'paper ${p.id} is ${p.status.name}',
    );
  }
  for (final t in c.people.ofRole(Role.teacher)) {
    for (final s in c.timetable.teacherDay(t.id, c.clock.now)) {
      if (!s.cancelled && s.teacherId == t.id) {
        check(c.timetable.clash(t.id, s) == null, '${t.name} teaches in two rooms');
      }
    }
  }
  for (final p in c.people.students) {
    for (final t in c.attendance.tallies(p.id).values) {
      check(t.present <= t.held, '${p.name} came to more classes than there were');
    }
  }
  for (final p in c.polls.all) {
    check(
      p.votes.values.every((v) => v >= 0 && v < p.options.length),
      'a vote for nothing in ${p.id}',
    );
  }
  return wrong;
}

extension on (DateTime?, DateTime?, DateTime?) {
  /// Whether exactly those times are written down that an order in the state [s]
  /// must have.
  bool tells(OrderStatus s) =>
      ($1 != null, $2 != null, $3 != null) ==
      switch (s) {
        OrderStatus.cooking => (true, false, false),
        OrderStatus.ready => (true, true, false),
        OrderStatus.collected => (true, true, true),
        _ => (false, false, false),
      };
}
