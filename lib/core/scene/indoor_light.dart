import 'package:flutter/widgets.dart';

import '../design/hues.dart';
import '../design/theme.dart';

/// The light inside a room: as painted by day, lamp-lit at night.
@immutable
class IndoorLight {
  const IndoorLight({required this.night});
  factory IndoorLight.of(BuildContext context) => IndoorLight(night: context.hues.dark);
  final bool night;

  /// Things you can touch.
  Color on(Color color) => night ? Color.lerp(color, const Color(0xFF1B1440), .34)! : color;

  /// Walls and floors, which fall back into the dark.
  Color wall(Color color) => night ? Color.lerp(color, const Color(0xFF1A1438), .76)! : color;

  /// Text that reads on the upper wall.
  Color get ink => night ? const Color(0xFFFFF4E2) : Hues.slipInk;

  @override
  bool operator ==(Object other) => other is IndoorLight && other.night == night;

  @override
  int get hashCode => night.hashCode;
}
