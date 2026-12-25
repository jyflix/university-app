import 'dart:math' as math;

import '../fmt.dart';
import 'inbox.dart';
import 'link.dart';
import 'people.dart';
import 'store.dart';

enum Diet { veg, egg, meat }

enum MenuSection {
  breakfast('Breakfast'),
  meals('Meals'),
  snacks('Snacks'),
  drinks('Drinks and sweets');

  const MenuSection(this.label);
  final String label;
}

class Dish {
  Dish(this.id, this.name, this.section, this.price, this.minutes, this.diet, {this.note = '', this.allergens = const [], required this.stock});
  final String id;
  final String name;
  final MenuSection section;
  final int minutes;
  final Diet diet;
  final String note;
  final List<String> allergens;
  int price;

  /// Portions left today. Zero means sold out.
  int stock;

  bool get soldOut => stock <= 0;
}

enum OrderStatus { placed, cooking, ready, collected, cancelled }

/// The pink token.
class Order {
  Order({required this.id, required this.token, required this.personId, required this.lines, required this.total, required this.placedAt, this.status = OrderStatus.placed, this.note = '', this.cash = false, this.startedAt, this.readyAt, this.collectedAt, this.rating});
  final String id;
  final int token;
  final String personId;

  /// Dish id to quantity.
  final Map<String, int> lines;
  final int total;
  final DateTime placedAt;
  final String note;

  /// Paid at the counter, not from a wallet.
  final bool cash;
  OrderStatus status;
  DateTime? startedAt;
  DateTime? readyAt;
  DateTime? collectedAt;
  int? rating;

  int get items => lines.values.fold(0, (a, b) => a + b);
  bool get live => status == OrderStatus.placed || status == OrderStatus.cooking || status == OrderStatus.ready;
}

enum Meal {
  breakfast('Breakfast', 7.5, 9.5),
  lunch('Lunch', 12.5, 14.5),
  tea('Tea', 16.5, 18),
  dinner('Dinner', 19.5, 21.5);

  const Meal(this.label, this.from, this.to);
  final String label;
  final double from;
  final double to;

  /// The meal being served now, or the next one today or tomorrow.
  static Meal around(double hour) {
    for (final m in values) {
      if (hour < m.to) return m;
    }
    return breakfast;
  }
}

class CanteenStore extends CampusStore {
  @override
  String get key => 'canteen';

  final List<Dish> menu = [];
  final List<Order> orders = [];
  int _token = 0;

  /// Who is eating in the hostel mess, per meal.
  final Map<Meal, Map<String, bool>> _coming = {for (final m in Meal.values) m: {}};
  final Map<Meal, int> _baseCount = {};

  /// Food thrown away on each of the last seven days in kilograms, yesterday
  /// last.
  final List<double> waste = [];

  Dish dish(String id) => menu.firstWhere((d) => d.id == id);
  List<Dish> inSection(MenuSection s) => [for (final d in menu) if (d.section == s) d];
  Order order(String id) => orders.firstWhere((o) => o.id == id);
  List<Order> of(String personId) => [for (final o in orders) if (o.personId == personId) o];
  List<Order> withStatus(OrderStatus s) =>
      [for (final o in orders) if (o.status == s) o]..sort((a, b) => a.placedAt.compareTo(b.placedAt));
  List<Order> get rail => [for (final o in orders) if (o.live) o]..sort((a, b) => a.placedAt.compareTo(b.placedAt));
  Order? liveOrderOf(String personId) {
    for (final o in orders) {
      if (o.personId == personId && o.live) return o;
    }
    return null;
  }

  int get takingsToday =>
      orders.where((o) => o.status != OrderStatus.cancelled && sameDay(o.placedAt, now)).fold(0, (s, o) => s + o.total);
  int get servedToday => orders.where((o) => o.status == OrderStatus.collected && sameDay(o.placedAt, now)).length;

