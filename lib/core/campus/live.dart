import 'dart:async';
import 'dart:math' as math;

import 'answers.dart';
import 'attendance.dart';
import 'campus.dart';
import 'canteen.dart';
import 'errands.dart';
import 'gate.dart';
import 'jobs.dart';
import 'outpass.dart';
import 'people.dart';
import 'safety.dart';
import 'session.dart';
import 'store.dart';
import 'transit.dart';
import 'university.dart';

/// Plays everybody on campus except the person who is signed in. This is the
/// part that a real server with real people would replace.
///
/// Whoever you are signed in as, the rest of the campus keeps working: the
/// kitchen cooks your order, buses roll, classmates vote, colleagues write
/// back. Most decisions of the thirteen roles you can switch to are left alone,
/// such as signing an outpass or granting leave, so there is always something
/// to do there.
class LiveCampus {
  LiveCampus(this.campus, this.session, {int? seed}) : _dice = math.Random(seed);

  final Campus campus;
  final Session session;
  final math.Random _dice;
  Timer? _timer;
  int _beat = 0;
  late final _errands = Errands(campus, _dice);
  final Map<String, int> _replyAt = {};
  final Map<String, int> _restUntil = {};

  static const beatLength = Duration(seconds: 3);

  void start() => _timer ??= Timer.periodic(beatLength, (_) => beat());

  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  /// Whether something that happens every so many [beats] is due. At night it
  /// happens a third as often. [offset] keeps things from falling together.
  bool _every(int beats, [int offset = 0]) => _beat % (_night ? beats * 3 : beats) == offset;
  bool get _night => campus.clock.night;
  T _pick<T>(List<T> from) => from[_dice.nextInt(from.length)];

  /// All students except the one you can sign in as.
  List<Person> get _others => [
    for (final p in campus.people.students)
      if (p.id != Cast.student) p,
  ];

  /// One step of campus life. Does nothing while nobody is signed in or the
  /// campus is set to stand still. Public so that tests can call it.
  void beat() {
    if (!session.live || !session.signedIn) return;
    _beat++;
    campus.grove.ripen();
    _kitchen();
    _buses();
    _gate();
    _classroom();
    _crew();
    _work();
    _safety();
    _chat();
  }

  void _kitchen() {
    final canteen = campus.canteen, now = campus.clock.now;
    final cooking = session.role == Role.cafeteria;
    if (!cooking) {
      // One order moves on per beat, the oldest first. Your own goes to the
      // front and is ready sooner.
      bool mine(Order o) => o.personId == session.me.id;
      for (final o in [...canteen.rail.where(mine), ...canteen.rail]) {
        final since = now.difference(o.readyAt ?? o.startedAt ?? o.placedAt).inSeconds;
        final due = switch (o.status) {
          OrderStatus.placed => since > (mine(o) ? 6 : 30),
          OrderStatus.cooking => since > (mine(o) ? 10 : 60),
          _ => !mine(o) && since > 40,
        };
        if (due) {
          canteen.advance(o.id);
          break;
        }
      }
    }
    if (canteen.paused) return;
    // Opens the counter again when a pause has run out.
    canteen.reopen();
    if (!_every(cooking ? 7 : 15, 2) ||
        canteen.withStatus(OrderStatus.placed).length >= (cooking ? 5 : 3)) {
      return;
    }
    // The last eight portions of a dish are left for you.
    final dishes = [
      for (final d in canteen.menu)
        if (d.stock > 8) d,
    ];
    if (dishes.isEmpty) return;
    final who = _pick([
      for (final p in _others)
        if (canteen.liveOrderOf(p.id) == null) p,
    ]);
    final lines = {
      _pick(dishes).id: 1 + _dice.nextInt(2),
      if (_dice.nextBool()) _pick(dishes).id: 1,
    };
    canteen.walkIn(
      who.id,
      lines,
      note: _dice.nextInt(5) == 0
          ? _pick(const ['Less spicy', 'No onion', 'Pack it, please', 'Extra chutney'])
          : '',
    );
  }

