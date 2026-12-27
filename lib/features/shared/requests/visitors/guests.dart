import '../../../../core/core.dart';

/// The colours of a guest seen from across the road: clothes, skin, hair, and
/// a bag, which is null for those who carry none.
class GuestLook {
  const GuestLook._(this.wear, this.skin, this.hair, this.bag);

  factory GuestLook.of(Visitor v) {
    final f = v.face;
    return GuestLook._(
      wearOf(f),
      skinOf(f),
      hairOf(f),
      stableHash(v.id) % 3 == 0 ? const Color(0xFF8D5A3A) : null,
    );
  }

  final Color wear;
  final Color skin;
  final Color hair;
  final Color? bag;
}

/// Tells whose pass it is.
extension GuestPass on Visitor {
  /// Whether the guest is [p], who wrote the pass for themselves. Such a pass
  /// does not have to be sent to anybody.
  bool isOf(Person p) => name == p.name;
}