  /// Portions sold today per dish, best seller first.
  List<(Dish, int)> get bestSellers {
    final sold = <String, int>{};
    for (final o in orders) {
      if (o.status == OrderStatus.cancelled || !sameDay(o.placedAt, now)) continue;
      o.lines.forEach((id, n) => sold[id] = (sold[id] ?? 0) + n);
    }
    return [for (final e in sold.entries) (dish(e.key), e.value)]..sort((a, b) => b.$2.compareTo(a.$2));
  }

  /// Minutes until a new order would be ready.
  int get waitMinutes => 4 + withStatus(OrderStatus.placed).length * 2 + withStatus(OrderStatus.cooking).length;

  int priceOf(Map<String, int> lines) => lines.entries.fold(0, (s, e) => s + dish(e.key).price * e.value);

  /// Places an order and pays from the wallet. Returns null when the wallet
  /// refuses: too little money, or over the daily limit.
  Order? place(String personId, Map<String, int> lines, {String note = ''}) {
    final total = priceOf(lines);
    return lines.isEmpty || !campus.wallet.pay(personId, total, 'Annapurna Canteen') ? null : _add(personId, lines, note, cash: false);
  }

  /// Adds an order paid at the counter, without touching a wallet.
  Order walkIn(String personId, Map<String, int> lines, {String note = ''}) => _add(personId, lines, note, cash: true);

  Order _add(String personId, Map<String, int> lines, String note, {required bool cash}) {
    lines.forEach((id, n) => dish(id).stock = (dish(id).stock - n).clamp(0, 999));
    final o = Order(id: campus.nextId('or'), token: ++_token, personId: personId, lines: Map.of(lines), total: priceOf(lines), placedAt: now, note: note, cash: cash);
    orders.insert(0, o);
    commit();
    return o;
  }

  /// Moves an order one step along the rail.
  void advance(String id) {
    final o = order(id);
    switch (o.status) {
      case OrderStatus.placed:
        o
          ..status = OrderStatus.cooking
          ..startedAt = now;
      case OrderStatus.cooking:
        o
          ..status = OrderStatus.ready
          ..readyAt = now;
        campus.inbox.send(
            to: o.personId,
            glyph: InboxGlyph.food,
            title: 'Token ${o.token} is ready',
            body: 'Pick it up at counter 2.',
            link: AppLink(LinkKind.order, o.id));
      case OrderStatus.ready:
        o
          ..status = OrderStatus.collected
          ..collectedAt = now;
      case OrderStatus.collected || OrderStatus.cancelled:
        return;
    }
    commit();
  }

  /// Cancels an order that is not cooking yet and returns the money. Whoever
  /// ordered hears [why] when the kitchen does it.
  void cancel(String id, {String? why}) {
    final o = order(id);
    if (o.status != OrderStatus.placed) return;
    o.status = OrderStatus.cancelled;
    o.lines.forEach((dishId, n) => dish(dishId).stock += n);
    if (!o.cash) campus.wallet.refund(o.personId, o.total, 'Cancelled token ${o.token}');
    if (why != null && campus.people.find(o.personId) != null) {
      campus.inbox.send(
          to: o.personId,
          glyph: InboxGlyph.food,
          title: 'Token ${o.token} is cancelled',
          body: '$why ${o.cash ? 'The counter has ${Fmt.rupees(o.total)} for you.' : '${Fmt.rupees(o.total)} is back in your wallet.'}',
          link: AppLink(LinkKind.order, o.id));
    }
    commit();
  }

  void rate(String id, int stars) {
    order(id).rating = stars;
    commit();
  }

  double get averageRating {
    final r = [for (final o in orders) if (o.rating != null) o.rating!];
    return r.isEmpty ? 0 : r.reduce((a, b) => a + b) / r.length;
  }

  void setStock(String dishId, int n) {
    dish(dishId).stock = n.clamp(0, 999);
    commit();
  }

  void setPrice(String dishId, int price) {
    dish(dishId).price = price;
    commit();
  }

