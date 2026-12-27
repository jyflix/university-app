import 'package:flutter/foundation.dart';

import 'campus.dart';

/// A JSON object, as [CampusStore.toJson] writes it.
typedef Json = Map<String, dynamic>;

/// One desk of the university: a part of the data, and the only actions that
/// may change it. Widgets read stores and call their actions. They never change
/// a record themselves.
///
/// An action changes its records, tells the people concerned through
/// [InboxStore], and ends with [commit].
abstract class CampusStore extends ChangeNotifier {
  late final Campus campus;

  /// The name under which this store is saved. It must not change, or saved days
  /// cannot be read.
  String get key;

  /// Fills the store with its part of the example day, and drops what was there.
  void seed();

  Json toJson();
  void fromJson(Json json);

  DateTime get now => campus.clock.now;

  /// A moment about [minutes] ago, for the example day. Nothing should have
  /// happened in the middle of the night, whenever the app is opened. So a time
  /// between [to] in the evening and [from] in the morning is moved into the hour
  /// after [to]. The order of events stays the same.
  @protected
  DateTime ago(int minutes, {int from = 7, int to = 21}) {
    // What happened in the last three hours may lie between six and ten.
    if (minutes < 180) (from, to) = (6, 22);
    final d = now.subtract(Duration(minutes: minutes));
    if (d.hour >= from && d.hour < to) return d;
    final evening = DateTime(d.year, d.month, d.day - (d.hour < from ? 1 : 0), to);
    return evening.add(d.difference(evening) * (1 / (24 - to + from)));
  }

  /// A moment [minutes] from now, for the example day. If that falls into the
  /// night, it is that many minutes after eight the next morning.
  @protected
  DateTime soon(int minutes) {
    const from = 8, to = 21;
    final d = now.add(Duration(minutes: minutes));
    if (now.hour >= from && sameDay(d, now) && d.hour < to) return d;
    return dayPlus(now, now.hour < from ? 0 : 1, from * 60 + minutes);
  }

  /// Called when the clock was turned by hand. A store moves the times of what is
  /// under way by the same amount, so that an order on the stove has not suddenly
  /// waited for ten hours.
  void turned(Duration by) {}

  /// Call after every change: rebuilds listeners and schedules a save.
  @protected
  void commit() {
    notifyListeners();
    campus.scheduleSave();
  }
}

/// Midnight at the start of the day of [d].
DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// Whether [a] and [b] are on the same day of the calendar.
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

/// A time as it is saved: milliseconds since 1970. [fromMs] reads it.
int? toMs(DateTime? d) => d?.millisecondsSinceEpoch;

/// The time that [toMs] wrote, or null.
DateTime? fromMs(Object? v) => v == null ? null : DateTime.fromMillisecondsSinceEpoch(v as int);

/// Reads a saved list, each entry with [read]. Empty when [raw] is null.
List<T> listOf<T>(Object? raw, T Function(Json) read) => [
  for (final e in (raw as List? ?? const [])) read((e as Map).cast<String, dynamic>()),
];

/// The value called [name], or [fallback] when there is none.
T enumOf<T extends Enum>(List<T> values, Object? name, T fallback) {
  for (final v in values) {
    if (v.name == name) return v;
  }
  return fallback;
}

/// Whether [text] names one of [things], which are single words in lower case. It
/// may be the plural, but it has to be the whole word: a keyboard is not a key.
bool mentions(String text, Iterable<String> things) {
  final words = text.toLowerCase().split(RegExp('[^a-z]+'));
  return things.any((t) => words.any((w) => w == t || w == '${t}s' || w == '${t}es'));
}

/// A number made from [text]. Unlike [Object.hashCode], it is the same on every
/// platform and in every run.
int stableHash(String text) {
  var h = 17;
  for (final unit in text.codeUnits) {
    h = (h * 31 + unit) & 0x3fffffff;
  }
  return h;
}

/// A small random generator. The same seed always gives the same numbers, so the
/// example day looks the same on every phone.
class Dice {
  Dice(int seed) : _state = (_times(seed, 2654435761) + 1013904223) & 0x7fffffff;
  int _state;

  /// The lower 31 bits of a product. It is worked out in two halves, because
  /// numbers in a browser are doubles. They would round the product, and the
  /// campus would come out differently there.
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
