import 'dart:math' as math;

import '../../../core/core.dart';
import '../pulse/clock/room_light.dart';

/// The bell above the clock room, in its arch with the sky behind. [swing]
/// from 0 to 1 is how hard it rings.
class Belfry extends StatelessWidget {
  const Belfry({super.key, required this.clear, required this.hour, required this.swing});
  final double clear;
  final double hour;
  final double swing;

  @override
  Widget build(BuildContext context) {
    final light = RoomLight(hour, dark: context.hues.dark);
    return TweenAnimationBuilder<double>(
      tween: Tween(end: swing),
      duration: context.motion(const Duration(milliseconds: 900)),
      curve: Curves.easeOut,
      builder: (context, swing, _) => LivePaint(
        (canvas, size, time) => _paint(canvas, size, time, light, swing),
        of: (light, swing, clear),
      ),
    );
  }

  void _paint(Canvas canvas, Size size, double time, RoomLight light, double swing) {
    final w = size.width, h = size.height, p = Paint();
    final room = h - clear, tone = light.sky;
    canvas.drawRect(Offset.zero & size, p..color = light.wall);
    final d = Dice(23);
    for (var row = 0; row * 15 < h; row++) {
      for (var i = -1; i * 38 < w; i++) {
        final roll = d.unit();
        if (roll > (row * 15 < clear ? .06 : .26)) continue;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(i * 38.0 + (row.isOdd ? 19 : 0), row * 15.0, 35.5, 12.5),
            const Radius.circular(2),
          ),
          p..color = roll < .13 ? light.wallLight : light.wallDeep,
        );
      }
    }
    // The arch is an opening to the sky.
    final half = math.min(w * .34, room * .66);
    final c = Offset(w / 2, clear + 14 + half);
    Path arch(double grow) => Path()
      ..moveTo(c.dx - half - grow, h + 4)
      ..lineTo(c.dx - half - grow, c.dy)
      ..arcTo(Rect.fromCircle(center: c, radius: half + grow), math.pi, math.pi, false)
      ..lineTo(c.dx + half + grow, h + 4)
      ..close();
    canvas
      ..drawPath(arch(13), p..color = light.wallLight)
      ..save()
      ..clipPath(arch(0))
      ..drawRect(Offset.zero & size, p..color = tone.middle)
      ..drawCircle(Offset(c.dx, h), half * 1.1, p..color = Color.lerp(tone.middle, tone.low, .8)!);
    paintCloud(
      canvas,
      Offset(c.dx - half * .9 + (time * 3) % (half * .8), c.dy + half * .1),
      half * .7,
      tone.on(const Color(0xFFFFF4E2)).withValues(alpha: .8),
    );
    paintHills(canvas, size, tone, y: h - room * .16, seed: 9);
    paintGulmohar(canvas, Offset(c.dx + half * .85, h + 6), room * .42, tone, time: time, seed: 5);
    canvas.restore();
    // The beam it hangs from.
    final beam = c.dy - half * .66;
    canvas
      ..drawRect(
        Rect.fromLTRB(c.dx - half - 13, beam, c.dx + half + 13, beam + 11),
        p..color = light.wood,
      )
      ..drawRect(
        Rect.fromLTRB(c.dx - half - 13, beam + 8, c.dx + half + 13, beam + 11),
        p..color = light.woodDark,
      );
    _bell(
      canvas,
      Offset(c.dx, beam + 6),
      (h - beam - 20) / 1.06,
      light,
      math.sin(time * (1 + swing * 6)) * (.02 + swing * .5),
      math.sin(time * (1 + swing * 6) - .7) * (.02 + swing * .72),
    );
    if (swing > .05) {
      final wave = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 4;
      for (var i = 0; i < 3; i++) {
        final out = (time * 1.1 + i / 3) % 1;
        for (final side in const [0.0, math.pi]) {
          canvas.drawArc(
            Rect.fromCircle(center: Offset(c.dx, beam + half * .7), radius: half * (.8 + out * .8)),
            side - .42,
            .84,
            false,
            wave..color = light.cream.withValues(alpha: (1 - out) * .75 * swing),
          );
        }
      }
    }
  }

  static void _bell(
    Canvas canvas,
    Offset hook,
    double tall,
    RoomLight light,
    double angle,
    double tongue,
  ) {
    final p = Paint();
    final brass = light.on(const Color(0xFFDCA33A)),
        pale = light.on(const Color(0xFFFFDC84)),
        deep = light.on(const Color(0xFFA36F26));
    canvas
      ..save()
      ..translate(hook.dx, hook.dy)
      ..rotate(angle);
    final w = tall * .43;
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(-w * .16, -4, w * .16, tall * .16),
          Radius.circular(w * .08),
        ),
        p..color = light.iron,
      )
      ..save()
      ..translate(0, tall * .3)
      ..rotate(tongue - angle)
      ..drawLine(
        Offset.zero,
        Offset(0, tall * .66),
        Paint()
          ..color = light.iron
          ..strokeWidth = tall * .035,
      )
      ..drawCircle(Offset(0, tall * .68), tall * .065, p..color = light.iron)
      ..restore();
    final body = Path()
      ..moveTo(-w * .42, tall * .14)
      ..quadraticBezierTo(0, tall * .02, w * .42, tall * .14)
      ..cubicTo(w * .74, tall * .36, w * .56, tall * .66, w, tall * .86)
      ..lineTo(-w, tall * .86)
      ..cubicTo(-w * .56, tall * .66, -w * .74, tall * .36, -w * .42, tall * .14)
      ..close();
    canvas
      ..drawPath(body, p..color = brass)
      ..save()
      ..clipPath(body)
      ..drawRect(Rect.fromLTRB(w * .3, 0, w, tall), p..color = deep)
      ..drawRect(Rect.fromLTRB(-w, tall * .3, w, tall * .325), p..color = deep)
      ..drawRect(Rect.fromLTRB(-w, tall * .69, w, tall * .72), p..color = deep)
      ..drawPath(
        Path()
          ..moveTo(-w * .36, tall * .17)
          ..cubicTo(-w * .62, tall * .36, -w * .44, tall * .6, -w * .7, tall * .8)
          ..lineTo(-w * .54, tall * .8)
          ..cubicTo(-w * .3, tall * .6, -w * .46, tall * .36, -w * .22, tall * .17)
          ..close(),
        p..color = pale,
      )
      ..restore()
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(-w * 1.06, tall * .83, w * 1.06, tall * .9),
          Radius.circular(tall * .03),
        ),
        p..color = deep,
      )
      ..restore();
  }
}
