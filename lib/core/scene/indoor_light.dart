import 'package:flutter/widgets.dart';

import '../design/hues.dart';
import '../design/theme.dart';

/// The light inside a room: as painted by day, lamp-lit at night.
@immutable
class IndoorLight {
  const IndoorLight({required this.night});
  factory IndoorLight.of(BuildContext context) => IndoorLight(night: context.hues.dark);
  final bool night;

  /// The colour of furniture and other things in the room.
  Color on(Color color) => night ? Color.lerp(color, const Color(0xFF1B1440), .34)! : color;

  /// The colour of walls and floors, which get much darker at night than the
  /// things in front of them.
  Color wall(Color color) => night ? Color.lerp(color, const Color(0xFF1A1438), .76)! : color;

  /// A text colour that can be read on the upper wall.
  Color get ink => night ? const Color(0xFFFFF4E2) : Hues.slipInk;

  @override
  bool operator ==(Object other) => other is IndoorLight && other.night == night;

  @override
  int get hashCode => night.hashCode;
}
