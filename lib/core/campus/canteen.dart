import 'dart:math' as math;

import '../fmt.dart';
import 'inbox.dart';
import 'link.dart';
import 'people.dart';
import 'store.dart';

/// What a dish contains, for people who do not eat everything.
enum Diet { veg, egg, meat }

/// A part of the canteen's menu.
enum MenuSection {
  breakfast('Breakfast'),
  meals('Meals'),
  snacks('Snacks'),
  drinks('Drinks and sweets');

  const MenuSection(this.label);
  final String label;
}

/// A dish of the canteen, with its price in rupees and the [minutes] it takes
/// to make.
class Dish {
  Dish(
    this.id,
    this.name,
    this.section,
    this.price,
    this.minutes,
    this.diet, {
    this.note = '',
    this.allergens = const [],
    required this.stock,
  });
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

/// How far an order is. It takes the first four steps in this order, and can be
/// cancelled only while it is [placed].
enum OrderStatus { placed, cooking, ready, collected, cancelled }

/// An order in the canteen. On the screen it is a pink slip with its [token],
/// the number that is called out.
class Order {
  Order({
    required this.id,
    required this.token,
    required this.personId,
    required this.lines,
    required this.total,
    required this.placedAt,
    this.status = OrderStatus.placed,
    this.note = '',
    this.cash = false,
    this.startedAt,
    this.readyAt,
    this.collectedAt,
    this.rating,
    this.why,
  });
  final String id;
  final int token;
  final String personId;

  /// Dish id to quantity.
  final Map<String, int> lines;
  final int total;
  DateTime placedAt;
  final String note;

  /// Whether it was paid at the counter and not from a wallet.
  final bool cash;
  OrderStatus status;
  DateTime? startedAt;
  DateTime? readyAt;
  DateTime? collectedAt;
  int? rating;

  /// Why the kitchen cancelled it: `Paneer roll ran out`.
  String? why;

  int get items => lines.values.fold(0, (a, b) => a + b);
  bool get live =>
      status == OrderStatus.placed || status == OrderStatus.cooking || status == OrderStatus.ready;
}

/// A meal in the hostel mess. It is served between [from] and [to], in hours
/// after midnight.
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

/// The kitchen: the canteen, where dishes are ordered and paid one by one, and
/// the hostel mess, which cooks the same for everybody.
///
/// Everybody can order. The cook moves the orders along the rail, looks after
/// stock and prices, and may stop new orders for a while. Orders are paid from
/// the wallet ([Campus.wallet]), and a cancelled one is paid back there. For the
/// mess, residents say whether they come, and the cook sees how many to cook
/// for.
class CanteenStore extends CampusStore {
  @override
  String get key => 'canteen';

  final List<Dish> menu = [];
  final List<Order> orders = [];
  int _token = 0;

  /// What people have put on their tray and not ordered yet: person id to dish id
  /// to quantity. It is kept while they look at other pages.
  final Map<String, Map<String, int>> trays = {};

  /// Who has said whether they eat in the hostel mess: meal to person id to
  /// answer.
  final Map<Meal, Map<String, bool>> _coming = {for (final m in Meal.values) m: {}};
  final Map<Meal, int> _baseCount = {};

  /// Food thrown away on each of the last seven days in kilograms, yesterday
  /// last.
  final List<double> waste = [];

  Dish dish(String id) => menu.firstWhere((d) => d.id == id);
  List<Dish> inSection(MenuSection s) => [
    for (final d in menu)
      if (d.section == s) d,
  ];
  Order order(String id) => orders.firstWhere((o) => o.id == id);
  List<Order> of(String personId) => [
    for (final o in orders)
      if (o.personId == personId) o,
  ];
  List<Order> withStatus(OrderStatus s) => [
    for (final o in orders)
      if (o.status == s) o,
  ]..sort((a, b) => a.placedAt.compareTo(b.placedAt));

  /// The orders that are not collected or cancelled, oldest first. In the kitchen
  /// they hang on a rail.
  List<Order> get rail => [
    for (final o in orders)
      if (o.live) o,
  ]..sort((a, b) => a.placedAt.compareTo(b.placedAt));
  Order? liveOrderOf(String personId) {
    for (final o in orders) {
      if (o.personId == personId && o.live) return o;
    }
    return null;
  }

