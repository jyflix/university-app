import '../../../core/core.dart';

/// What one piece of a medicine looks like when it falls into its jar.
enum Piece { tablet, capsule, sweet, sachet, roll, vial }

/// The shape of the glass that a medicine is kept in.
enum Glass { jar, bottle, canister }

/// When in the day a medicine is taken.
enum Daytime { morning, noon, night }

const _thrice = {Daytime.morning, Daytime.noon, Daytime.night},
    _twice = {Daytime.morning, Daytime.night};

/// The times of day in words, as they stand on a note: `morning and night`.
String doseLine(Set<Daytime> when) => switch ((
  when.contains(Daytime.morning),
  when.contains(Daytime.noon),
  when.contains(Daytime.night),
)) {
  (true, true, true) => 'morning, noon and night',
  (true, true, false) => 'morning and noon',
  (true, false, true) => 'morning and night',
  (false, true, true) => 'noon and night',
  (true, false, false) => 'in the morning',
  (false, true, false) => 'at noon',
  (false, false, true) => 'at night',
  (false, false, false) => 'when needed',
};

/// Medicines that are not kept on the shelf at first, but that the chemist at
/// the gate sells.
const atTheChemist = ['Azithromycin 250', 'Vitamin C', 'Eye drops', 'Plasters'];

/// How a medicine on the shelf is drawn, and what to know before giving it.
@immutable
class Medicine {
  const Medicine(
    this.piece,
    this.color, {
    this.second = const Color(0xFFFFF4E2),
    this.glass = Glass.jar,
    this.unit = 'strip',
    this.use = '',
    this.dose = _twice,
  });

  /// Looks [name] up by how it begins. A medicine that is not known gets tablets
  /// or capsules, with a colour and a glass that are always the same for its name.
  factory Medicine.of(String name) {
    final key = name.toLowerCase();
    for (final MapEntry(key: start, value: m) in _known.entries) {
      if (key.startsWith(start)) return m;
    }
    final n = key.codeUnits.fold(0, (s, c) => (s * 31 + c) & 0xFFFF);
    return Medicine(
      n.isEven ? Piece.capsule : Piece.tablet,
      _colors[n % _colors.length],
      glass: Glass.values[n % 3],
    );
  }

  final Piece piece;
  final Color color;
  final Color second;
  final Glass glass;

  /// What it is counted in, in the singular: `strip`, `box`.
  final String unit;

  /// What it is for, in two or three words.
  final String use;

  /// When it is usually taken. Null for what is not swallowed.
  final Set<Daytime>? dose;

  static const _colors = [
    Color(0xFFE5668A),
    Color(0xFF4E9BD6),
    Color(0xFF8E6BC9),
    Color(0xFFE59A2F),
    Color(0xFF3FA58A),
  ];
  static const _known = {
    'paracetamol': Medicine(
      Piece.tablet,
      Color(0xFFFDFCF6),
      second: Color(0xFFD5D2C2),
      glass: Glass.bottle,
      use: 'Fever and pain',
      dose: _thrice,
    ),
    'lozenge': Medicine(
      Piece.sweet,
      Color(0xFFE5391C),
      unit: 'pack',
      use: 'Sore throat',
      dose: _thrice,
    ),
    'ors': Medicine(
      Piece.sachet,
      Color(0xFFF7A93B),
      glass: Glass.canister,
      unit: 'sachet',
      use: 'Lost water',
      dose: _thrice,
    ),
    'cetirizine': Medicine(
      Piece.tablet,
      Color(0xFFF2D24B),
      second: Color(0xFFC9A41E),
      use: 'Itching, sneezing',
      dose: {Daytime.night},
    ),
    'antacid': Medicine(
      Piece.tablet,
      Color(0xFFF29BB8),
      second: Color(0xFFD0708F),
      glass: Glass.canister,
      use: 'Acid stomach',
    ),
    'crepe': Medicine(
      Piece.roll,
      Color(0xFFF3DFC0),
      second: Color(0xFFC99E68),
      unit: 'roll',
      use: 'Sprains',
      dose: null,
    ),
    'antiseptic': Medicine(
      Piece.vial,
      Color(0xFF3F8FCB),
      glass: Glass.canister,
      unit: 'bottle',
      use: 'Cuts and scrapes',
      dose: null,
    ),
    'ibuprofen': Medicine(
      Piece.capsule,
      Color(0xFFE8703A),
      glass: Glass.bottle,
      use: 'Swelling and pain',
    ),
    'amoxicillin': Medicine(
      Piece.capsule,
      Color(0xFFC23B5A),
      second: Color(0xFFF2C75C),
      glass: Glass.bottle,
      use: 'Bacterial infections',
      dose: _thrice,
    ),
    'azithromycin': Medicine(
      Piece.tablet,
      Color(0xFFE9D9F2),
      second: Color(0xFFA98CC4),
      glass: Glass.bottle,
      use: 'Bacterial infections',
      dose: {Daytime.morning},
    ),
    'vitamin': Medicine(
      Piece.sweet,
      Color(0xFFF7A93B),
      unit: 'pack',
      use: 'A small push',
      dose: {Daytime.morning},
    ),
    'eye': Medicine(
      Piece.vial,
      Color(0xFF3FA58A),
      glass: Glass.canister,
      unit: 'bottle',
      use: 'Dry, itchy eyes',
    ),
    'plaster': Medicine(
      Piece.sachet,
      Color(0xFFE8A77E),
      glass: Glass.canister,
      unit: 'box',
      use: 'Small cuts',
      dose: null,
    ),
  };
}

/// The allergy of [who] that speaks against [medicine], if any.
String? clashOf(String medicine, Person who) {
  final name = medicine.toLowerCase();
  for (final a in who.allergies) {
    final allergy = a.toLowerCase();
    // The names of the penicillins end in "cillin".
    if (name.contains(allergy) || (allergy == 'penicillin' && name.contains('cillin'))) return a;
  }
  return null;
}

/// Which medicines are running low, as a sentence:
/// `Cetirizine 10 and Antiseptic are running low.`
String lowLine(HealthStore health) {
  final low = [for (final m in health.runningLow) m.split(',').first];
  if (low.isEmpty) return 'Everything is well stocked.';
  return '${Fmt.list(low)} ${low.length == 1 ? 'is' : 'are'} running low.';
}

/// How much of the medicines in [names] the [shelf] still has, as a sentence:
/// `Only 9 strips of Cetirizine 10 are left.`
String leftLine(List<String> names, Map<String, int> shelf) {
  final left = [for (final n in names) '${howMany(shelf[n] ?? 0, n)} of ${n.split(',').first}'];
  return 'Only ${Fmt.list(left)} ${left.length == 1 && shelf[names.single] == 1 ? 'is' : 'are'} left.';
}

/// [n] with the unit that [medicine] is counted in: `9 strips`.
String howMany(int n, String medicine) {
  final unit = Medicine.of(medicine).unit;
  return Fmt.plural(n, unit, unit == 'box' ? 'boxes' : '${unit}s');
}
