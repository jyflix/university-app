import '../../core/core.dart';

/// Seed of a sky whose clouds all sail above the headline, and never behind it.
const clearSky = 4002;

extension SkyInk on SkyTone {
  /// Text colour for words that stand [down] the way from the top of the sky to
  /// its middle. In the evening it is far brighter there than at the top, where
  /// the buttons are.
  Color inkAt(double down) {
    final behind = Color.lerp(top, middle, down)!;
    return SkyTone(behind, behind, behind, night).ink;
  }
}