  int get takingsToday => orders
      .where((o) => o.status != OrderStatus.cancelled && sameDay(o.placedAt, now))
      .fold(0, (s, o) => s + o.total);
  int get servedToday =>
      orders.where((o) => o.status == OrderStatus.collected && sameDay(o.placedAt, now)).length;

  /// Portions sold today per dish, best seller first.
  List<(Dish, int)> get bestSellers {
    final sold = <String, int>{};
    for (final o in orders) {
      if (o.status == OrderStatus.cancelled || !sameDay(o.placedAt, now)) continue;
      o.lines.forEach((id, n) => sold[id] = (sold[id] ?? 0) + n);
    }
    return [for (final e in sold.entries) (dish(e.key), e.value)]
      ..sort((a, b) => b.$2.compareTo(a.$2));
  }

  /// Until when nobody can order from a phone, so that the kitchen can catch up.
  /// Null when it was not paused.
  DateTime? pausedUntil;
  bool get paused => pausedUntil?.isAfter(now) ?? false;

  /// Stops orders from phones for [minutes]. If they are paused already, it lasts
  /// that much longer.
  void pause(int minutes) {
    pausedUntil = (paused ? pausedUntil! : now).add(Duration(minutes: minutes));
    commit();
  }

  /// Ends the pause. Everybody with something on their tray hears about it.
  void reopen() {
    if (pausedUntil == null) return;
    pausedUntil = null;
    for (final e in trays.entries) {
      if (e.value.isEmpty) continue;
      campus.inbox.send(
        to: e.key,
        glyph: InboxGlyph.food,
        title: 'The kitchen takes orders again',
        body: 'Your tray is as you left it.',
        link: const AppLink(LinkKind.order),
      );
    }
    commit();
  }

  /// Minutes until a new order would be ready.
  int get waitMinutes =>
      4 + withStatus(OrderStatus.placed).length * 2 + withStatus(OrderStatus.cooking).length;

  int priceOf(Map<String, int> lines) =>
      lines.entries.fold(0, (s, e) => s + dish(e.key).price * e.value);

  /// Places an order and pays from the wallet. Returns null while orders are
  /// paused, when a dish has run out, or when the wallet refuses: too little
  /// money, or over the daily limit.
  Order? place(String personId, Map<String, int> lines, {String note = ''}) {
    if (paused || lines.isEmpty || lines.entries.any((e) => e.value > dish(e.key).stock)) {
      return null;
    }
    return campus.wallet.pay(personId, priceOf(lines), 'Annapurna Canteen')
        ? _add(personId, lines, note, cash: false)
        : null;
  }

  /// Adds an order paid at the counter, without touching a wallet.
  Order walkIn(String personId, Map<String, int> lines, {String note = ''}) =>
      _add(personId, lines, note, cash: true);

  Order _add(String personId, Map<String, int> lines, String note, {required bool cash}) {
    lines.forEach((id, n) => dish(id).stock = (dish(id).stock - n).clamp(0, 999));
    final o = Order(
      id: campus.nextId('or'),
      token: ++_token,
      personId: personId,
      lines: Map.of(lines),
      total: priceOf(lines),
      placedAt: now,
      note: note,
      cash: cash,
    );
    orders.insert(0, o);
    commit();
    return o;
  }

  @override
  void turned(Duration by) {
    pausedUntil = pausedUntil?.add(by);
    for (final o in rail) {
      o
        ..placedAt = o.placedAt.add(by)
        ..startedAt = o.startedAt?.add(by)
        ..readyAt = o.readyAt?.add(by);
    }
    notifyListeners();
  }

