import '../../../../core/core.dart';

/// The attendance of today, and what it becomes if the next classes are missed.
/// [rate] and [overall] also take fractions of a class, for a finger between two
/// notches of the ruler.
class Forecast {
  const Forecast(this.tallies, this.ahead);

  /// Looks up to [reach] classes ahead: those of all courses that keep a register,
  /// or only those of [code]. Cancelled classes do not count.
  factory Forecast.of(Campus campus, Person who, DateTime now, {String? code, int reach = 10}) {
    final ahead = <ClassSession>[];
    final today = dateOnly(now);
    for (var d = 0; d < 60 && ahead.length < reach; d++) {
      for (final c in campus.timetable.sectionDay(
        who.section!,
        DateTime(today.year, today.month, today.day + d),
      )) {
        final counts = code == null
            ? TimetableStore.attended.contains(c.slot.code)
            : c.slot.code == code;
        if (counts && !c.cancelled && c.start.isAfter(now) && ahead.length < reach) ahead.add(c);
      }
    }
    return Forecast({
      for (final c in TimetableStore.attended) c: campus.attendance.tally(who.id, c),
    }, ahead);
  }

  /// The attendance of today by course code.
  final Map<String, Tally> tallies;

  /// The classes that would be missed, in order.
  final List<ClassSession> ahead;

  /// The tally of [code] once the student has missed the next [missed] classes of
  /// [ahead].
  Tally after(String code, int missed) {
    final t = tallies[code]!;
    return Tally(t.held + ahead.take(missed).where((c) => c.slot.code == code).length, t.present);
  }

  /// The attendance in [code] after [missed] more absences, 0 to 1.
  double rate(String code, double missed) => _between(missed, (n) => after(code, n).rate);

  /// The attendance in all courses together after [missed] more absences, 0 to 1.
  double overall(double missed) => _between(missed, (n) {
    final all = [for (final c in tallies.keys) after(c, n)];
    return all.fold(0, (s, t) => s + t.present) / all.fold(0, (s, t) => s + t.held);
  });

  /// Codes of the courses that are below the required attendance after [missed]
  /// more absences.
  List<String> under(int missed) => [
    for (final c in tallies.keys)
      if (after(c, missed).rate < University.attendanceBar) c,
  ];

  static double _between(double at, double Function(int) f) {
    final a = at.floor(), k = at - a;
    return k == 0 ? f(a) : f(a) * (1 - k) + f(a + 1) * k;
  }
}
