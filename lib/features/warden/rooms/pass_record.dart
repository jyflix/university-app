import '../../../core/core.dart';

/// How a student's earlier trips went. The pass with the id `except` is left
/// out.
class PassRecord {
  PassRecord(Campus c, String studentId, {String? except})
    : trips = [
        for (final p in c.outpass.of(studentId))
          if (p.status == PassStatus.returned && p.id != except) p,
      ];

  /// Finished ones, newest first.
  final List<Outpass> trips;

  /// How many of the [trips] ended late.
  int get late => trips.where((p) => p.inAt!.isAfter(p.backBy)).length;

  /// `Out twice before, always back in time`
  String get line => switch ((trips.length, late)) {
    (0, _) => 'No trips on record yet',
    (1, 0) => 'Out once before, back in time',
    (1, _) => 'Out once before, and back late',
    (final n, 0) => 'Out ${_times(n)} before, always back in time',
    (final n, final l) when l == n => 'Out ${_times(n)} before, late every time',
    (final n, final l) => 'Out ${_times(n)} before, late ${_times(l)}',
  };

  static String _times(int n) => switch (n) {
    1 => 'once',
    2 => 'twice',
    _ => '$n times',
  };
}

/// The time alone when [at] is today, otherwise with the day: `12:20 pm`,
/// `tomorrow at 9:00 pm`.
String hourOrDay(DateTime at, DateTime now) =>
    sameDay(at, now) ? Fmt.time(at) : Fmt.dayTimeIn(at, now);
