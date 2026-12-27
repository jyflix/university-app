import '../../../../core/core.dart';

/// The outline of a gullak, the clay pot in which people save coins. It stands on
/// the origin, and [h] is its height without the knob.
Path gullakPath(double h) => Path()
  ..moveTo(-h * .3, 0)
  ..cubicTo(-h * .5, -h * .06, -h * .62, -h * .26, -h * .6, -h * .46)
  ..cubicTo(-h * .58, -h * .78, -h * .3, -h * .96, 0, -h)
  ..cubicTo(h * .3, -h * .96, h * .58, -h * .78, h * .6, -h * .46)
  ..cubicTo(h * .62, -h * .26, h * .5, -h * .06, h * .3, 0)
  ..close();

/// The size of a gullak of height [h], including the knob.
Size gullakSize(double h) => Size(h * 1.24, h * 1.1);

const clay = Color(0xFFD0603A), clayDark = Color(0xFFA64527), clayLight = Color(0xFFE88A5E);

/// Draws a gullak of height [h] with its painted band and its slot, standing on
/// [foot]. [light] turns a colour into what it looks like in the light of the
/// room.
void paintGullak(Canvas canvas, Offset foot, double h, Color Function(Color) light) {
  final body = gullakPath(h);
  canvas
    ..save()
    ..translate(foot.dx, foot.dy)
    ..drawOval(
      Rect.fromCenter(center: Offset(0, -h * 1.02), width: h * .2, height: h * .16),
      Paint()..color = light(clayDark),
    )
    ..drawPath(body, Paint()..color = light(clay))
    ..save()
    ..clipPath(body)
    ..drawOval(
      Rect.fromLTWH(h * .06, -h * 1.1, h * .9, h * 1.3),
      Paint()..color = light(clayDark).withValues(alpha: .5),
    )
    ..drawOval(
      Rect.fromLTWH(-h * .5, -h * .88, h * .34, h * .3),
      Paint()..color = light(clayLight).withValues(alpha: .75),
    );
  paintGullakBand(canvas, h, light);
  canvas.restore();
  paintGullakSlot(canvas, h, light);
  canvas.restore();
}

/// Draws the band around the belly: white dots and a zigzag.
void paintGullakBand(Canvas canvas, double h, Color Function(Color) light) {
  final white = Paint()..color = light(const Color(0xFFFFF4E2));
  final line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = h * .026
    ..strokeJoin = StrokeJoin.round
    ..strokeCap = StrokeCap.round
    ..color = white.color;
  Offset at(double t, double y) => Offset(t * h * .62, y * h + (1 - t * t) * h * .055);
  final zig = Path(), top = Path(), low = Path();
  for (var i = 0; i <= 16; i++) {
    final t = -1 + i / 8;
    final z = at(t, i.isEven ? -.37 : -.47), a = at(t, -.53), b = at(t, -.31);
    if (i == 0) {
      zig.moveTo(z.dx, z.dy);
      top.moveTo(a.dx, a.dy);
      low.moveTo(b.dx, b.dy);
    } else {
      zig.lineTo(z.dx, z.dy);
      top.lineTo(a.dx, a.dy);
      low.lineTo(b.dx, b.dy);
    }
  }
  canvas
    ..drawPath(zig, line)
    ..drawPath(top, line)
    ..drawPath(low, line);
  for (var i = 0; i <= 8; i++) {
    canvas.drawCircle(at(-1 + i / 4, -.6), h * .022, white);
  }
}

/// Draws the slot near the top, where the coins go in.
void paintGullakSlot(Canvas canvas, double h, Color Function(Color) light) => canvas
  ..drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(0, -h * .8), width: h * .4, height: h * .1),
      Radius.circular(h * .05),
    ),
    Paint()..color = light(clayLight),
  )
  ..drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(0, -h * .795), width: h * .33, height: h * .05),
      Radius.circular(h * .025),
    ),
    Paint()..color = const Color(0xFF3A1710),
  );

/// Draws a coin of radius [r], turned by [turn] radians.
void paintCoin(
  Canvas canvas,
  Offset at,
  double r,
  Color Function(Color) light, {
  double turn = 0,
  bool silver = false,
}) {
  final face = light(silver ? const Color(0xFFD5DBE2) : const Color(0xFFF2B93B));
  final rim = light(silver ? const Color(0xFF98A3AF) : const Color(0xFFC4830F));
  final shine = light(silver ? const Color(0xFFF6F9FB) : const Color(0xFFFFE08A));
  canvas
    ..save()
    ..translate(at.dx, at.dy)
    ..rotate(turn)
    ..drawCircle(Offset.zero, r, Paint()..color = rim)
    ..drawCircle(Offset(-r * .06, -r * .06), r * .84, Paint()..color = face)
    ..drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(0, -r * .1), width: r * .62, height: r * .15),
        Radius.circular(r * .08),
      ),
      Paint()..color = rim,
    )
    ..drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(0, r * .2), width: r * .62, height: r * .15),
        Radius.circular(r * .08),
      ),
      Paint()..color = rim,
    )
    ..drawCircle(Offset(-r * .42, -r * .46), r * .13, Paint()..color = shine)
    ..restore();
}
