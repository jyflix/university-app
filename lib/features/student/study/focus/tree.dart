import 'dart:math' as math;

import '../../../../core/core.dart';

/// Paints a tree that is [h] pixels tall when it is grown. [growth] takes it from
/// a seedling with two leaves (0) to a gulmohar in the colour of its course (1).
/// At night it keeps more of that colour than the ground around it.
void paintGroveTree(
  Canvas canvas,
  Offset base,
  double h,
  SkyTone light, {
  required double growth,
  required Color flower,
  double time = 0,
  int seed = 1,
}) {
  if (growth <= 0) return;
  final tone = SkyTone(light.top, light.middle, light.low, light.night * .55, glow: light.glow);
  final sprout = 1 - ((growth - .16) / .12).clamp(0.0, 1.0);
  final tree = ((growth - .14) / .86).clamp(0.0, 1.0);
  if (tree > 0) {
    final size = h * (.16 + .84 * Curves.easeInOutSine.transform(tree));
    final bloom = ((growth - .6) / .4).clamp(0.0, 1.0);
    canvas.drawOval(
      Rect.fromCenter(center: base + Offset(0, h * .008), width: size * .62, height: size * .07),
      Paint()..color = tone.on(const Color(0xFF1E4A34)).withValues(alpha: .4),
    );
    paintGulmohar(canvas, base, size, tone, time: time, seed: seed, bloom: bloom, flower: flower);
  }
  if (sprout > 0) {
    _seedling(
      canvas,
      base,
      h * .2 * Curves.easeOutBack.transform((growth / .14).clamp(0, 1)) * sprout,
      tone,
      time,
    );
  }
}

void _seedling(Canvas canvas, Offset base, double h, SkyTone tone, double time) {
  if (h < 1) return;
  final top = base + Offset(math.sin(time * 1.1) * h * .05, -h);
  final green = tone.on(const Color(0xFF6FBF5E));
  canvas.drawPath(
    Path()
      ..moveTo(base.dx, base.dy)
      ..quadraticBezierTo(base.dx - h * .12, base.dy - h * .5, top.dx, top.dy),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.4, h * .09)
      ..strokeCap = StrokeCap.round
      ..color = tone.on(const Color(0xFF4E9A4A)),
  );
  for (final s in const [-1.0, 1.0]) {
    canvas
      ..save()
      ..translate(top.dx, top.dy)
      ..rotate(s * (1.02 + math.sin(time * 1.3) * .05))
      ..drawPath(
        Path()
          ..moveTo(0, 0)
          ..cubicTo(-h * .3, -h * .2, -h * .24, -h * .62, 0, -h * .74)
          ..cubicTo(h * .24, -h * .62, h * .3, -h * .2, 0, 0),
        Paint()..color = s < 0 ? green : tone.on(const Color(0xFF5AAA52)),
      )
      ..restore();
  }
}

/// Loose petals of a tree that flowers in [color].
BlossomSpec petalsOf(Color color) => BlossomSpec(
  petals: 5,
  width: .46,
  belly: .7,
  claw: .8,
  ruffle: .055,
  edge: color,
  base: Color.lerp(color, const Color(0xFFFFE9BE), .45)!,
  crownBase: Color.lerp(color, const Color(0xFFFFE9BE), .8),
  vein: color,
  coreColor: color,
);

/// Height of a full-grown tree after [minutes] of work, in pixels.
double treeHeight(int minutes) => 58 + minutes * 1.35;