  // Hostel mess.
  bool? coming(Meal m, String personId) => _coming[m]![personId];
  int headcount(Meal m) => (_baseCount[m] ?? 0) + _coming[m]!.values.where((v) => v).length;
  void rsvp(Meal m, String personId, {required bool yes}) {
    _coming[m]![personId] = yes;
    commit();
  }

  /// What the hostel mess serves, by weekday (1 is Monday).
  static const mess = <int, Map<Meal, List<String>>>{
    1: {
      Meal.breakfast: ['Poha', 'Boiled eggs', 'Banana', 'Tea'],
      Meal.lunch: ['Rajma', 'Jeera rice', 'Phulka', 'Cucumber raita'],
      Meal.tea: ['Samosa', 'Cutting chai'],
      Meal.dinner: ['Mixed veg', 'Dal tadka', 'Phulka', 'Gulab jamun'],
    },
    2: {
      Meal.breakfast: ['Idli', 'Sambar', 'Coconut chutney', 'Coffee'],
      Meal.lunch: ['Kadhi pakora', 'Steamed rice', 'Aloo jeera', 'Phulka'],
      Meal.tea: ['Vada pav', 'Lemon tea'],
      Meal.dinner: ['Egg curry or paneer', 'Pulao', 'Phulka', 'Fruit custard'],
    },
    3: {
      Meal.breakfast: ['Aloo paratha', 'Curd', 'Pickle', 'Tea'],
      Meal.lunch: ['Sambar', 'Lemon rice', 'Beans poriyal', 'Papad'],
      Meal.tea: ['Corn chaat', 'Cutting chai'],
      Meal.dinner: ['Chole', 'Bhature', 'Onion salad', 'Kheer'],
    },
    4: {
      Meal.breakfast: ['Upma', 'Boiled eggs', 'Orange', 'Coffee'],
      Meal.lunch: ['Dal makhani', 'Steamed rice', 'Bhindi', 'Phulka'],
      Meal.tea: ['Bread pakora', 'Cutting chai'],
      Meal.dinner: ['Veg biryani', 'Mirchi salan', 'Raita', 'Jalebi'],
    },
    5: {
      Meal.breakfast: ['Masala dosa', 'Sambar', 'Chutney', 'Coffee'],
      Meal.lunch: ['Fish curry or malai kofta', 'Steamed rice', 'Cabbage thoran', 'Phulka'],
      Meal.tea: ['Kachori', 'Lemon tea'],
      Meal.dinner: ['Pav bhaji', 'Onion and lemon', 'Tawa pulao', 'Ice cream'],
    },
    6: {
      Meal.breakfast: ['Puri', 'Aloo sabzi', 'Halwa', 'Tea'],
      Meal.lunch: ['Chicken curry or shahi paneer', 'Jeera rice', 'Phulka', 'Salad'],
      Meal.tea: ['Bhel', 'Cutting chai'],
      Meal.dinner: ['Khichdi', 'Papad', 'Kadhi', 'Rasgulla'],
    },
    7: {
      Meal.breakfast: ['Chole kulche', 'Lassi', 'Watermelon', 'Tea'],
      Meal.lunch: ['Chicken or veg biryani', 'Raita', 'Salan', 'Double ka meetha'],
      Meal.tea: ['Pakora', 'Filter coffee'],
      Meal.dinner: ['Hakka noodles', 'Gobi Manchurian', 'Soup', 'Brownie'],
    },
  };

