import '../../../core/core.dart';

/// The shapes a plant's leaves can have. A feather is made of small leaflets.
enum LeafShape { lance, feather, heart, round }

/// The kind of plant that all applicants of one programme grow into.
class Species {
  const Species(this.flower, this.color, this.leaf, this.shape);
  final BlossomSpec flower;

  /// The colour of its flowers in one flat tone, for pots, beds and dots.
  final Color color;
  final Color leaf;
  final LeafShape shape;

  static const _all = {
    'cse': Species(Flowers.aparajita, Color(0xFF3F62EA), Color(0xFF3F9A5A), LeafShape.round),
    'ece': Species(Flowers.amaltas, Color(0xFFF7BE1E), Color(0xFF5DA63C), LeafShape.feather),
    'des': Species(Flowers.gulmohar, Color(0xFFE8421F), Color(0xFF3E9150), LeafShape.lance),
    'eco': Species(Flowers.jacaranda, Color(0xFF8572E8), Color(0xFF4B9E74), LeafShape.heart),
    'bio': Species(Flowers.kamal, Color(0xFFE8558F), Color(0xFF6CA843), LeafShape.round),
  };

  static Species of(String programmeId) => _all[programmeId] ?? _all['cse']!;
}

/// Everything that makes one applicant's plant look like nobody else's. It is
/// worked out from the file number, so it never changes.
@immutable
class PlantLook {
  const PlantLook._(
    this.species,
    this.seed,
    this.tall,
    this.lean,
    this.curve,
    this.side,
    this.tint,
    this.shoots,
  );

  factory PlantLook.of(Applicant a) => PlantLook.seeded(a.programmeId, stableHash(a.id));

  factory PlantLook.seeded(String programmeId, int seed) {
    final d = Dice(seed % 9973 * 7 + 3);
    return PlantLook._(
      Species.of(programmeId),
      seed,
      .92 + d.unit() * .18,
      (d.unit() - .5) * .16,
      (d.unit() - .5) * .34,
      d.chance(.5) ? 1 : -1,
      d.unit(),
      1 + d.next(2),
    );
  }

  final Species species;
  final int seed;

  /// Height compared with the rest, about 1.
  final double tall;
  final double lean;

  /// How much the stem winds on its way up.
  final double curve;

  /// The side the lowest leaf is on, 1 or -1.
  final double side;

  /// 0 to 1, makes the green a little lighter or darker.
  final double tint;

  /// Side shoots that carry a second and a third flower.
  final int shoots;

  @override
  bool operator ==(Object other) =>
      other is PlantLook && other.seed == seed && other.species == species;

  @override
  int get hashCode => Object.hash(seed, species);
}

/// How far a plant hangs its head, from 0 to 1. While [blocker] says what the
/// file waits for, it sinks a little every day. Without one it stands up
/// straight, however old the file is. A withdrawn application gives 1.
double droopOf(Applicant a, String? blocker, DateTime now) {
  if (a.withdrawn) return 1;
  if (blocker == null || a.stage == Stage.enrolled) return 0;
  final days = now.difference(a.since).inHours / 24;
  return (.3 + days / 9).clamp(0.0, .85);
}