  /// Moves an order on by one step: placed, cooking, ready, collected. Whoever
  /// ordered hears when it is ready.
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
          link: AppLink(LinkKind.order, o.id),
        );
      case OrderStatus.ready:
        o
          ..status = OrderStatus.collected
          ..collectedAt = now;
      case OrderStatus.collected || OrderStatus.cancelled:
        return;
    }
    commit();
  }

  /// Cancels an order that is not cooking yet. The portions are for sale again,
  /// and what was paid from a wallet goes back there. The kitchen gives a reason
  /// [why], and whoever ordered hears it.
  void cancel(String id, {String? why}) {
    final o = order(id);
    if (o.status != OrderStatus.placed) return;
    o
      ..status = OrderStatus.cancelled
      ..why = why;
    o.lines.forEach((dishId, n) => dish(dishId).stock += n);
    if (!o.cash) campus.wallet.refund(o.personId, o.total, 'Cancelled token ${o.token}');
    if (why != null && campus.people.find(o.personId) != null) {
      campus.inbox.send(
        to: o.personId,
        glyph: InboxGlyph.food,
        title: 'Token ${o.token} is cancelled',
        body:
            '$why. ${o.cash ? 'The counter has ${Fmt.rupees(o.total)} for you.' : '${Fmt.rupees(o.total)} is back in your wallet.'}',
        link: AppLink(LinkKind.order, o.id),
      );
    }
    commit();
  }

  void rate(String id, int stars) {
    order(id).rating = stars;
    commit();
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

  /// How many the mess cooks for. Everybody is expected until they skip it.
  int headcount(Meal m) => (_baseCount[m] ?? 0) - _coming[m]!.values.where((eats) => !eats).length;

  /// Somebody says whether they eat in the mess.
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
    Dish(
      'dosa',
      'Masala dosa',
      MenuSection.breakfast,
      55,
      8,
      Diet.veg,
      note: 'Crisp, with sambar and two chutneys',
      stock: 34,
    ),
    Dish(
      'idli',
      'Idli vada',
      MenuSection.breakfast,
      40,
      4,
      Diet.veg,
      note: 'Two idlis, one vada',
      stock: 28,
    ),
    Dish(
      'poha',
      'Indori poha',
      MenuSection.breakfast,
      30,
      4,
      Diet.veg,
      note: 'Peanuts, sev and lime',
      allergens: const ['Peanuts'],
      stock: 40,
    ),
    Dish(
      'paratha',
      'Aloo paratha',
      MenuSection.breakfast,
      45,
      7,
      Diet.veg,
      note: 'With white butter and pickle',
      stock: 22,
    ),
    Dish(
      'thali',
      'Annapurna thali',
      MenuSection.meals,
      85,
      6,
      Diet.veg,
      note: 'Dal, two sabzis, rice, three phulkas, sweet',
      stock: 46,
    ),
    Dish(
      'rajma',
      'Rajma chawal',
      MenuSection.meals,
      60,
      5,
      Diet.veg,
      note: 'Slow-cooked since six in the morning',
      stock: 31,
    ),
    Dish(
      'chole',
      'Chole bhature',
      MenuSection.meals,
      70,
      9,
      Diet.veg,
      note: 'Two bhature, pickled onion',
      stock: 18,
    ),
    Dish(
      'biryani',
      'Chicken biryani',
      MenuSection.meals,
      120,
      8,
      Diet.meat,
      note: 'Dum-cooked, with salan',
      stock: 12,
    ),
    Dish(
      'roll',
      'Paneer roll',
      MenuSection.snacks,
      65,
      6,
      Diet.veg,
      note: 'Mint chutney, extra onion',
      stock: 26,
    ),
    Dish(
      'bhurji',
      'Egg bhurji pav',
      MenuSection.snacks,
      50,
      6,
      Diet.egg,
      note: 'Three eggs, two pavs',
      stock: 20,
    ),
    Dish(
      'samosa',
      'Samosa',
      MenuSection.snacks,
      24,
      2,
      Diet.veg,
      note: 'Two pieces with tamarind chutney',
      stock: 58,
    ),
    Dish(
      'vadapav',
      'Vada pav',
      MenuSection.snacks,
      25,
      3,
      Diet.veg,
      note: 'Dry garlic chutney',
      allergens: const ['Peanuts'],
      stock: 0,
    ),
    Dish(
      'noodles',
      'Masala noodles',
      MenuSection.snacks,
      35,
      5,
      Diet.veg,
      note: 'Peas, onion, a lot of pepper',
      stock: 60,
    ),
    Dish(
      'chai',
      'Cutting chai',
      MenuSection.drinks,
      12,
      2,
      Diet.veg,
      note: 'Ginger and cardamom',
      stock: 140,
    ),
    Dish(
      'coffee',
      'Filter coffee',
      MenuSection.drinks,
      20,
      3,
      Diet.veg,
      note: 'Pulled, in a steel tumbler',
      stock: 90,
    ),
    Dish(
      'lassi',
      'Mango lassi',
      MenuSection.drinks,
      45,
      3,
      Diet.veg,
      note: 'Alphonso pulp, thick curd',
      stock: 24,
    ),
    Dish(
      'soda',
      'Nimbu soda',
      MenuSection.drinks,
      25,
      2,
      Diet.veg,
      note: 'Sweet, salt or both',
      stock: 52,
    ),
    Dish(
      'jamun',
      'Gulab jamun',
      MenuSection.drinks,
      30,
      1,
      Diet.veg,
      note: 'Two pieces, warm',
      stock: 36,
    ),
  ];

  @override
  void seed() {
    menu
      ..clear()
      ..addAll(_menu());
    orders.clear();
    trays.clear();
    pausedUntil = null;
    _token = 0;
    final people = campus.people.students.where((p) => p.id != Cast.student).toList();
    final d = Dice(29);
    // First the orders collected since the canteen opened, then some that are
    // still being worked on.
    final open = now.difference(dayPlus(now, 0, 7 * 60 + 30)).inMinutes;
    final since = open < 90 ? 300.0 : math.min(300.0, open.toDouble());
    for (var i = 0; i < 41; i++) {
      final a = menu[d.next(menu.length)];
      final b = menu[d.next(menu.length)];
      final lines = {a.id: 1 + (d.chance(.2) ? 1 : 0), if (d.chance(.5)) b.id: 1};
      final at = now.subtract(Duration(minutes: (since - i * (since - 20) / 41).round()));
      orders.insert(
        0,
        Order(
          id: 'or-s$i',
          token: ++_token,
          personId: people[d.next(people.length)].id,
          lines: lines,
          total: priceOf(lines),
          placedAt: at,
          status: OrderStatus.collected,
          startedAt: at.add(const Duration(minutes: 1)),
          readyAt: at.add(const Duration(minutes: 6)),
          collectedAt: at.add(const Duration(minutes: 8)),
          rating: d.chance(.4) ? 3 + d.next(3) : null,
        ),
      );
    }
    void live(int ago, String who, Map<String, int> lines, OrderStatus st, [String note = '']) {
      final at = now.subtract(Duration(minutes: ago));
      orders.insert(
        0,
        Order(
          id: 'or-l$_token',
          token: ++_token,
          personId: who,
          lines: lines,
          total: priceOf(lines),
          placedAt: at,
          status: st,
          note: note,
          startedAt: st == OrderStatus.placed ? null : at.add(const Duration(minutes: 1)),
          readyAt: st == OrderStatus.ready ? at.add(const Duration(minutes: 7)) : null,
        ),
      );
    }

    live(11, people[4].id, {'thali': 1, 'lassi': 1}, OrderStatus.ready);
    live(8, people[27].id, {'dosa': 2}, OrderStatus.cooking, 'One without onion');
    live(6, people[11].id, {'biryani': 1, 'soda': 1}, OrderStatus.cooking);
    live(4, people[52].id, {'noodles': 1, 'chai': 2}, OrderStatus.placed);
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
    'rests': toMs(pausedUntil),
    'menu': {
      for (final d in menu) d.id: [d.price, d.stock],
    },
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
          'why': o.why,
        },
    ],
  };

  @override
  void fromJson(Json json) {
    _token = json['token'] as int;
    pausedUntil = fromMs(json['rests']);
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
      ..addAll(
        listOf(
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
            why: j['why'] as String?,
          ),
        ),
      );
    notifyListeners();
  }
}

/// Dishes as a list in words: `Idli, sambar and coconut chutney`. With [inside]
/// the first one is in lower case too, for use within a sentence.
String listFood(List<String> items, {bool inside = false}) => Fmt.list([
  for (final (i, dish) in items.indexed)
    (i == 0 && !inside) || _names.hasMatch(dish) ? dish : dish.toLowerCase(),
]);

final _names = RegExp('^(Hakka|Manchurian)');
