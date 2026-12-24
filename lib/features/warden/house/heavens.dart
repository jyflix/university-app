import 'dart:math' as math;
import 'dart:ui' as ui;

import '../../../core/core.dart';
import 'house_layout.dart';

/// Sun and moon, and clear air behind the headline. The two come up behind the roof on the right and stay on that
/// side, so they never stand behind the headline.
class HeavensPainter extends CustomPainter {
  const HeavensPainter({required this.hour, required this.tone, required this.layout, required this.moon});
  final double hour;
  final SkyTone tone;
  final HouseLayout layout;

  /// 0 keeps the moon behind the roof, 1 lets it stand where it should.
  final double moon;

  Offset _at(double t, double up) {
    final low = layout.top + 24, high = math.max(layout.top * .56, 118.0);
    return Offset(layout.size.width * (.93 - .16 * t), ui.lerpDouble(low, high, math.pow(math.sin(math.pi * t.clamp(0, 1)), .7) * up)!);
  }

  /// Clear air behind the headline: no cloud and hardly a star shines through
  /// the words.
  void _clearing(Canvas canvas, Size size) {
    final room = Rect.fromLTRB(0, math.max(0, layout.top - 190), size.width * .92, layout.top - 4);
    if (room.height < 40) return;
    const full = Color(0xE0000000), none = Color(0x00000000);
    final horizon = (layout.ground / size.height).clamp(.4, .95) + .08;
    canvas
      ..saveLayer(room, Paint())
      ..drawRect(room, Paint()..shader = ui.Gradient.linear(Offset.zero, Offset(0, size.height * math.min(1, horizon)), [tone.top, tone.middle, tone.low], const [0, .55, 1]))
      ..drawRect(room, Paint()
        ..blendMode = BlendMode.dstIn
        ..shader = ui.Gradient.linear(room.centerLeft, room.centerRight, const [full, full, none], const [0, .55, 1]))
      ..drawRect(room, Paint()
        ..blendMode = BlendMode.dstIn
        ..shader = ui.Gradient.linear(room.topCenter, room.bottomCenter, const [none, Color(0xFF000000), Color(0xFF000000), none], const [0, .22, .8, 1]))
      ..restore();
  }

  @override
  void paint(Canvas canvas, Size size) {
    _clearing(canvas, size);
    if (hour > sunrise - .5 && hour < sunset + .5) {
      final c = _at((hour - sunrise) / (sunset - sunrise), 1);
      final core = Color.lerp(const Color(0xFFFFF3C4), const Color(0xFFFFB05C), tone.glow)!;
      canvas
        ..drawCircle(c, 92, Paint()..shader = ui.Gradient.radial(c, 92, [core.withValues(alpha: .5), core.withValues(alpha: 0)]))
        ..drawCircle(c, 24, Paint()..color = core)
        ..drawCircle(c, 19.5, Paint()..color = Color.lerp(const Color(0xFFFFFFFF), const Color(0xFFFFD27E), tone.glow)!.withValues(alpha: .85));
    }
    if (tone.night < .5) return;
    final c = _at(((hour - 18.4 + 24) % 24) / 11.4, moon);
    final fade = ((tone.night - .5) * 2).clamp(0.0, 1.0);
    const pale = Color(0xFFF6EFD9);
    canvas
      ..drawCircle(c, 74, Paint()..shader = ui.Gradient.radial(c, 74, [pale.withValues(alpha: .32 * fade), pale.withValues(alpha: 0)]))
      ..drawCircle(c, 21, Paint()..color = pale.withValues(alpha: fade))
      ..drawCircle(c + const Offset(-6, -5), 4.6, Paint()..color = const Color(0xFFE3D7B8).withValues(alpha: fade))
      ..drawCircle(c + const Offset(6, 4), 3.4, Paint()..color = const Color(0xFFE3D7B8).withValues(alpha: fade))
      ..drawCircle(c + const Offset(-2, 10), 2.4, Paint()..color = const Color(0xFFE3D7B8).withValues(alpha: fade));
  }

  @override
  bool shouldRepaint(HeavensPainter old) => old.hour != hour || old.tone != tone || old.layout != layout || old.moon != moon;
}
