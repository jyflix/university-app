import 'dart:ui' as ui;

import '../../../../core/core.dart';

/// The colours of the clock room. The dial is its window: it brings in the sky
/// of the hour, and after dark a lamp does the rest.
@immutable
class RoomLight {
  const RoomLight(this.hour, {required this.dark});
  final double hour;

  /// Whether the app is in its dark theme, which keeps the room dim whatever the
  /// hour.
  final bool dark;

  SkyTone get sky => SkyTone.at(hour, dim: dark ? .22 : 0);

  /// How brightly the lamp shines, 0 to 1.
  double get lamp => ui.lerpDouble(dark ? .5 : 0, 1, SkyTone.at(hour).night)!;

  Color _in(Color day, Color night) => Color.lerp(day, night, lamp)!;
  Color get wall => _in(const Color(0xFF66304E), const Color(0xFF351C38));
  Color get wallLight => _in(const Color(0xFF74395A), const Color(0xFF402343));
  Color get wallDeep => _in(const Color(0xFF532540), const Color(0xFF28142C));
  Color get iron => _in(const Color(0xFF2B1B36), const Color(0xFF170E22));
  Color get ironLight => _in(const Color(0xFF4B3557), const Color(0xFF32243F));
  Color get wood => _in(const Color(0xFFA0613C), const Color(0xFF6E4234));
  Color get woodDark => _in(const Color(0xFF7A4530), const Color(0xFF4C2C2A));

  /// The colour of enamel, paper and highlights.
  Color get cream => _in(const Color(0xFFFFF4E2), const Color(0xFFF1DFC2));

  /// How [color] looks on something in the room under the present light.
  Color on(Color color) => Color.lerp(color, const Color(0xFF1E1230), lamp * .22)!;

  @override
  bool operator ==(Object other) => other is RoomLight && other.hour == hour && other.dark == dark;

  @override
  int get hashCode => Object.hash(hour, dark);
}
