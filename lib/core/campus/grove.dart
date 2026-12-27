import 'store.dart';

/// The student's focus sessions. Each one that is finished is a tree in their
/// grove. No other role sees it, and it changes no other store.
class GroveStore extends CampusStore {
  @override
  String get key => 'grove';

  /// The finished sessions: (minutes, finished at, course code or empty).
  final List<(int, DateTime, String)> trees = [];

  /// The session that is running: (minutes, started at, course code or empty).
  /// It is saved, so the tree goes on growing while the app is closed.
  (int, DateTime, String)? growing;

  /// When the tree that is growing will be done.
  DateTime? get doneAt => growing?.$2.add(Duration(minutes: growing!.$1));

  int get minutesTotal => trees.fold(0, (s, t) => s + t.$1);

  /// Days in a row with at least one tree, up to today, or up to yesterday while
  /// today has none.
  int get streak {
    var n = 0;
    var d = dateOnly(now);
    if (!trees.any((t) => sameDay(t.$2, d))) d = DateTime(d.year, d.month, d.day - 1);
    while (trees.any((t) => sameDay(t.$2, d))) {
      n++;
      d = DateTime(d.year, d.month, d.day - 1);
    }
    return n;
  }

  /// Starts a session. Does nothing while another one is running.
  void begin(int minutes, String code) {
    if (growing != null) return;
    growing = (minutes, now, code);
    commit();
  }

  @override
  void turned(Duration by) {
    if (growing case (final minutes, final from, final code)?) {
      growing = (minutes, from.add(by), code);
    }
    notifyListeners();
  }

  void giveUp() {
    growing = null;
    commit();
  }

  /// Adds the running session to [trees] with its full length. It does not check
  /// whether the time is over: [ripen] does.
  void finish() {
    if (growing case (final minutes, final from, final code)?) {
      final done = from.add(Duration(minutes: minutes));
      growing = null;
      trees.add((minutes, done.isBefore(now) ? done : now, code));
      commit();
    }
  }

  /// Finishes the running session if its time is over. The live campus calls
  /// this, so that it also ends when its page is closed.
  void ripen() {
    if (doneAt case final at? when !at.isAfter(now)) finish();
  }

  @override
  void seed() {
    trees.clear();
    growing = null;
    final t = campus.clock.today;
    const plan = [
      (6, 25, 'MA202'),
      (5, 45, 'CS201'),
      (4, 25, 'CS203'),
      (4, 25, 'CS201'),
      (3, 50, 'HS204'),
      (2, 25, 'CS205'),
      (2, 45, 'CS201'),
      (1, 25, 'MA202'),
      (1, 25, 'MA202'),
    ];
    for (final (i, (day, min, code)) in plan.indexed) {
      trees.add((min, DateTime(t.year, t.month, t.day - day, 18 + i % 4, i * 7 % 60), code));
    }
    notifyListeners();
  }

  @override
  Json toJson() => {
    't': [
      for (final t in trees) [t.$1, toMs(t.$2), t.$3],
    ],
    if (growing case (final minutes, final from, final code)?) 'g': [minutes, toMs(from), code],
  };

  @override
  void fromJson(Json json) {
    trees
      ..clear()
      ..addAll([for (final t in json['t'] as List) (t[0] as int, fromMs(t[1])!, t[2] as String)]);
    growing = switch (json['g']) {
      [final int minutes, final int from, final String code] => (minutes, fromMs(from)!, code),
      _ => null,
    };
    notifyListeners();
    ripen();
  }
}