  /// Buses leave by the timetable. On the way a stop is a minute from the next.
  /// The bus of whoever holds the phone rolls too, but stops only for them.
  void _buses() {
    final transit = campus.transit;
    for (final r in TransitStore.routes) {
      final mine = session.role == Role.transport && r.driverId == session.me.id;
      final t = transit.trip(r.id);
      switch (t.status) {
        case TripStatus.running when t.legProgress < 1:
          transit.roll(r.id, .045 + _dice.nextDouble() * .02);
        case _ when mine:
          break;
        case TripStatus.running:
          transit.arrive(r.id);
        case TripStatus.finished:
          if (_beat < _restUntil.putIfAbsent(r.id, () => _beat + 6)) break;
          _restUntil.remove(r.id);
          transit.park(r.id);
        case TripStatus.parked:
          if (transit.leaves(r.id)) transit.start(r.id);
      }
    }
  }

  /// People walk in and out through the gate until ten in the evening. Whoever
  /// left comes back in, but not within twenty minutes.
  void _gate() {
    // A host you cannot sign in as answers the gate after a few seconds.
    for (final v in campus.gate.visitorsWith(VisitorStatus.expected)) {
      if (!v.asked || v.welcome != null || Cast.byRole.containsValue(v.hostId)) continue;
      if (campus.clock.now.difference(v.expectedAt).inSeconds > 8) {
        return campus.gate.answer(v.id, welcome: _dice.nextInt(6) > 0);
      }
    }
    // Whoever missed roll call turns up sooner or later.
    if (session.role != Role.security && _every(8)) {
      final back = campus.hostel.missing
          .where(
            (p) => p.id != Cast.student && campus.outpass.activeOf(p.id)?.status != PassStatus.out,
          )
          .firstOrNull;
      if (back != null) campus.gate.log(personId: back.id, into: true);
    }
    if (_night || !_every(session.role == Role.security ? 7 : 15)) return;
    final p = _pick(campus.people.commuters), last = campus.gate.of(p.id).firstOrNull;
    if (last != null && campus.clock.now.difference(last.at).inMinutes < 20) return;
    campus.gate.log(
      personId: p.id,
      into: last == null ? campus.clock.hour < 12 : !last.into,
      gate: _dice.nextInt(4) == 0 ? University.sideGate : University.mainGate,
    );
  }

  /// Classmates vote in polls. The teachers you cannot sign in as close their
  /// registers a few minutes after class, and answer students who question a mark.
  void _classroom() {
    final table = campus.timetable, marks = campus.attendance, now = campus.clock.now;
    if (_every(4, 1)) {
      for (final teacher in campus.people.ofRole(Role.teacher)) {
        if (teacher.id == Cast.teacher) continue;
        for (final s in table.teacherDay(teacher.id, now)) {
          if (s.teacherId == teacher.id && !s.cancelled && now.difference(s.end).inMinutes >= 4) {
            marks.closeByItself(s);
          }
        }
        for (final (s, who) in marks.questioned(teacher.id)) {
          if (now.difference(marks.registerFor(s).queries[who]!.at).inSeconds < 14) continue;
          _dice.nextInt(5) > 0
              ? marks.correct(s, who, Mark.present)
              : marks.uphold(s, who, 'I counted twice. Your seat was empty.');
        }
      }
    }
    for (final poll in campus.polls.all) {
      if (!poll.open) continue;
      if (!Cast.byRole.containsValue(poll.byId) && now.difference(poll.at).inMinutes >= 10) {
        campus.polls.close(poll.id);
        continue;
      }
      final waiting = [
        for (final p in campus.people.section(poll.section))
          if (!poll.votes.containsKey(p.id) && p.id != Cast.student) p,
      ];
      if (waiting.isEmpty) continue;
      for (var i = 0; i < math.min(2, waiting.length); i++) {
        campus.polls.vote(poll.id, waiting[i].id, _dice.nextInt(poll.options.length));
      }
    }
  }

