import '../../../core/core.dart';

/// How a dish looks in its pot: smooth, heaped up, or in single pieces.
enum Fills { liquid, grain, pieces }

/// How much of a dish one plate takes, and how much its pot holds.
class Need {
  const Need(this.perPlate, this.unit, this.of, this.pot, this.fills, this.color);

  /// How much one plate takes, in [unit].
  final double perPlate;

  /// `kg`, `litres`, or empty for things that are counted.
  final String unit;

  /// What is weighed, such as `dry rice`. Empty when it is the dish itself.
  final String of;

  /// How much the full pot holds, in [unit].
  final double pot;
  final Fills fills;
  final Color color;

  double total(int plates) => perPlate * plates;

  /// The amount for so many plates: `24 kg`, `36 litres`, `714`.
  String say(int plates) {
    final n = total(plates);
    if (unit.isEmpty) return Fmt.count(n.round());
    return '${n < 10 ? n.toStringAsFixed(1) : n.round()} $unit';
  }

  /// The amount for one plate: `100 g of dry rice a plate`.
  String get sum => switch (unit) {
    'kg' => '${(perPlate * 1000).round()} g ${of.isEmpty ? '' : '$of '}a plate',
    'litres' => '${(perPlate * 1000).round()} ml a plate',
    _ => '${perPlate.round()} each',
  };
}

/// A rule of thumb for how much a dish of the mess takes, guessed from words in
/// its name.
Need needOf(String dish) {
  final n = dish.toLowerCase();
  bool has(List<String> words) => words.any(n.contains);
  const bread = Color(0xFFE3B26A);
  if (has(['phulka'])) return const Need(3, '', '', 1050, Fills.pieces, bread);
  if (has(['puri', 'idli'])) return const Need(3, '', '', 1050, Fills.pieces, Color(0xFFF0DDB4));
  if (has(['bhature', 'paratha', 'kulche', 'dosa'])) {
    return const Need(2, '', '', 700, Fills.pieces, bread);
  }
  if (has(['samosa', 'vada pav', 'kachori', 'pakora', 'eggs', 'jamun', 'rasgulla', 'jalebi']) &&
      !has(['kadhi'])) {
    return Need(
      2,
      '',
      '',
      700,
      Fills.pieces,
      has(['eggs', 'rasgulla']) ? const Color(0xFFFFF4E2) : const Color(0xFFC9772E),
    );
  }
  if (has(['banana', 'orange', 'papad', 'brownie'])) {
    return Need(
      1,
      '',
      '',
      400,
      Fills.pieces,
      has(['banana']) ? const Color(0xFFF7D038) : const Color(0xFFE08A2C),
    );
  }
  if (has(['rice', 'pulao', 'biryani', 'khichdi'])) {
    return Need(
      .1,
      'kg',
      'of dry rice',
      34,
      Fills.grain,
      has(['steamed']) ? const Color(0xFFFFFBF2) : const Color(0xFFF6D67A),
    );
  }
  if (has(['poha', 'upma', 'noodles'])) {
    return const Need(.08, 'kg', 'dry', 28, Fills.grain, Color(0xFFF2C84E));
  }
  if (has(['tea', 'chai', 'coffee', 'lassi'])) {
    return Need(
      .15,
      'litres',
      '',
      56,
      Fills.liquid,
      has(['lassi']) ? const Color(0xFFFFE3A6) : const Color(0xFFB77A48),
    );
  }
  if (has(['chutney', 'pickle', 'salad', 'onion', 'raita', 'curd'])) {
    return Need(
      .05,
      'kg',
      '',
      21,
      Fills.liquid,
      has(['pickle', 'onion', 'salad']) ? const Color(0xFFD0563A) : const Color(0xFFF6F1E4),
    );
  }
  if (has([
    'dal',
    'sambar',
    'rajma',
    'kadhi',
    'chole',
    'curry',
    'soup',
    'salan',
    'kheer',
    'custard',
    'cream',
  ])) {
    return Need(
      .15,
      'litres',
      '',
      60,
      Fills.liquid,
      has(['kheer', 'custard', 'cream'])
          ? const Color(0xFFFBE6B0)
          : (has(['kadhi', 'dal']) ? const Color(0xFFEDB02E) : const Color(0xFFC2522B)),
    );
  }
  return Need(
    .12,
    'kg',
    '',
    45,
    Fills.grain,
    has(['aloo', 'gobi', 'veg']) ? const Color(0xFFE3A93A) : const Color(0xFF7FA83A),
  );
}

/// One meal of the mess on one day.
typedef Sitting = ({Meal meal, DateTime day});

/// The next four meals, one of each kind. A meal that is being served now comes
/// first.
List<Sitting> nextSittings(DateTime now) {
  final hour = now.hour + now.minute / 60;
  final first = Meal.around(hour);
  final late = hour >= Meal.dinner.to;
  return [
    for (var i = 0; i < 4; i++)
      if (first.index + i case final n)
        (
          meal: Meal.values[n % 4],
          day: DateTime(now.year, now.month, now.day + (late ? 1 : 0) + n ~/ 4),
        ),
  ];
}

/// The names of the dishes that the mess serves at a meal.
List<String> foodAt(Sitting s) => CanteenStore.mess[s.day.weekday]?[s.meal] ?? const [];

/// When serving starts. [endOf] is when it stops.
DateTime startOf(Sitting s) => dayPlus(s.day, 0, (s.meal.from * 60).round());

/// When serving stops.
DateTime endOf(Sitting s) => dayPlus(s.day, 0, (s.meal.to * 60).round());