  static List<Dish> _menu() => [
        Dish('dosa', 'Masala dosa', MenuSection.breakfast, 55, 8, Diet.veg, note: 'Crisp, with sambar and two chutneys', stock: 34),
        Dish('idli', 'Idli vada', MenuSection.breakfast, 40, 4, Diet.veg, note: 'Two idlis, one vada', stock: 28),
        Dish('poha', 'Indori poha', MenuSection.breakfast, 30, 4, Diet.veg, note: 'Peanuts, sev and lime', allergens: const ['Peanuts'], stock: 40),
        Dish('paratha', 'Aloo paratha', MenuSection.breakfast, 45, 7, Diet.veg, note: 'With white butter and pickle', stock: 22),
        Dish('thali', 'Annapurna thali', MenuSection.meals, 85, 6, Diet.veg, note: 'Dal, two sabzis, rice, three phulkas, sweet', stock: 46),
        Dish('rajma', 'Rajma chawal', MenuSection.meals, 60, 5, Diet.veg, note: 'Slow-cooked since six in the morning', stock: 31),
        Dish('chole', 'Chole bhature', MenuSection.meals, 70, 9, Diet.veg, note: 'Two bhature, pickled onion', stock: 18),
        Dish('biryani', 'Chicken biryani', MenuSection.meals, 120, 8, Diet.meat, note: 'Dum-cooked, with salan', stock: 12),
        Dish('roll', 'Paneer roll', MenuSection.snacks, 65, 6, Diet.veg, note: 'Mint chutney, extra onion', stock: 26),
        Dish('bhurji', 'Egg bhurji pav', MenuSection.snacks, 50, 6, Diet.egg, note: 'Three eggs, two pavs', stock: 20),
        Dish('samosa', 'Samosa', MenuSection.snacks, 24, 2, Diet.veg, note: 'Two pieces with tamarind chutney', stock: 58),
        Dish('vadapav', 'Vada pav', MenuSection.snacks, 25, 3, Diet.veg, note: 'Dry garlic chutney', allergens: const ['Peanuts'], stock: 0),
        Dish('maggi', 'Masala Maggi', MenuSection.snacks, 35, 5, Diet.veg, note: 'Peas, onion, a lot of pepper', stock: 60),
        Dish('chai', 'Cutting chai', MenuSection.drinks, 12, 2, Diet.veg, note: 'Ginger and cardamom', stock: 140),
        Dish('coffee', 'Filter coffee', MenuSection.drinks, 20, 3, Diet.veg, note: 'Pulled, in a steel tumbler', stock: 90),
        Dish('lassi', 'Mango lassi', MenuSection.drinks, 45, 3, Diet.veg, note: 'Alphonso pulp, thick curd', stock: 24),
        Dish('soda', 'Nimbu soda', MenuSection.drinks, 25, 2, Diet.veg, note: 'Sweet, salt or both', stock: 52),
        Dish('jamun', 'Gulab jamun', MenuSection.drinks, 30, 1, Diet.veg, note: 'Two pieces, warm', stock: 36),
      ];

  @override
  void seed() {
    menu
      ..clear()
      ..addAll(_menu());
    orders.clear();
    _token = 0;
    final people = campus.people.students.where((p) => p.id != Cast.student).toList();
    final d = Dice(29);
    // Everything collected since the doors opened, then a rail with work on it.
    final open = now.difference(campus.clock.today.add(const Duration(hours: 7, minutes: 30))).inMinutes;
    final since = open < 90 ? 300.0 : math.min(300.0, open.toDouble());
    for (var i = 0; i < 41; i++) {
      final a = menu[d.next(menu.length)];
      final b = menu[d.next(menu.length)];
      final lines = {a.id: 1 + (d.chance(.2) ? 1 : 0), if (d.chance(.5)) b.id: 1};
      final at = now.subtract(Duration(minutes: (since - i * (since - 20) / 41).round()));
      orders.insert(
          0,
          Order(id: 'or-s$i', token: ++_token, personId: people[d.next(people.length)].id, lines: lines, total: priceOf(lines), placedAt: at, status: OrderStatus.collected, startedAt: at.add(const Duration(minutes: 1)), readyAt: at.add(const Duration(minutes: 6)), collectedAt: at.add(const Duration(minutes: 8)), rating: d.chance(.4) ? 3 + d.next(3) : null));
    }
    void live(int ago, String who, Map<String, int> lines, OrderStatus st, [String note = '']) {
      final at = now.subtract(Duration(minutes: ago));
      orders.insert(0, Order(id: 'or-l$_token', token: ++_token, personId: who, lines: lines, total: priceOf(lines), placedAt: at, status: st, note: note, startedAt: st == OrderStatus.placed ? null : at.add(const Duration(minutes: 1)), readyAt: st == OrderStatus.ready ? at.add(const Duration(minutes: 7)) : null));
    }

    live(11, people[4].id, {'thali': 1, 'lassi': 1}, OrderStatus.ready);
    live(8, people[27].id, {'dosa': 2}, OrderStatus.cooking, 'One without onion');
    live(6, people[11].id, {'biryani': 1, 'soda': 1}, OrderStatus.cooking);
    live(4, people[52].id, {'maggi': 1, 'chai': 2}, OrderStatus.placed);
    live(2, people[33].id, {'roll': 1}, OrderStatus.placed, 'Extra chutney');
    live(1, people[60].id, {'samosa': 2, 'chai': 1}, OrderStatus.placed);

    for (final m in Meal.values) {
      _coming[m]!.clear();
    }
    _baseCount
      ..clear()
      ..addAll({Meal.breakfast: 164, Meal.lunch: 238, Meal.tea: 121, Meal.dinner: 212});
    waste
      ..clear()
      ..addAll([14.2, 11.8, 12.6, 9.4, 10.1, 7.9, 8.3]);
    notifyListeners();
  }

