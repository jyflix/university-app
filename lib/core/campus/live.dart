import 'dart:async';
import 'dart:math' as math;

import 'admissions.dart';
import 'campus.dart';
import 'canteen.dart';
import 'gate.dart';
import 'inbox.dart';
import 'jobs.dart';
import 'outpass.dart';
import 'people.dart';
import 'safety.dart';
import 'session.dart';
import 'store.dart';
import 'transit.dart';
import 'university.dart';

/// Plays everyone who is not holding the phone.
///
/// Whoever you are signed in as, the rest of the campus keeps working: the
/// kitchen cooks your order, buses roll, classmates vote, colleagues write
/// back. It never touches decisions that belong to one of the thirteen roles
/// you can switch to, so there is always something left for you to do there.
class LiveCampus {
  LiveCampus(this.campus, this.session, {int? seed}) : _dice = math.Random(seed);

  final Campus campus;
  final Session session;
  final math.Random _dice;
  Timer? _timer;
  int _beat = 0;
  final Map<String, int> _replyAt = {};
  final Map<String, int> _restUntil = {};

  static const beatLength = Duration(seconds: 3);

  void start() => _timer ??= Timer.periodic(beatLength, (_) => beat());

  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  /// At night all of it happens a third as often.
  bool _every(int beats, [int offset = 0]) => _beat % (_night ? beats * 3 : beats) == offset;
  bool get _night => campus.clock.night;
  T _pick<T>(List<T> from) => from[_dice.nextInt(from.length)];

  /// The students nobody can be.
  List<Person> get _others => [for (final p in campus.people.students) if (p.id != Cast.student) p];

  /// One step of campus life. Public so tests can drive it by hand.
  void beat() {
    if (!session.live || !session.signedIn) return;
    _beat++;
    campus.grove.ripen();
    _kitchen();
    _buses();
    _gate();
    _classroom();
    _crew();
    _clinic();
    _desk();
    _accounts();
    _safety();
    _chat();
  }

