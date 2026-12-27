import 'dart:math' as math;

import '../../../core/core.dart';
import '../medicines/medicine.dart';

/// When a medicine is taken: morning, noon and night side by side in one strip
/// of sky. Touch a part and its light comes on.
class DoseSky extends StatelessWidget {
  const DoseSky({super.key, required this.name, required this.times, required this.onChanged});
  final String name;
  final Set<Daytime> times;
  final ValueChanged<Set<Daytime>> onChanged;

  static const _words = {
    Daytime.morning: 'in the morning',
    Daytime.noon: 'at noon',
    Daytime.night: 'at night',
  };

  @override
  Widget build(BuildContext context) {
    final off = context.hues.well;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final d in Daytime.values)
          Press(
            onTap: () => onChanged(times.contains(d) ? ({...times}..remove(d)) : {...times, d}),
            give: .92,
            label: '$name ${_words[d]}',
            selected: times.contains(d),
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: times.contains(d) ? 1 : 0),
              duration: context.motion(const Duration(milliseconds: 420)),
              curve: Moves.bouncy,
              builder: (_, t, _) =>
                  CustomPaint(size: const Size(47, 46), painter: _SkyPainter(d, t, off)),
            ),
          ),
      ],
    );
  }
}

class _SkyPainter extends CustomPainter {
  _SkyPainter(this.time, this.lit, this.off);
  final Daytime time;

  /// How far the light is on: 0 is off, 1 is on. It goes a little past 1 while it
  /// comes on.
  final double lit;
  final Color off;

  static const _air = {
    Daytime.morning: Color(0xFFFFC79A),
    Daytime.noon: Color(0xFF8DD0F4),
    Daytime.night: Color(0xFF2B2452),
  };

  @override
  void paint(Canvas canvas, Size size) {
    final on = lit.clamp(0.0, 1.0),
        p = Paint(),
        round = Radius.circular(time == Daytime.noon ? 0 : 15);
    final left = time == Daytime.morning, right = time == Daytime.night;
    final cell = RRect.fromRectAndCorners(
      Offset.zero & size,
      topLeft: left ? round : Radius.zero,
      bottomLeft: left ? round : Radius.zero,
      topRight: right ? round : Radius.zero,
      bottomRight: right ? round : Radius.zero,
    );
    canvas
      ..save()
      ..clipRRect(cell)
      ..drawRRect(cell, p..color = Color.lerp(off, _air[time], .12 + .88 * on)!);
    final c = size.center(Offset.zero), grey = Color.lerp(off, const Color(0xFF7B7391), .5)!;
    switch (time) {
      case Daytime.morning:
        // The sun comes up behind the hill.
        final sun = Offset(c.dx, size.height * (.86 - .3 * lit));
        canvas
          ..drawCircle(sun, 15, p..color = const Color(0xFFFFF0C9).withValues(alpha: .6 * on))
          ..drawCircle(sun, 10, p..color = Color.lerp(grey, const Color(0xFFF0742E), on)!)
          ..drawOval(
            Rect.fromLTRB(-14, size.height * .68, size.width + 10, size.height * 1.7),
            p..color = Color.lerp(Color.lerp(off, grey, .45), const Color(0xFF4E9A5F), on)!,
          );
      case Daytime.noon:
        final ray = Paint()
          ..strokeWidth = 2.6
          ..strokeCap = StrokeCap.round
          ..color = Color.lerp(grey, const Color(0xFFFFE27A), on)!;
        for (var i = 0; i < 8; i++) {
          final a = i * math.pi / 4 + .4 * lit;
          canvas.drawLine(
            c + Offset.fromDirection(a, 12),
            c + Offset.fromDirection(a, 12 + 4.5 * lit.clamp(0, 1.3)),
            ray,
          );
        }
        canvas.drawCircle(c, 7.5 + lit, p..color = Color.lerp(grey, const Color(0xFFFFD53F), on)!);
      case Daytime.night:
        final r = 9.5 + 1.5 * lit;
        final moon = Path.combine(
          PathOperation.difference,
          Path()..addOval(Rect.fromCircle(center: c, radius: r)),
          Path()..addOval(Rect.fromCircle(center: c + Offset(r * .62, -r * .34), radius: r * .84)),
        );
        canvas.drawPath(moon, p..color = Color.lerp(grey, const Color(0xFFFFDE7A), on)!);
        for (final (x, y, s) in const [(12.0, -9.0, 1.7), (15.0, 4.0, 1.2), (-14.0, -11.0, 1.3)]) {
          canvas.drawCircle(c + Offset(x, y), s * on, p..color = const Color(0xFFFFF4E2));
        }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SkyPainter old) => old.lit != lit || old.off != off || old.time != time;
}