  @override
  Json toJson() => {
        'token': _token,
        'menu': {for (final d in menu) d.id: [d.price, d.stock]},
        'coming': {for (final e in _coming.entries) e.key.name: e.value},
        'base': {for (final e in _baseCount.entries) e.key.name: e.value},
        'waste': waste,
        'orders': [
          for (final o in orders)
            {
              'id': o.id,
              't': o.token,
              'who': o.personId,
              'l': o.lines,
              'sum': o.total,
              'at': toMs(o.placedAt),
              'n': o.note,
              'cash': o.cash,
              's': o.status.name,
              'st': toMs(o.startedAt),
              'rd': toMs(o.readyAt),
              'cl': toMs(o.collectedAt),
              'r': o.rating,
            },
        ],
      };

  @override
  void fromJson(Json json) {
    _token = json['token'] as int;
    menu
      ..clear()
      ..addAll(_menu());
    final saved = json['menu'] as Map;
    for (final d in menu) {
      final v = saved[d.id] as List?;
      if (v == null) continue;
      d
        ..price = v[0] as int
        ..stock = v[1] as int;
    }
    for (final m in Meal.values) {
      _coming[m]!
        ..clear()
        ..addAll(((json['coming'] as Map)[m.name] as Map).cast<String, bool>());
      _baseCount[m] = (json['base'] as Map)[m.name] as int;
    }
    waste
      ..clear()
      ..addAll((json['waste'] as List).map((v) => (v as num).toDouble()));
    orders
      ..clear()
      ..addAll(listOf(
          json['orders'],
          (j) => Order(
                id: j['id'] as String,
                token: j['t'] as int,
                personId: j['who'] as String,
                lines: (j['l'] as Map).cast<String, int>(),
                total: j['sum'] as int,
                placedAt: fromMs(j['at'])!,
                note: j['n'] as String,
                cash: j['cash'] as bool,
                status: enumOf(OrderStatus.values, j['s'], OrderStatus.placed),
                startedAt: fromMs(j['st']),
                readyAt: fromMs(j['rd']),
                collectedAt: fromMs(j['cl']),
                rating: j['r'] as int?,
              )));
    notifyListeners();
  }
}

class WalletEntry {
  WalletEntry(this.amount, this.what, this.at);

  /// Positive when money came in.
  final int amount;
  final String what;
  final DateTime at;
}

