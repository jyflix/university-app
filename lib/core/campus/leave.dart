import 'inbox.dart';
import 'link.dart';
import 'people.dart';
import 'store.dart';

enum LeaveStatus { pending, approved, declined }

/// A staff leave request. Approving it clears that person's classes.
class Leave {
  Leave({
    required this.id,
    required this.personId,
    required this.from,
    required this.to,
    required this.reason,
    required this.askedAt,
    this.status = LeaveStatus.pending,
    this.decidedAt,
    this.declineReason,
    this.coverId,
  });
  final String id;
  final String personId;
  final DateTime from;
  final DateTime to;
  final String reason;
  final DateTime askedAt;
  LeaveStatus status;
  DateTime? decidedAt;
  String? declineReason;

  /// Colleague who takes the classes, if one was named.
  String? coverId;

  int get days => daysBetween(from, to) + 1;
}

class LeaveStore extends CampusStore {
  @override
  String get key => 'leave';

  final List<Leave> all = [];

  List<Leave> get pending => [for (final l in all) if (l.status == LeaveStatus.pending) l];
  List<Leave> of(String personId) => [for (final l in all) if (l.personId == personId) l];
  Leave byId(String id) => all.firstWhere((l) => l.id == id);

  /// Days of casual leave left this year, out of twelve.
  int balance(String personId) =>
      12 -
      all
          .where((l) => l.personId == personId && l.status == LeaveStatus.approved)
          .fold(0, (sum, l) => sum + l.days);

  Leave ask({
    required String personId,
    required DateTime from,
    required DateTime to,
    required String reason,
    String? coverId,
  }) {
    final leave = Leave(
      id: campus.nextId('lv'),
      personId: personId,
      from: dateOnly(from),
      to: dateOnly(to),
      reason: reason,
      askedAt: now,
      coverId: coverId,
    );
    all.insert(0, leave);
    campus.inbox.send(
      to: Cast.admin,
      glyph: InboxGlyph.leave,
      title: '${campus.people.byId(personId).styled} asked for leave',
      body: '${leave.days} ${leave.days == 1 ? 'day' : 'days'}. $reason',
      link: AppLink(LinkKind.leave, leave.id),
    );
    commit();
    return leave;
  }

  /// Grants the leave, or says no and why.
  void decide(String id, {required bool approve, String? reason}) {
    final leave = byId(id)
      ..status = approve ? LeaveStatus.approved : LeaveStatus.declined
      ..declineReason = approve ? null : reason
      ..decidedAt = now;
    if (approve) {
      for (var d = leave.from; !d.isAfter(leave.to); d = DateTime(d.year, d.month, d.day + 1)) {
        for (final s in campus.timetable.teacherDay(leave.personId, d)) {
          if (s.cancelled || s.start.isBefore(now)) continue;
          leave.coverId == null
              ? campus.timetable.cancel(s)
              : campus.timetable.substitute(s, leave.coverId!);
        }
      }
    }
    campus.inbox.send(
      to: leave.personId,
      glyph: InboxGlyph.leave,
      title: approve ? 'Your leave is approved' : 'Your leave was declined',
      body: leave.declineReason ?? leave.reason,
      link: AppLink(LinkKind.leave, leave.id),
    );
    commit();
  }

  @override
  void seed() {
    // Nobody asks for a Sunday.
    DateTime workday(int days, [int before = 0]) {
      var d = dayPlus(now, days);
      while (d.weekday == DateTime.sunday || dayPlus(d, -before).weekday == DateTime.sunday) {
        d = dayPlus(d, 1);
      }
      return d;
    }

    final back = workday(3, 1), school = workday(1);
    all
      ..clear()
      ..addAll([
        Leave(
          id: 'lv-1',
          personId: 'p-nusrat',
          from: dayPlus(back, -1),
          to: back,
          reason: 'Presenting at the statistics conference in Kochi',
          askedAt: ago(300),
        ),
        Leave(
          id: 'lv-2',
          personId: 'p-vinay',
          from: school,
          to: school,
          reason: 'Daughter’s school admission',
          askedAt: ago(1200),
        ),
        Leave(
          id: 'lv-3',
          personId: Cast.teacher,
          from: dayPlus(now, -24),
          to: dayPlus(now, -23),
          reason: 'Family function',
          askedAt: dayPlus(now, -30, 11 * 60),
          status: LeaveStatus.approved,
          decidedAt: dayPlus(now, -29, 10 * 60),
        ),
      ]);
    notifyListeners();
  }

  @override
  Json toJson() => {
        'all': [
          for (final l in all)
            {
              'id': l.id,
              'who': l.personId,
              'from': toMs(l.from),
              'to': toMs(l.to),
              'why': l.reason,
              'at': toMs(l.askedAt),
              'st': l.status.name,
              'dec': toMs(l.decidedAt),
              'no': l.declineReason,
              'cover': l.coverId,
            },
        ],
      };

  @override
  void fromJson(Json json) {
    all
      ..clear()
      ..addAll(listOf(
          json['all'],
          (j) => Leave(
                id: j['id'] as String,
                personId: j['who'] as String,
                from: fromMs(j['from'])!,
                to: fromMs(j['to'])!,
                reason: j['why'] as String,
                askedAt: fromMs(j['at'])!,
                status: enumOf(LeaveStatus.values, j['st'], LeaveStatus.pending),
                decidedAt: fromMs(j['dec']),
                declineReason: j['no'] as String?,
                coverId: j['cover'] as String?,
              )));
    notifyListeners();
  }
}