  /// Technicians you cannot sign in as do the repairs they were given. Others
  /// you cannot sign in as confirm the repairs they asked for.
  void _crew() {
    campus.outages.runOut();
    final jobs = campus.jobs, now = campus.clock.now;
    bool plays(String? id) => id != null && !Cast.byRole.containsValue(id);
    bool due(DateTime? at, int seconds) => at != null && now.difference(at).inSeconds > seconds;
    for (final j in jobs.all) {
      switch (j.status) {
        case JobStatus.assigned when plays(j.assigneeId) && due(j.assignedAt, 20):
          return jobs.start(j.id);
        case JobStatus.started when plays(j.assigneeId) && due(j.startedAt, 40):
          return jobs.finish(j.id);
        case JobStatus.done when plays(j.raisedBy) && due(j.doneAt, 30):
          return jobs.confirm(j.id, 4 + _dice.nextInt(2));
        case _:
      }
    }
  }

  /// Brings new work to the desk of whoever is signed in.
  void _work() {
    final role = session.role!;
    if (_every(role == Role.health ? 30 : 45, 10)) _errands.bring(role);
    if (role == Role.admissions &&
        campus.admissions.hallOpen &&
        _every(11, 4) &&
        campus.admissions.counter.length < 6) {
      campus.admissions.takeToken(
        _pick(const ['Document check', 'Fee question', 'New enquiry', 'Hostel form']),
      );
    }
    if (role == Role.accounts) _families();
  }

  /// Families pay a bill now and then, and soon after they were reminded.
  void _families() {
    if (!_every(30, 14)) return;
    final finance = campus.finance, now = campus.clock.now;
    final due = [
      for (final i in finance.outstanding)
        if (i.studentId != Cast.student) i,
    ];
    final told = [
      for (final i in due)
        if (i.remindedAt case final at? when now.difference(at).inSeconds > 20) i,
    ];
    final paid = finance.paid.where((i) => sameDay(i.paidAt!, now)).length;
    // No more than a few pay in a day, so there is work left for the accounts
    // officer.
    final next = told.isNotEmpty && paid < 18
        ? told.first
        : (due.isNotEmpty && paid < 10 && _every(60, 14) ? _pick(due) : null);
    if (next != null) {
      finance.pay(next.id, method: _pick(const ['UPI', 'UPI', 'Card', 'Net banking']));
    }
  }

  void _safety() {
    final safety = campus.safety;
    final e = safety.emergency;
    if (e != null) {
      final rest = [
        for (final p in campus.people.all)
          if (!e.safe.contains(p.id) && p.id != session.me.id) p,
      ]..shuffle(_dice);
      for (final p in rest.take(5)) {
        safety.markSafe(p.id);
      }
    }
    if (session.role == Role.security) return;
    for (final a in safety.openAlerts) {
      final age = campus.clock.now.difference(a.at).inSeconds;
      if (a.status == AlertStatus.open && age > 5) {
        safety.respond(a.id, Cast.guard);
        return;
      }
      if (a.status == AlertStatus.responding && age > 45) {
        safety.resolve(a.id, by: a.responderId ?? Cast.guard);
        return;
      }
    }
  }

  /// People answer your chat messages after a moment, unless they have nothing
  /// to say to them.
  void _chat() {
    final me = session.me.id, now = campus.clock.now;
    for (final t in campus.chat.of(me)) {
      final last = t.lines.last, other = t.other(me);
      final words = last.fromId == me && now.difference(last.at).inSeconds < 40
          ? answer(campus.people.byId(other), last.text, campus.clock)
          : null;
      if (words == null) {
        if (_replyAt.remove(t.id) != null) campus.chat.setTyping(t.id, other, on: false);
        continue;
      }
      final due = _replyAt[t.id];
      if (due == null) {
        _replyAt[t.id] = _beat + 2;
        campus.chat.setTyping(t.id, other, on: true);
      } else if (_beat >= due) {
        _replyAt.remove(t.id);
        campus.chat.send(t.id, other, words);
      }
    }
  }
}