/// Campus money for students. Guardians fill it and may cap a day's spending.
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

  int spentOn(String personId, DateTime day) => entries(personId)
      .where((e) => e.amount < 0 && sameDay(e.at, day))
      .fold(0, (s, e) => s - e.amount);
  int spentToday(String personId) => spentOn(personId, now);

  /// Why a payment would be refused, or null when it would go through.
  String? refusal(String personId, int amount) {
    if (balance(personId) < amount) return 'The wallet is short by ${Fmt.rupees(amount - balance(personId))}.';
    final cap = dailyLimit(personId);
    if (cap > 0 && spentToday(personId) + amount > cap) {
      return 'This goes over the daily limit of ${Fmt.rupees(cap)}.';
    }
    return null;
  }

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
          link: const AppLink(LinkKind.wallet));
    }
  }

  void _credit(String personId, int amount, String what) {
    _balance[personId] = balance(personId) + amount;
    _entries.putIfAbsent(personId, () => []).insert(0, WalletEntry(amount, what, now));
    commit();
  }

  void setDailyLimit(String personId, int amount) {
    _limit[personId] = amount;
    commit();
  }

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
          for (final e in _entries.entries) e.key: [for (final x in e.value) [x.amount, x.what, toMs(x.at)]],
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

enum InvoiceStatus { due, paid, waived }

class InvoiceLine {
  const InvoiceLine(this.what, this.amount);
  final String what;
  final int amount;
}

class Invoice {
  Invoice({required this.id, required this.studentId, required this.title, required this.lines, required this.due, this.status = InvoiceStatus.due, this.paidAt, this.method, this.concession = 0, this.concessionReason, this.remindedAt});
  final String id;
  final String studentId;
  final String title;
  final List<InvoiceLine> lines;
  final DateTime due;
  InvoiceStatus status;
  DateTime? paidAt;
  String? method;
  int concession;
  String? concessionReason;
  DateTime? remindedAt;

  int get gross => lines.fold(0, (s, l) => s + l.amount);
  int get amount => gross - concession;

  /// How it was paid, to follow a word: ` by UPI`, ` in cash`. Empty when
  /// nobody wrote it down.
  String get how => switch (method) {
        null => '',
        'UPI' => ' by UPI',
        'Cash' => ' in cash',
        final m => ' by ${m.toLowerCase()}',
      };
  String get receiptNo => 'R-${100000 + stableHash(id) % 900000}';
  bool overdue(DateTime now) => status == InvoiceStatus.due && dateOnly(due).isBefore(dateOnly(now));
}

/// Fees: raised by the accounts office, paid by guardians, stamped PAID.
class FinanceStore extends CampusStore {
  @override
  String get key => 'finance';

  final List<Invoice> all = [];

  /// Money collected on each of the last fourteen days, oldest first. The last
  /// entry is today, before anything paid inside the app.
  final List<int> daily = [];

  Invoice byId(String id) => all.firstWhere((i) => i.id == id);
  List<Invoice> of(String studentId) =>
      [for (final i in all) if (i.studentId == studentId) i]..sort((a, b) => a.due.compareTo(b.due));
  List<Invoice> dueFor(String studentId) => [for (final i in of(studentId)) if (i.status == InvoiceStatus.due) i];
  List<Invoice> get outstanding => [for (final i in all) if (i.status == InvoiceStatus.due) i]..sort((a, b) => a.due.compareTo(b.due));
  List<Invoice> get overdue => [for (final i in outstanding) if (i.overdue(now)) i];
  List<Invoice> get paid => [for (final i in all) if (i.status == InvoiceStatus.paid) i]..sort((a, b) => b.paidAt!.compareTo(a.paidAt!));

  int get billed => all.fold(0, (s, i) => s + i.amount);
  int get collected => all.where((i) => i.status == InvoiceStatus.paid).fold(0, (s, i) => s + i.amount);
  double get collectedShare => billed == 0 ? 0 : collected / billed;
  int get collectedToday => daily.last + _paidInApp.fold(0, (s, id) => s + byId(id).amount);
  final Set<String> _paidInApp = {};

