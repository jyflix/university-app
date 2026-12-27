import 'inbox.dart';
import 'link.dart';
import 'people.dart';
import 'store.dart';
import 'timetable.dart';

/// What the registrar said to a [Leave].
enum LeaveStatus { pending, approved, declined }

/// A request for leave by a member of staff, from one day to another, both
/// included. Once it is granted, their classes go to a colleague or are
/// cancelled.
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
    this.classIds = const [],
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

  /// The colleague who takes the classes. Null when none was named, or when they
  /// were not free for any of them.
  String? coverId;

  /// The classes that were handed over or cancelled when it was granted.
  List<String> classIds;

  int get days => daysBetween(from, to) + 1;
}

/// Leave for the staff. Teachers ask for it, the registrar decides.
///
/// Granting it changes the classes in [TimetableStore]. The registrar hears of
/// each request through the inbox, and whoever asked hears the answer.
class LeaveStore extends CampusStore {
  @override
  String get key => 'leave';

  final List<Leave> all = [];

  List<Leave> get pending => [
    for (final l in all)
      if (l.status == LeaveStatus.pending) l,
  ];
  List<Leave> of(String personId) => [
    for (final l in all)
      if (l.personId == personId) l,
  ];
  Leave byId(String id) => all.firstWhere((l) => l.id == id);

  /// Days of casual leave left this year, out of twelve.
  int balance(String personId) =>
      12 -
      all
          .where((l) => l.personId == personId && l.status == LeaveStatus.approved)
          .fold(0, (sum, l) => sum + l.days);

  /// Whether somebody has leave on [day] that the registrar has granted.
  bool away(String personId, DateTime day) => all.any(
    (l) =>
        l.personId == personId &&
        l.status == LeaveStatus.approved &&
        !day.isBefore(l.from) &&
        !day.isAfter(l.to),
  );

  /// Whether [personId] could take the class [s] for a colleague: they are not
  /// away and teach nothing else at that time.
  bool free(String personId, ClassSession s) =>
      !away(personId, s.date) && campus.timetable.clash(personId, s) == null;

  /// The classes somebody has to teach from one day to another, both included,
  /// their own and those they took over. Leaves out what has already begun.
  List<ClassSession> classesBetween(String personId, DateTime from, DateTime to) => [
    for (var d = from; !d.isAfter(to); d = DateTime(d.year, d.month, d.day + 1))
      for (final s in campus.timetable.teacherDay(personId, d))
        if (!s.cancelled && s.teacherId == personId && s.start.isAfter(now)) s,
  ];

  /// The classes a leave is about: those it would touch, or those it changed.
  List<ClassSession> classesOf(Leave l) => switch (l.status) {
    LeaveStatus.pending => classesBetween(l.personId, l.from, l.to),
    LeaveStatus.approved => [for (final id in l.classIds) ?campus.timetable.sessionById(id)],
    LeaveStatus.declined => const [],
  };

  /// Asks the registrar for leave. [coverId] is a colleague who would take the
  /// classes.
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

  /// Takes back a request the registrar has not answered.
  void withdraw(String id) {
    all.removeWhere((l) => l.id == id && l.status == LeaveStatus.pending);
    campus.inbox.forget(AppLink(LinkKind.leave, id));
    commit();
  }

  /// Grants the leave, or declines it with a [reason]. If it is granted, the
  /// colleague who stands in gets every class they are free for, and the other
  /// classes are cancelled.
  void decide(String id, {required bool approve, String? reason}) {
    final leave = pending.where((l) => l.id == id).firstOrNull;
    if (leave == null) return;
    final classes = classesOf(leave);
    leave
      ..status = approve ? LeaveStatus.approved : LeaveStatus.declined
      ..declineReason = approve ? null : reason
      ..decidedAt = now;
    if (approve) {
      final cover = leave.coverId;
      final taken = [
        for (final s in classes)
          if (cover != null && free(cover, s)) s,
      ];
      leave.classIds = [for (final s in classes) s.id];
      if (classes.isNotEmpty && taken.isEmpty) leave.coverId = null;
      campus.timetable
        ..handOver([
          for (final s in classes)
            if (!taken.contains(s)) s,
        ], null)
        ..handOver(taken, cover);
    }
    campus.inbox.send(
      to: leave.personId,
      glyph: InboxGlyph.leave,
      title: approve ? 'Your leave is granted' : 'Your leave was declined',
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
          personId: 'p-nalini',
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
          'cls': l.classIds,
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
            classIds: [for (final id in j['cls'] as List? ?? const []) id as String],
          ),
        ),
      );
    notifyListeners();
  }
}
