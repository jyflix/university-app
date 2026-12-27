import 'package:flutter/foundation.dart';

import 'campus.dart';

typedef Json = Map<String, dynamic>;

/// One desk of the university: a slice of state plus the only actions that may
/// change it. Widgets read stores and call actions; they never edit models.
abstract class CampusStore extends ChangeNotifier {
  late final Campus campus;

  /// Name under which this store is saved.
  String get key;

  /// Fills the store with today's demo campus.
  void seed();

  Json toJson();
  void fromJson(Json json);

  DateTime get now => campus.clock.now;

  /// A moment [minutes] ago, for the example day. Whenever the app is opened,
  /// nothing has happened at night: the hours between [to] and [from] shrink
  /// into the one after [to]. What came first still comes first.
  @protected
  DateTime ago(int minutes, {int from = 7, int to = 21}) {
    // For the last three hours, people were still about until ten.
    if (minutes < 180) (from, to) = (6, 22);
    final d = now.subtract(Duration(minutes: minutes));
    if (d.hour >= from && d.hour < to) return d;
    final evening = DateTime(d.year, d.month, d.day - (d.hour < from ? 1 : 0), to);
    return evening.add(d.difference(evening) * (1 / (24 - to + from)));
  }

  /// A moment in [minutes], for the example day. What would fall into the night
  /// waits for the next morning at eight and as many minutes.
  @protected
  DateTime soon(int minutes) {
    const from = 8, to = 21;
    final d = now.add(Duration(minutes: minutes));
    if (now.hour >= from && sameDay(d, now) && d.hour < to) return d;
    return dayPlus(now, now.hour < from ? 0 : 1, from * 60 + minutes);
  }

  /// The clock was turned by hand. What is under way moves along with it: an
  /// order on the stove has not waited for ten hours all at once.
  void turned(Duration by) {}

  /// Call after every change: rebuilds listeners and schedules a save.
  @protected
  void commit() {
    notifyListeners();
    campus.scheduleSave();
  }
}

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

bool sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

/// The day [days] after that of [d], at midnight or [minute] minutes into it.
/// Where the clocks change, two days a year are not 24 hours long. So days are
/// counted on the calendar and never added up as a [Duration].
DateTime dayPlus(DateTime d, int days, [int minute = 0]) =>
    DateTime(d.year, d.month, d.day + days, 0, minute);

/// Days from [from] to [to] on the calendar, whatever the hour. Negative when
/// [to] comes first.
int daysBetween(DateTime from, DateTime to) => DateTime.utc(
  to.year,
  to.month,
  to.day,
).difference(DateTime.utc(from.year, from.month, from.day)).inDays;

int? toMs(DateTime? d) => d?.millisecondsSinceEpoch;
DateTime? fromMs(Object? v) => v == null ? null : DateTime.fromMillisecondsSinceEpoch(v as int);

List<T> listOf<T>(Object? raw, T Function(Json) read) => [
  for (final e in (raw as List? ?? const [])) read((e as Map).cast<String, dynamic>()),
];

T enumOf<T extends Enum>(List<T> values, Object? name, T fallback) {
  for (final v in values) {
    if (v.name == name) return v;
  }
  return fallback;
}

/// The same number for the same text on every platform and every run.
int stableHash(String text) {
  var h = 17;
  for (final unit in text.codeUnits) {
    h = (h * 31 + unit) & 0x3fffffff;
  }
  return h;
}

/// Small deterministic generator, so the same seed always builds the same campus.
class Dice {
  Dice(int seed) : _state = (_times(seed, 2654435761) + 1013904223) & 0x7fffffff;
  int _state;

  /// The lower 31 bits of a product. Taken in two halves, because a browser
  /// counts in doubles and would round it, and build another campus.
  static int _times(int a, int b) =>
      (((a >> 16) * b & 0x7fff) * 0x10000 + (a & 0xffff) * b) & 0x7fffffff;

  int next(int max) {
    _state = (_times(_state, 1103515245) + 12345) & 0x7fffffff;
    return (_state >> 8) % max;
  }

  double unit() => next(10000) / 10000;
  bool chance(double p) => unit() < p;
  T pick<T>(List<T> from) => from[next(from.length)];
  int between(int lo, int hi) => lo + next(hi - lo + 1);
}