  /// When the day roll was signed, the newest first.
  final List<DateTime> rolls = [];

  /// Rolls signed today.
  List<DateTime> get rollsToday => [for (final r in rolls) if (sameDay(r, now)) r];

  /// When today was closed. Null again as soon as more money has come in.
  DateTime? get closedAt {
    final last = rollsToday.firstOrNull;
    return last == null || paid.any((i) => i.paidAt!.isAfter(last)) ? null : last;
  }

  /// Closes the day. The registrar gets a copy of the roll.
  void closeDay(String byId) {
    final today = [for (final i in paid) if (sameDay(i.paidAt!, now)) i];
    rolls.insert(0, now);
    campus.inbox.sendRole(Role.admin,
        glyph: InboxGlyph.money,
        title: 'The day is closed',
        body: '${today.isEmpty ? 'No payments today.' : '${Fmt.rupees(today.fold(0, (s, i) => s + i.amount))} from ${Fmt.plural(today.length, 'payment')}.'} ${campus.people.byId(byId).name} signed the roll.',
        link: const AppLink(LinkKind.invoice));
    commit();
  }

  void pay(String id, {required String method, String? byId}) {
    final i = this.byId(id);
    if (i.status != InvoiceStatus.due) return;
    i
      ..status = InvoiceStatus.paid
      ..paidAt = now
      ..method = method;
    _paidInApp.add(id);
    final s = campus.people.byId(i.studentId);
    campus.inbox.sendRole(Role.accounts,
        glyph: InboxGlyph.money,
        title: '${s.name} paid ${Fmt.rupees(i.amount)}',
        body: '${i.title}, by $method.',
        link: AppLink(LinkKind.invoice, id));
    campus.inbox.send(
        to: i.studentId,
        glyph: InboxGlyph.money,
        title: '${i.title} is paid',
        body: 'Receipt ${i.receiptNo} is in your papers.',
        link: AppLink(LinkKind.invoice, id));
    if (s.guardianId != null && s.guardianId != byId) {
      campus.inbox.send(
          to: s.guardianId!,
          glyph: InboxGlyph.money,
          title: '${i.title} is paid',
          body: 'Receipt ${i.receiptNo}.',
          link: AppLink(LinkKind.invoice, id));
    }
    commit();
  }

  void remind(String id) {
    final i = byId(id)..remindedAt = now;
    final s = campus.people.byId(i.studentId);
    campus.inbox.send(
        to: s.guardianId ?? i.studentId,
        glyph: InboxGlyph.money,
        title: i.overdue(now) ? '${i.title} is overdue' : '${i.title} is due soon',
        body: '${Fmt.rupees(i.amount)} for ${s.first}.',
        link: AppLink(LinkKind.invoice, id));
    commit();
  }

  void concede(String id, int amount, String reason) {
    final i = byId(id)
      ..concession = amount
      ..concessionReason = reason;
    if (i.amount <= 0) i.status = InvoiceStatus.waived;
    campus.inbox.send(
        to: campus.people.byId(i.studentId).guardianId ?? i.studentId,
        glyph: InboxGlyph.money,
        title: '${Fmt.rupees(amount)} taken off ${i.title}',
        body: reason,
        link: AppLink(LinkKind.invoice, id));
    commit();
  }

  Invoice raise({required String studentId, required String title, required List<InvoiceLine> lines, required DateTime due}) {
    final i = Invoice(id: campus.nextId('iv'), studentId: studentId, title: title, lines: lines, due: due);
    all.insert(0, i);
    campus.inbox.send(
        to: campus.people.byId(studentId).guardianId ?? studentId,
        glyph: InboxGlyph.money,
        title: 'New invoice: $title',
        body: '${Fmt.rupees(i.amount)}, due ${Fmt.onDay(i.due, now)}.',
        link: AppLink(LinkKind.invoice, i.id));
    commit();
    return i;
  }

