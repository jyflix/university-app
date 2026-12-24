import '../../../core/core.dart';

/// The notes on the counter while a payment is counted.
class CashCount extends ChangeNotifier {
  CashCount(this.due);

  /// What the bill asks for.
  final int due;

  /// Largest first, the way they are counted.
  static const values = [500, 200, 100, 50, 20, 10];

  final _notes = {for (final v in values) v: 0};
  int of(int value) => _notes[value]!;
  int get total => _notes.entries.fold(0, (s, e) => s + e.key * e.value);

  /// Still missing. Negative when there is too much.
  int get short => due - total;
  bool get enough => short <= 0;

  /// Nobody pays with more notes than this in one pile.
  static const most = 400;

  /// Puts [n] notes on a pile, or takes them off. Returns how many moved.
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

  /// Puts down exactly what is asked, in as few notes as possible. What is
  /// smaller than the smallest note comes back as change.
  void exact() {
    _notes.addAll(split(due % 10 == 0 ? due : due + 10 - due % 10));
    notifyListeners();
  }

  /// The notes that make up [sum], largest first. A rest below ten is coins.
  static Map<int, int> split(int sum) {
    final out = <int, int>{};
    for (final v in values) {
      out[v] = sum ~/ v;
      sum %= v;
    }
    return out;
  }
}
