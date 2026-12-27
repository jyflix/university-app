import '../../../core/core.dart';

/// The light under glass. By day it is the sky's. After dark the lamps on the
/// posts keep the plants awake.
@immutable
class GreenhouseLight {
  GreenhouseLight(this.hour, {required this.dark});
  factory GreenhouseLight.of(BuildContext context, DateTime now) =>
      GreenhouseLight(now.hour + now.minute / 60, dark: context.hues.dark);

  final double hour;

  /// The night theme keeps everything a little deeper.
  final bool dark;
  late final SkyTone sky = SkyTone.at(hour, dim: dark ? .22 : 0);

  /// How much the lamps have to do, 0 to 1.
  late final double lamps = ((sky.night - .1) / .3).clamp(0.0, 1.0);

  /// The colour of something on the bench, as it looks in this light.
  Color on(Color c) {
    final lit = Color.lerp(sky.on(c, .8 - lamps * .54), const Color(0xFFFFB45E), lamps * .07)!;
    return dark ? Color.lerp(lit, const Color(0xFF17122E), .1)! : lit;
  }

  /// The colour of something under the bench or behind it, where the lamps do
  /// not reach.
  Color low(Color c) => Color.lerp(on(c), const Color(0xFF17122E), lamps * .42 + (dark ? .12 : 0))!;

  @override
  bool operator ==(Object other) =>
      other is GreenhouseLight && other.hour == hour && other.dark == dark;

  @override
  int get hashCode => Object.hash(hour, dark);
}