  @override
  void seed() {
    final t = campus.clock.today;
    DateTime day(int d) => DateTime(t.year, t.month, t.day + d);
    all
      ..clear()
      ..addAll([
        Invoice(id: 'iv-1', studentId: Cast.student, title: 'Tuition, this semester', due: day(-46), lines: const [InvoiceLine('Tuition', 84000), InvoiceLine('Laboratory', 6500), InvoiceLine('Library', 2000)], status: InvoiceStatus.paid, paidAt: day(-52).add(const Duration(hours: 19, minutes: 14)), method: 'UPI'),
        Invoice(id: 'iv-2', studentId: Cast.student, title: 'Mess fee, this quarter', due: day(6), lines: const [InvoiceLine('Meals, 90 days', 9200), InvoiceLine('Steam and gas', 600)]),
        Invoice(id: 'iv-3', studentId: Cast.student, title: 'Exam fee', due: day(12), lines: const [InvoiceLine('Five papers', 2500)]),
      ]);
    final d = Dice(211);
    var n = 10;
    for (final p in campus.people.students) {
      if (p.id == Cast.student || !d.chance(.55)) continue;
      final hosteller = p.room != null;
      final due = d.between(-12, 16);
      final settled = d.chance(.58);
      all.add(Invoice(
        id: 'iv-${n++}',
        studentId: p.id,
        title: hosteller ? 'Mess fee, this quarter' : 'Tuition, second half',
        due: day(due),
        lines: hosteller
            ? const [InvoiceLine('Meals, 90 days', 9200), InvoiceLine('Steam and gas', 600)]
            : const [InvoiceLine('Tuition', 42000), InvoiceLine('Laboratory', 3200)],
        status: settled ? InvoiceStatus.paid : InvoiceStatus.due,
        paidAt: settled ? day(-d.between(0, 13)).add(Duration(minutes: 540 + d.next(560))) : null,
        method: settled ? d.pick(const ['UPI', 'Card', 'Net banking', 'Cash']) : null,
      ));
    }
    _paidInApp.clear();
    rolls.clear();
    daily
      ..clear()
      ..addAll([
        for (var i = 13; i >= 0; i--)
          all.where((v) => v.paidAt != null && sameDay(v.paidAt!, day(-i))).fold(0, (s, v) => s + v.amount) + (i == 0 ? 0 : d.between(2, 9) * 4100),
      ]);
    notifyListeners();
  }

  @override
  Json toJson() => {
        'daily': daily,
        'inapp': _paidInApp.toList(),
        'rolls': [for (final r in rolls) toMs(r)],
        'all': [
          for (final i in all)
            {
              'id': i.id,
              'who': i.studentId,
              't': i.title,
              'l': [for (final l in i.lines) [l.what, l.amount]],
              'd': toMs(i.due),
              's': i.status.name,
              'p': toMs(i.paidAt),
              'm': i.method,
              'c': i.concession,
              'cr': i.concessionReason,
              'r': toMs(i.remindedAt),
            },
        ],
      };

  @override
  void fromJson(Json json) {
    daily
      ..clear()
      ..addAll((json['daily'] as List).cast<int>());
    _paidInApp
      ..clear()
      ..addAll((json['inapp'] as List).cast<String>());
    rolls
      ..clear()
      ..addAll([for (final r in json['rolls'] as List? ?? const []) fromMs(r)!]);
    all
      ..clear()
      ..addAll(listOf(
          json['all'],
          (j) => Invoice(
                id: j['id'] as String,
                studentId: j['who'] as String,
                title: j['t'] as String,
                lines: [for (final l in j['l'] as List) InvoiceLine(l[0] as String, l[1] as int)],
                due: fromMs(j['d'])!,
                status: enumOf(InvoiceStatus.values, j['s'], InvoiceStatus.due),
                paidAt: fromMs(j['p']),
                method: j['m'] as String?,
                concession: j['c'] as int,
                concessionReason: j['cr'] as String?,
                remindedAt: fromMs(j['r']),
              )));
    notifyListeners();
  }
}
