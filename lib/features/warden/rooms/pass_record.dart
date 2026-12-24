import '../../../core/core.dart';

/// How somebody's earlier trips went.
class PassRecord {
  PassRecord(Campus c, String studentId, {String? except}) : trips = [for (final p in c.outpass.of(studentId)) if (p.status == PassStatus.returned && p.id != except) p];

  /// Finished ones, newest first.
  final List<Outpass> trips;

  int get late => trips.where((p) => p.inAt!.isAfter(p.backBy)).length;

  /// `Out 3 times before, always back in time`
  String get line => switch ((trips.length, late)) {
        (0, _) => 'No trips on record yet',
        (1, 0) => 'Out once before, back in time',
        (1, _) => 'Out once before, and back late',
        (final n, 0) => 'Out $n times before, always back in time',
        (final n, final l) when l == n => 'Out $n times before, late every time',
        (final n, 1) => 'Out $n times before, late once',
        (final n, final l) => 'Out $n times before, late $l times',
      };
}
