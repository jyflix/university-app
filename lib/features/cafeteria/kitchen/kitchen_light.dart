import 'dart:ui' as ui;

import '../../../core/core.dart';

/// The light and the materials of the Annapurna kitchen, the same steel and
/// tiles that students see through the hatch, from the cook's side.
@immutable
class KitchenLight {
  const KitchenLight(this.hour, {required this.dark});
  final double hour;

  /// The night theme keeps the kitchen dimmer, whatever the hour.
  final bool dark;

  SkyTone get sky => SkyTone.at(hour, dim: dark ? .22 : 0);

  /// How much the lamps under the hood have to do, 0 to 1.
  double get lamps => ui.lerpDouble(dark ? .6 : .12, 1, SkyTone.at(hour).night)!;

  static const cream = Color(0xFFFFF4E2);
  static const steel = Color(0xFFDDE3EA),
      steelMid = Color(0xFFB4BEC9),
      steelDeep = Color(0xFF7F8B99),
      steelShine = Color(0xFFF8FBFD);
  static const iron = Color(0xFF3B3350), pan = Color(0xFF453C58), panLight = Color(0xFF6E6484);
  static const brass = Color(0xFFF2B93B), brassDeep = Color(0xFFC4830F);
  static const tile = Color(0xFF2F8079), tileLine = Color(0xFF3E9289), tileDeep = Color(0xFF27706A);

  Color get hood => dark ? const Color(0xFF7A3B17) : on(const Color(0xFFF8B133));
  Color get hoodDeep => dark ? const Color(0xFF5E2B12) : on(const Color(0xFFE28C14));
  Color get hoodShine => dark ? const Color(0xFF8E4A1F) : on(const Color(0xFFFFC55C));

  /// Text on the hood.
  Color get ink => dark ? cream : Hues.slipInk;

  /// A thing in the kitchen under the present light.
  Color on(Color color) =>
      Color.lerp(color, const Color(0xFF1B1533), dark ? .24 : .1 * SkyTone.at(hour).night)!;

  /// Paper under the lamps stays bright enough to read.
  Color paper(Color color) => dark ? Color.lerp(color, const Color(0xFF2A2036), .1)! : color;

  /// The wall, which falls further back when it is dark.
  Color wall(Color color) =>
      Color.lerp(color, const Color(0xFF14122E), dark ? .5 : .2 * SkyTone.at(hour).night)!;

  @override
  bool operator ==(Object other) =>
      other is KitchenLight && other.hour == hour && other.dark == dark;

  @override
  int get hashCode => Object.hash(hour, dark);
}
