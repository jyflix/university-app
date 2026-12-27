import 'dart:ui' as ui;

import '../core.dart';

/// The colours inside Peepal Library at a given hour, 0 to 24. The room is
/// painted peepal green; the window lights it by day and brass lamps by night.
@immutable
class LibraryLight {
  const LibraryLight(this.hour, {required this.dark});
  final double hour;

  /// Whether the app is in its dark theme. That keeps the room dimmer, whatever
  /// the hour.
  final bool dark;

  SkyTone get sky => SkyTone.at(hour, dim: dark ? .22 : 0);

  /// How much of the light comes from the lamps, 0 to 1.
  double get lamps => ui.lerpDouble(dark ? .55 : 0, 1, SkyTone.at(hour).night)!;

  Color _in(Color day, Color night) => Color.lerp(day, night, lamps)!;

  Color get wall => _in(const Color(0xFF1C5A4C), const Color(0xFF123530));
  Color get wallDeep => _in(const Color(0xFF17493F), const Color(0xFF0E2A27));

  /// The back of the bookcase, behind the books.
  Color get hollow => _in(const Color(0xFF4A2A22), const Color(0xFF2C1A1C));
  Color get wood => _in(const Color(0xFFB56B3E), const Color(0xFF86492F));
  Color get woodLight => _in(const Color(0xFFD48C55), const Color(0xFFA9633E));
  Color get woodDark => _in(const Color(0xFF7E4229), const Color(0xFF592F23));
  Color get brass => _in(const Color(0xFFE9B949), const Color(0xFFD9A441));
  Color get cream => _in(const Color(0xFFFFF4E2), const Color(0xFFEBD9BE));

  /// The colour that something in the room has under this light.
  Color on(Color color) => Color.lerp(color, const Color(0xFF1E1526), lamps * .24)!;

  @override
  bool operator ==(Object other) =>
      other is LibraryLight && other.hour == hour && other.dark == dark;

  @override
  int get hashCode => Object.hash(hour, dark);
}
