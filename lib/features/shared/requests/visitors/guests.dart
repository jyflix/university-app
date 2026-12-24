import '../../../../core/core.dart';

/// What a guest looks like from across the road. We do not know their face,
/// so they keep to the same clothes.
class GuestLook {
  const GuestLook._(this.wear, this.skin, this.hair, this.bag);

  factory GuestLook.of(Visitor v) {
    final n = v.id.codeUnits.fold(v.name.length, (a, b) => a * 31 + b & 0xFFFF);
    return GuestLook._(_wears[n % _wears.length], _skins[n ~/ 5 % _skins.length], n % 4 == 0 ? const Color(0xFF9A94A0) : const Color(0xFF241A20), n % 3 == 0 ? const Color(0xFF8D5A3A) : null);
  }

  final Color wear;
  final Color skin;
  final Color hair;
  final Color? bag;

  static const _wears = [Color(0xFF1F7A8C), Color(0xFFC2447A), Color(0xFFE8A12C), Color(0xFF6A3FA0), Color(0xFF2B4C9B), Color(0xFF7B8A3A)];
  static const _skins = [Color(0xFFE6B384), Color(0xFFCB9163), Color(0xFFA96E45), Color(0xFF7F4D2F)];
}

/// Which passes were sent to their guest. Lasts as long as the pass itself is
/// in memory: the campus does not keep it.
final Expando<bool> _sent = Expando();

extension GuestPass on Visitor {
  bool get sent => _sent[this] ?? false;
  void markSent() => _sent[this] = true;

  /// How they are called on a small tag: `Meera`, but `Dr. Rao`.
  String get short {
    final parts = name.split(' ');
    return parts.first.endsWith('.') && parts.length > 1 ? '${parts.first} ${parts.last}' : parts.first;
  }

  /// Someone who invited themselves carries their own pass.
  bool isOf(Person p) => name == p.name;
}