  void _kitchen() {
    final canteen = campus.canteen, now = campus.clock.now;
    final cooking = session.role == Role.cafeteria;
    if (!cooking) {
      // One order moves per beat, oldest first. Yours goes to the front, and
      // nobody lets you wait.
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
    if (!_every(cooking ? 7 : 15, 2) || canteen.withStatus(OrderStatus.placed).length >= (cooking ? 5 : 3)) return;
    // Nobody else takes the last portions.
    final dishes = [for (final d in canteen.menu) if (d.stock > 8) d];
    if (dishes.isEmpty) return;
    final who = _pick([for (final p in _others) if (canteen.liveOrderOf(p.id) == null) p]);
    final lines = {_pick(dishes).id: 1 + _dice.nextInt(2), if (_dice.nextBool()) _pick(dishes).id: 1};
    canteen.walkIn(who.id, lines, note: _dice.nextInt(5) == 0 ? _pick(const ['Less spicy', 'No onion', 'Pack it, please', 'Extra chutney']) : '');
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

  /// People walk through the gate until ten. Whoever left comes back in.
  void _gate() {
    // A host nobody can be answers for themselves.
    for (final v in campus.gate.visitorsWith(VisitorStatus.expected)) {
      if (!v.asked || v.welcome != null || Cast.byRole.containsValue(v.hostId)) continue;
      if (campus.clock.now.difference(v.expectedAt).inSeconds > 8) return campus.gate.answer(v.id, welcome: _dice.nextInt(6) > 0);
    }
    if (_night || !_every(session.role == Role.security ? 7 : 15)) return;
    final p = _pick(_others);
    if (campus.outpass.activeOf(p.id)?.status == PassStatus.out) return;
    campus.gate.log(
      personId: p.id,
      into: !(campus.gate.of(p.id).firstOrNull?.into ?? _dice.nextBool()),
      gate: _dice.nextInt(4) == 0 ? University.sideGate : University.mainGate,
    );
  }

  void _classroom() {
    for (final poll in campus.polls.all) {
      if (!poll.open) continue;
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

  /// Whoever nobody can be mends what they were given, and tries what was
  /// mended for them.
  void _crew() {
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

  void _clinic() {
    if (session.role != Role.health || !_every(12, 5) || campus.health.queue.length > 3) return;
    final p = _pick(_others);
    final v = campus.health.book(
      personId: p.id,
      reason: _pick(const ['Cold and cough', 'Cut on the hand', 'Dizzy after practice', 'Back pain', 'Follow-up visit']),
      at: campus.clock.now,
    );
    campus.health.arrive(v.id);
  }

  void _desk() {
    if (session.role != Role.admissions || _night) return;
    if (_every(16, 9) && campus.admissions.count(Stage.enquiry) < 14) {
      final a = campus.admissions.enquire(
        name: '${_pick(const ['Asmi', 'Rudra', 'Heena', 'Kelvin', 'Shreya', 'Imaad', 'Pavitra'])} ${_pick(const ['Rana', 'Thomas', 'Lal', 'Basu', 'Hussain', 'Shinde'])}',
        programmeId: _pick(AdmissionStore.programmes).id,
        city: _pick(const ['Pune', 'Leh', 'Imphal', 'Bhopal', 'Vizag', 'Dharwad']),
        phone: '97${10 + _dice.nextInt(80)}0 555${10 + _dice.nextInt(80)}',
        source: _pick(const ['Website', 'Phone call', 'Friend']),
        score: 55 + _dice.nextInt(42),
      );
      campus.inbox.sendRole(Role.admissions,
          glyph: InboxGlyph.admission,
          title: 'New enquiry from ${a.city}',
          body: '${a.name}, ${campus.admissions.programme(a.programmeId).name}.');
    }
    if (_every(11, 4) && campus.admissions.counter.length < 6) {
      campus.admissions.takeToken(_pick(const ['Document check', 'Fee question', 'New enquiry', 'Hostel form']));
    }
  }

  /// Families pay now and then, those who were just reminded first.
  void _accounts() {
    if (session.role != Role.accounts || !_every(9, 3)) return;
    final finance = campus.finance, now = campus.clock.now;
    if (finance.paid.where((i) => sameDay(i.paidAt!, now)).length >= 12) return;
    final due = [for (final i in finance.outstanding) if (i.studentId != Cast.student) i];
    if (due.isEmpty) return;
    final told = [for (final i in due) if (i.remindedAt != null) i]..sort((a, b) => b.remindedAt!.compareTo(a.remindedAt!));
    final next = told.isEmpty ? _pick(due) : told.first;
    finance.pay(next.id, method: _pick(const ['UPI', 'UPI', 'Card', 'Net banking']));
  }

  void _safety() {
    final safety = campus.safety;
    final e = safety.emergency;
    if (e != null) {
      final rest = [for (final p in campus.people.all) if (!e.safe.contains(p.id) && p.id != session.me.id) p]..shuffle(_dice);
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
        safety.resolve(a.id);
        return;
      }
    }
  }

  void _chat() {
    final me = session.me.id;
    for (final t in campus.chat.of(me)) {
      if (t.lines.isEmpty) continue;
      final last = t.lines.last;
      final fresh = campus.clock.now.difference(last.at).inSeconds < 40;
      final other = t.other(me);
      if (last.fromId != me || !fresh) {
        if (_replyAt.remove(t.id) != null) campus.chat.setTyping(t.id, other, on: false);
        continue;
      }
      final due = _replyAt[t.id];
      if (due == null) {
        _replyAt[t.id] = _beat + 2;
        campus.chat.setTyping(t.id, other, on: true);
      } else if (_beat >= due) {
        _replyAt.remove(t.id);
        campus.chat.send(t.id, other, _reply(campus.people.byId(other).role, last.text));
      }
    }
  }

  String _reply(Role role, String to) {
    final question = to.trim().endsWith('?');
    return switch (role) {
      Role.security || Role.health when _night => question ? 'Yes. Somebody is always up here.' : 'Noted. Good night.',
      _ when _night => question ? 'It is late. I will look at it in the morning.' : 'Thank you. Good night.',
      Role.teacher => question ? 'Come by at four, room 210. We will sort it out.' : 'Good. Show me in the next class.',
      Role.guardian => question ? 'Yes, that works for us.' : 'Thank you for telling me.',
      Role.warden => question ? 'Let me check the register and tell you by evening.' : 'Noted. Thank you.',
      Role.student => question ? 'Yes, I’ll do it today.' : 'Okay, thank you.',
      Role.security => question ? 'Yes. I am at the gate until ten.' : 'Noted in the book.',
      Role.cafeteria => question ? 'Give me ten minutes and it is done.' : 'Done. Come early, it goes fast.',
      Role.admin => question ? 'Please send it to my office and I will sign it.' : 'Thank you. I have made a note.',
      Role.facilities => question ? 'I can be there within the hour.' : 'On it.',
      _ => question ? 'Yes, I will confirm in a few minutes.' : 'Thank you, noted.',
    };
  }
}
