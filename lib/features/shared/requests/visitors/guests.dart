import '../../../../core/core.dart';

/// What a guest looks like from across the road.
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

extension GuestPass on Visitor {
  /// Someone who invited themselves carries their own pass.
  bool isOf(Person p) => name == p.name;
}
