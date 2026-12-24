import 'dart:math' as math;
import 'dart:typed_data';

import '../../../../core/core.dart';

/// The campus plan is a square this many units wide. Everything in the drawing
/// is measured in these units, whatever its size on screen.
const planSize = 300.0;

/// Where a point of the plan, [z] above the ground, lands in the drawing. The
/// viewer looks down from the south-east, so `p` runs to the lower right and
/// `q` to the lower left.
Offset iso(double p, double q, [double z = 0]) => Offset(p - q, (p + q) / 2 - z);

/// The plan point on the ground under a point of the drawing.
Offset planAt(Offset o) => Offset(o.dy + o.dx / 2, o.dy - o.dx / 2);

/// The light on the campus. By day and night it is the light of the sky. At
/// sunrise and sunset walls turn rosy and shadows violet, where a plain wash of
/// orange would turn the lawns to mud.
class CampusLight extends SkyTone {
  CampusLight(SkyTone sky) : super(sky.top, sky.middle, sky.low, sky.night, glow: sky.glow);

  @override
  Color on(Color color, [double strength = 1]) {
    final g = glow * strength;
    final lit = Color.from(alpha: color.a, red: math.min(1, color.r * (1 + .05 * g)), green: color.g * (1 - .16 * g), blue: color.b * (1 - .13 * g));
    return Color.lerp(lit, Color.lerp(const Color(0xFF16143A), const Color(0xFF43246E), g)!.withValues(alpha: color.a), night * (.66 - .1 * g) * strength)!;
  }
}

/// Paints solids seen from the hill. Light comes from the left: south walls are
/// bright, east walls are in shade.
class IsoBrush {
  IsoBrush(this.canvas, this.tone);
  final Canvas canvas;
  final SkyTone tone;
  final _p = Paint();

  static const dusk = Color(0xFF2A1A3E);
  static const cream = Color(0xFFFFF4E2);
  static const lamp = Color(0xFFFFD27A);

  static Color shade(Color c, [double by = .22]) => Color.lerp(c, dusk, by)!;
  static Color light(Color c, [double by = .4]) => Color.lerp(c, cream, by)!;

  /// 0 while windows look dark, 1 when lamps are the brightest thing around.
  double get lamps => ((tone.night - .1) / .4).clamp(0, 1);

  Paint fill(Color c) => _p
    ..style = PaintingStyle.fill
    ..color = tone.on(c);

  /// A colour that gives its own light.
  Paint glow(Color c, [double alpha = 1]) => _p
    ..style = PaintingStyle.fill
    ..color = c.withValues(alpha: alpha);

  Paint line(Color c, double w) => _p
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..strokeWidth = w
    ..color = tone.on(c);

  void poly(List<Offset> pts, Color c) => canvas.drawPath(Path()..addPolygon(pts, true), fill(c));

  void _within(double a, double b, double c, double d, Offset o, void Function() paint) {
    canvas
      ..save()
      ..transform(Float64List.fromList([a, b, 0, 0, c, d, 0, 0, 0, 0, 1, 0, o.dx, o.dy, 0, 1]));
    paint();
    canvas.restore();
  }

  /// Draws in plan units on a level surface [z] above the ground.
  void flat(double z, void Function() paint) => _within(1, .5, -1, .5, Offset(0, -z), paint);

  /// Draws on the south wall of a box. The origin is the top left corner of
  /// the wall, x runs along it, y down.
  void south(Rect r, double top, void Function(double w) paint) => _within(1, .5, 0, 1, iso(r.left, r.bottom, top), () => paint(r.width));

  /// The same on the east wall.
  void east(Rect r, double top, void Function(double w) paint) => _within(1, -.5, 0, 1, iso(r.right, r.bottom, top), () => paint(r.height));

  /// The shadow a box throws to the right.
  void shadow(Rect r, double h, {double strength = .17}) {
    final d = h * .34;
    final pts = [iso(r.left, r.top), iso(r.left + d, r.top - d), iso(r.right + d, r.top - d), iso(r.right + d, r.bottom - d), iso(r.right, r.bottom), iso(r.left, r.bottom)];
    canvas.drawPath(Path()..addPolygon(pts, true), glow(const Color(0xFF16143A), strength * (1 - tone.night * .4)));
  }

  void box(Rect r, double h, Color wall, {double z = 0, Color? roof, Color? side}) {
    final t = z + h;
    final a = iso(r.left, r.bottom, t), b = iso(r.right, r.bottom, t), c = iso(r.right, r.top, t), d = iso(r.left, r.top, t);
    final down = Offset(0, h);
    // The whole silhouette first, so no light leaks between the faces.
    poly([a, d, c, c + down, b + down, a + down], wall);
    poly([b, c, c + down, b + down], side ?? shade(wall));
    poly([a, d, c, b], roof ?? light(wall));
  }

  /// A flat roof with a low wall around it.
  void terrace(Rect r, double z, Color wall, {Color floor = const Color(0xFFE5D3BC), double rim = 2.4}) {
    box(r.inflate(1), 2.4, light(wall, .75), z: z, roof: light(wall, .85));
    flat(z + 2.4, () => canvas.drawRect(r.deflate(rim), fill(floor)));
    // The shadow of the parapet on the floor.
    flat(z + 2.4, () => canvas.drawRect(Rect.fromLTRB(r.left + rim, r.top + rim, r.left + rim + 2.2, r.bottom - rim), fill(shade(floor, .2))));
  }

