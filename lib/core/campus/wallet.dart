import '../fmt.dart';
import 'inbox.dart';
import 'link.dart';
import 'people.dart';
import 'store.dart';

/// A payment from a wallet or into it.
class WalletEntry {
  WalletEntry(this.amount, this.what, this.at);

  /// In rupees. Positive when money came in, negative when it was spent.
  final int amount;
  final String what;
  final DateTime at;
}

/// The wallets: money for use on the campus, one for each person. All amounts
/// are in rupees.
///
/// The canteen ([Campus.canteen]) and the library ([Campus.library]) take money
/// from it. Students and their guardians top it up, and a guardian can limit
/// what is spent in a day. Fees are not paid from here: see [FinanceStore].
class WalletStore extends CampusStore {
  @override
  String get key => 'wallet';

  final Map<String, int> _balance = {};
  final Map<String, List<WalletEntry>> _entries = {};
  final Map<String, int> _limit = {};

  int balance(String personId) => _balance[personId] ?? 0;
  List<WalletEntry> entries(String personId) => _entries[personId] ?? const [];

  /// Most that can be spent in one day. Zero means no limit.
  int dailyLimit(String personId) => _limit[personId] ?? 0;

  int spentOn(String personId, DateTime day) =>
      entries(personId)
          .where((e) => e.amount < 0 && sameDay(e.at, day))
          .fold(0, (s, e) => s - e.amount);
  int spentToday(String personId) => spentOn(personId, now);

  /// Why a payment would be refused, or null when it would go through.
  String? refusal(String personId, int amount) {
    if (balance(personId) < amount) {
      return 'The wallet is short by ${Fmt.rupees(amount - balance(personId))}.';
    }
    final cap = dailyLimit(personId);
    if (cap > 0 && spentToday(personId) + amount > cap) {
      return 'This goes over the daily limit of ${Fmt.rupees(cap)}.';
    }
    return null;
  }

  /// Takes [amount] out of a wallet. Returns false and changes nothing when there
  /// is a [refusal].
  bool pay(String personId, int amount, String what) {
    if (refusal(personId, amount) != null) return false;
    _balance[personId] = balance(personId) - amount;
    _entries.putIfAbsent(personId, () => []).insert(0, WalletEntry(-amount, what, now));
    commit();
    return true;
  }

  void refund(String personId, int amount, String what) => _credit(personId, amount, what);

  void topUp(String studentId, int amount, {required String byId}) {
    final by = campus.people.byId(byId);
    _credit(studentId, amount, byId == studentId ? 'Added by UPI' : 'From ${by.name}');
    if (byId != studentId) {
      campus.inbox.send(
        to: studentId,
        glyph: InboxGlyph.money,
        title: '${Fmt.rupees(amount)} added to your wallet',
        body: 'From ${by.name}.',
        link: const AppLink(LinkKind.wallet),
      );
    }
  }

  void _credit(String personId, int amount, String what) {
    _balance[personId] = balance(personId) + amount;
    _entries.putIfAbsent(personId, () => []).insert(0, WalletEntry(amount, what, now));
    commit();
  }

  /// Sets the daily limit, zero for none. The student gets a message about it. An
  /// earlier one that is still unread is replaced, so that several changes in a
  /// row make only one message.
  void setDailyLimit(String personId, int amount) {
    if (dailyLimit(personId) == amount) return;
    _limit[personId] = amount;
    final by = campus.people.find(campus.people.byId(personId).guardianId);
    if (by != null) {
      campus.inbox
        ..forget(limit)
        ..send(
          to: personId,
          glyph: InboxGlyph.money,
          title: '${by.first} changed your daily limit',
          body: amount == 0
              ? 'There is none any more.'
              : '${Fmt.rupees(amount)} a day from now on.',
          link: limit,
        );
    }
    commit();
  }

  /// The link to the page on which the daily limit is shown or set.
  static const limit = AppLink(LinkKind.wallet, 'limit');

  @override
  void seed() {
    _balance
      ..clear()
      ..[Cast.student] = 640
      ..[Cast.teacher] = 1150;
    _limit
      ..clear()
      ..[Cast.student] = 300;
    final t = campus.clock.today;
    DateTime at(int day, int h, int m) => DateTime(t.year, t.month, t.day + day, h, m);
    _entries
      ..clear()
      ..[Cast.student] = [
        WalletEntry(-67, 'Annapurna Canteen', at(-1, 17, 10)),
        WalletEntry(-85, 'Annapurna Canteen', at(-1, 13, 4)),
        WalletEntry(-40, 'Laundry, Kaveri House', at(-2, 19, 30)),
        WalletEntry(-120, 'Annapurna Canteen', at(-2, 13, 15)),
        WalletEntry(1000, 'From Sunil Sen', at(-3, 20, 42)),
        WalletEntry(-36, 'Photocopies, Peepal Library', at(-3, 15, 20)),
        WalletEntry(-55, 'Annapurna Canteen', at(-4, 9, 5)),
        WalletEntry(-97, 'Annapurna Canteen', at(-5, 13, 33)),
        WalletEntry(-24, 'Annapurna Canteen', at(-6, 17, 48)),
      ]
      ..[Cast.teacher] = [
        WalletEntry(-85, 'Annapurna Canteen', at(-1, 13, 20)),
        WalletEntry(-20, 'Annapurna Canteen', at(-1, 11, 2)),
      ];
    notifyListeners();
  }

  @override
  Json toJson() => {
    'b': _balance,
    'l': _limit,
    'e': {
      for (final e in _entries.entries)
        e.key: [
          for (final x in e.value) [x.amount, x.what, toMs(x.at)],
        ],
    },
  };

  @override
  void fromJson(Json json) {
    _balance
      ..clear()
      ..addAll((json['b'] as Map).cast<String, int>());
    _limit
      ..clear()
      ..addAll((json['l'] as Map).cast<String, int>());
    _entries.clear();
    (json['e'] as Map).forEach((id, list) {
      _entries[id as String] = [
        for (final x in list as List) WalletEntry(x[0] as int, x[1] as String, fromMs(x[2])!),
      ];
    });
    notifyListeners();
  }
}
