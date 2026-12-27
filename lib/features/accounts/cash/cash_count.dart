import '../../../core/core.dart';

/// The notes on the counter while a payment is counted.
class CashCount extends ChangeNotifier {
  CashCount(this.due);

  /// What the bill asks for.
  final int due;

  /// The notes there are, in rupees, largest first.
  static const values = [500, 200, 100, 50, 20, 10];

  final _notes = {for (final v in values) v: 0};
  int of(int value) => _notes[value]!;
  int get total => _notes.entries.fold(0, (s, e) => s + e.key * e.value);

  /// How many rupees are still missing. Negative when there is too much.
  int get short => due - total;
  bool get enough => short <= 0;

  /// The most notes that one pile can hold.
  static const most = 400;

  /// Puts [n] notes on the pile of [value], or takes them off when [n] is
  /// negative. Returns how many moved, negative for notes taken off.
  int add(int value, int n) {
    final before = of(value);
    final now = (before + n).clamp(0, most);
    if (now == before) return 0;
    _notes[value] = now;
    notifyListeners();
    return now - before;
  }

  void clear() {
    _notes.updateAll((_, _) => 0);
    notifyListeners();
  }

  /// Replaces what is on the counter with the sum that is due, in as few notes
  /// as possible. The sum is rounded up to the next ten, the smallest note.
  void exact() {
    _notes.addAll(split(due % 10 == 0 ? due : due + 10 - due % 10));
    notifyListeners();
  }

  /// How many of each note make up [sum], largest first. What is left below ten
  /// would be coins, and is not in the result.
  static Map<int, int> split(int sum) {
    final out = <int, int>{};
    for (final v in values) {
      out[v] = sum ~/ v;
      sum %= v;
    }
    return out;
  }
}