  /// A pitched roof with its ridge running from west to east.
  void gable(Rect r, double z, double rise, Color c, {Color? end}) {
    final m = r.center.dy;
    final l = iso(r.left, m, z + rise), e = iso(r.right, m, z + rise);
    poly([iso(r.left, r.top, z), iso(r.right, r.top, z), e, l], light(c, .22));
    poly([iso(r.right, r.top, z), iso(r.right, r.bottom, z), e], end ?? shade(c));
    poly([iso(r.left, r.bottom, z), iso(r.right, r.bottom, z), e, l], c);
  }

  /// A roof that rises to one point.
  void spire(Rect r, double z, double rise, Color c) {
    final tip = iso(r.center.dx, r.center.dy, z + rise);
    poly([iso(r.left, r.bottom, z), iso(r.left, r.top, z), tip], light(c, .2));
    poly([iso(r.right, r.bottom, z), iso(r.right, r.top, z), tip], shade(c));
    poly([iso(r.left, r.bottom, z), iso(r.right, r.bottom, z), tip], c);
  }

  /// A round tower or tank. [r] is its radius on the plan.
  void drum(Offset at, double r, double h, Color c, {double z = 0, Color? lid}) {
    final o = iso(at.dx, at.dy, z);
    final rx = r * math.sqrt2, ry = rx / 2;
    final body = Path()
      ..moveTo(o.dx - rx, o.dy - h)
      ..lineTo(o.dx - rx, o.dy)
      ..arcTo(Rect.fromCenter(center: o, width: rx * 2, height: ry * 2), math.pi, -math.pi, false)
      ..lineTo(o.dx + rx, o.dy - h)
      ..close();
    canvas
      ..drawPath(body, fill(c))
      ..save()
      ..clipPath(body)
      ..drawRect(Rect.fromLTRB(o.dx + rx * .25, o.dy - h - 1, o.dx + rx + 1, o.dy + ry + 1), fill(shade(c)))
      ..restore()
      ..drawOval(Rect.fromCenter(center: o - Offset(0, h), width: rx * 2, height: ry * 2), fill(lid ?? light(c)));
  }

  void dome(Offset at, double r, double rise, Color c, {double z = 0}) {
    final o = iso(at.dx, at.dy, z);
    final rx = r * math.sqrt2, ry = rx / 2;
    final body = Path()
      ..moveTo(o.dx - rx, o.dy)
      ..cubicTo(o.dx - rx * 1.02, o.dy - rise * .78, o.dx - rx * .5, o.dy - rise, o.dx, o.dy - rise)
      ..cubicTo(o.dx + rx * .5, o.dy - rise, o.dx + rx * 1.02, o.dy - rise * .78, o.dx + rx, o.dy)
      ..arcTo(Rect.fromCenter(center: o, width: rx * 2, height: ry * 2), 0, math.pi, false)
      ..close();
    canvas
      ..drawPath(body, fill(c))
      ..save()
      ..clipPath(body)
      ..drawOval(Rect.fromLTRB(o.dx + rx * .1, o.dy - rise * 1.1, o.dx + rx * 2, o.dy + ry * 1.6), fill(shade(c, .16)))
      ..drawOval(Rect.fromCenter(center: Offset(o.dx - rx * .42, o.dy - rise * .62), width: rx * .3, height: rise * .34), fill(light(c, .5)))
      ..restore();
  }

  /// Rows of windows on the wall being drawn. [lit] gives each one's light from
  /// 0 to 1, counted from the top left.
  void windows(double w, double top, double h, int rows, int cols, double Function(int row, int col) lit, {double fillX = .56, double fillY = .58, bool arch = false, bool east = false, bool byDay = false}) {
    final cw = w / cols, ch = h / rows;
    final glass = east ? const Color(0xFF6F97B4) : const Color(0xFFA9D3E4);
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        final box = Rect.fromLTWH(cw * (c + (1 - fillX) / 2), top + ch * (r + (1 - fillY) / 2), cw * fillX, ch * fillY);
        final curve = Radius.circular(arch ? cw * fillX / 2 : .7);
        final pane = RRect.fromRectAndCorners(box, topLeft: curve, topRight: curve);
        canvas
          ..drawRRect(pane.inflate(.8), fill(east ? shade(cream, .16) : cream))
          ..drawRRect(pane, fill(glass));
        final on = lit(r, c) * (byDay ? math.max(.82, lamps) : lamps);
        if (on > 0) canvas.drawRRect(pane, glow(lamp, on));
      }
    }
  }

  /// A soft pool of light on the ground.
  void pool(Offset at, double r, {double z = 0, double strength = .5}) {
    if (lamps == 0) return;
    final o = iso(at.dx, at.dy, z);
    canvas
      ..save()
      ..translate(o.dx, o.dy)
      ..scale(1, .5)
      ..drawCircle(
          Offset.zero,
          r,
          Paint()
            ..shader = RadialGradient(colors: [const Color(0xFFFFDC94).withValues(alpha: strength * lamps), const Color(0x00FFDC94)]).createShader(Rect.fromCircle(center: Offset.zero, radius: r)))
      ..restore();
  }
}
