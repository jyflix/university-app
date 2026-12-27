import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import '../core.dart';

/// Folds a sheet into a paper plane and flies it to [to]. Lay it over the
/// whole screen; it calls [onDone] as the plane lands.
class PlaneFlight extends StatefulWidget {
  const PlaneFlight({
    super.key,
    required this.from,
    required this.to,
    required this.tone,
    required this.onDone,
  });

  /// Where the sheet lies on the screen. [to] is the middle of the face that the
  /// plane flies to.
  final Rect from;
  final Offset to;
  final Color tone;
  final VoidCallback onDone;

  static const length = Duration(milliseconds: 2500);

  @override
  State<PlaneFlight> createState() => _PlaneFlightState();
}

class _PlaneFlightState extends State<PlaneFlight> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: PlaneFlight.length)
    ..addListener(_creases)
    ..forward().whenComplete(_land);
  int _felt = 0;
  bool _landed = false;

  void _land() {
    if (_landed) return;
    _landed = true;
    widget.onDone();
  }

  /// A short vibration for every crease.
  void _creases() {
    const at = [.16, .3, .42, .56];
    while (_felt < at.length && _c.value > at[_felt]) {
      _felt++;
      Buzz.tap(context);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    // Going back during the flight does not call it off: the plane counts as
    // landed at once.
    canPop: false,
    onPopInvokedWithResult: (left, _) => left ? null : _land(),
    child: IgnorePointer(
      child: CustomPaint(
        size: Size.infinite,
        painter: PlanePainter(_c, widget.from, widget.to, widget.tone),
      ),
    ),
  );
}

/// Paints the sheet at any moment of [PlaneFlight]. Until [t] is .6 it is being
/// folded, after that the plane flies.
class PlanePainter extends CustomPainter {
  PlanePainter(this.t, this.from, this.to, this.tone) : super(repaint: t);
  final Animation<double> t;
  final Rect from;
  final Offset to;
  final Color tone;

  static const _w = 74.0, _h = 104.0;
  static const _front = Color(0xFFFFFFFF), _back = Color(0xFFF1ECDF), _dark = Color(0xFF2B1F45);

  static double _part(double t, double a, double b, [Curve c = Curves.easeInOutCubic]) =>
      c.transform(((t - a) / (b - a)).clamp(0, 1));

  static Color _lit(Color c, double shade) => Color.lerp(c, _dark, shade)!;

  @override
  void paint(Canvas canvas, Size size) {
    final v = t.value;
    if (v >= 1) return;
    final lift = _part(v, 0, .1, Curves.easeOutCubic);
    final corners = _part(v, .07, .22), sides = _part(v, .22, .36);
    final half = _part(v, .36, .47), wings = _part(v, .47, .6);
    final fly = _part(v, .62, 1, Curves.easeInOutSine);

    final middle = Offset(size.width / 2, size.height * .5);
    var at = Offset.lerp(from.center, middle, lift)!;
    var heading = 0.0, scale = lerpDouble(from.width / (_w * 2), 1.15, lift)!;
    if (v > .6) {
      // Swings back a little, then off in a curve to the face.
      final back = math.sin(_part(v, .6, .68, Curves.easeOut) * math.pi) * 16;
      final bend = Offset(
        size.width * (to.dx < size.width / 2 ? 1.02 : -.02),
        lerpDouble(middle.dy, to.dy, .35)!,
      );
      Offset path(double k) =>
          Offset.lerp(Offset.lerp(middle, bend, k), Offset.lerp(bend, to, k), k)!;
      at = path(fly) + Offset(0, back);
      final ahead = path(math.min(1, fly + .02)) - path(math.max(0, fly - .02));
      heading = _part(v, .6, .68) * (math.atan2(ahead.dx, -ahead.dy));
      scale = lerpDouble(1.15, .2, Curves.easeInQuad.transform(fly))!;
    }

    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..rotate(heading)
      ..scale(scale);
    half > 0 ? _folded(canvas, half, wings) : _flat(canvas, corners, sides);
    canvas.restore();
  }

  /// The sheet from above, while its corners are folded in, twice.
  void _flat(Canvas canvas, double corners, double sides) {
    const nose = Offset(0, -_h);
    // Where the second crease leaves the sheet.
    const reach = -_h + _w * 2.414;
    final done = corners >= 1;
    final base = done && sides > 0
        ? [
            nose,
            const Offset(_w, reach),
            const Offset(_w, _h),
            const Offset(-_w, _h),
            const Offset(-_w, reach),
          ]
        : [
            nose,
            const Offset(_w, -_h + _w),
            const Offset(_w, _h),
            const Offset(-_w, _h),
            const Offset(-_w, -_h + _w),
          ];
    final sheet = Path()..addPolygon(base, true);
    canvas
      ..drawPath(
        sheet.shift(const Offset(0, 10)),
        Paint()
          ..color = const Color(0xFF1C1030).withValues(alpha: .2)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
      )
      ..drawPath(sheet, Paint()..color = _front);
    _writing(canvas, sheet);
    for (final s in const [-1.0, 1.0]) {
      if (!done || sides == 0) {
        _flap(canvas, nose, Offset(s * _w, -_h + _w), [Offset(s * _w, -_h)], corners, s);
      } else {
        // The first fold lies on the part that turns now, one layer thicker.
        _flap(
          canvas,
          nose,
          Offset(s * _w, reach),
          [Offset(s * _w, -_h + _w)],
          sides,
          s,
          thick: true,
        );
        if (sides < .5) {
          final inner = Path()
            ..addPolygon([
              nose,
              Offset(s * _w * (1 - sides), -_h + _w * (1 + sides * .4)),
              Offset(s * _w * .06, -_h + _w * 1.02),
            ], true);
          canvas.drawPath(inner, Paint()..color = _lit(_back, .06 + sides * .2));
        }
      }
    }
    _crease(canvas, nose, const Offset(0, _h));
  }

  /// Turns the corner [tips] about the crease from [a] to [b]. Half way it
  /// stands on edge; after that its back shows.
  void _flap(
    Canvas canvas,
    Offset a,
    Offset b,
    List<Offset> tips,
    double k,
    double side, {
    bool thick = false,
  }) {
    final dir = (b - a) / (b - a).distance;
    final turn = math.cos(k * math.pi);
    Offset over(Offset p) {
      final foot = a + dir * ((p - a).dx * dir.dx + (p - a).dy * dir.dy);
      return foot + (p - foot) * turn;
    }

    final shape = Path()..addPolygon([a, ...tips.map(over), b], true);
    // Light falls from the top left, so the right flap stays darker.
    final shade =
        math.sin(k * math.pi) * (side > 0 ? .26 : .1) + (k > .5 ? (side > 0 ? .1 : .035) : 0);
    if (k > .5) {
      canvas.drawPath(
        shape.shift(Offset(-side * 2, 4)),
        Paint()
          ..color = const Color(0xFF1C1030).withValues(alpha: .16)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      );
    }
    canvas.drawPath(
      shape,
      Paint()..color = _lit(k > .5 ? (thick ? _front : _back) : (thick ? _back : _front), shade),
    );
  }

  /// The sheet while it is folded in half along the middle, and then while the
  /// wings come down.
  void _folded(Canvas canvas, double half, double wings) {
    const nose = Offset(0, -_h);
    // Width of what is seen of each side: it closes like a book, then opens as
    // two wings with the body hanging between them.
    final span = lerpDouble(_w, _w * .13, half)! + (_w * .8 - _w * .13) * wings;
    final shoulder = lerpDouble(-_h + _w * 2.414, _h * .86, math.max(half, wings))!;
    final tail = lerpDouble(_h, _h * .8, wings)!;
    final keel = _w * .2 * wings;
    for (final s in const [-1.0, 1.0]) {
      final wing = Path()
        ..addPolygon([
          nose,
          Offset(s * span, shoulder),
          Offset(s * span * lerpDouble(1, .92, wings)!, lerpDouble(_h, _h * .94, wings)!),
          Offset(s * keel * .4, tail),
        ], true);
      canvas
        ..drawPath(
          wing.shift(const Offset(0, 9)),
          Paint()
            ..color = const Color(0xFF1C1030).withValues(alpha: .16)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
        )
        ..drawPath(
          wing,
          Paint()
            ..color = _lit(
              _front,
              s > 0 ? .06 + .24 * half * (1 - wings) + .07 * wings : .02 + .08 * half * (1 - wings),
            ),
        );
    }
    // The body below, tinted with the course colour.
    if (wings > 0) {
      canvas
        ..drawPath(
          Path()
            ..addPolygon([nose, Offset(keel, tail + 9 * wings), const Offset(0, _h * .98)], true),
          Paint()..color = Color.lerp(_lit(_front, .34), tone, .35)!,
        )
        ..drawPath(
          Path()
            ..addPolygon([nose, Offset(-keel, tail + 9 * wings), const Offset(0, _h * .98)], true),
          Paint()..color = Color.lerp(_lit(_front, .18), tone, .3)!,
        );
    }
    _crease(canvas, nose, const Offset(0, _h * .97));
  }

  void _crease(Canvas canvas, Offset a, Offset b) => canvas.drawLine(
    a,
    b,
    Paint()
      ..strokeWidth = .8
      ..color = _dark.withValues(alpha: .24),
  );

  void _writing(Canvas canvas, Path sheet) {
    final ink = Paint()
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFFCDC5DA);
    canvas
      ..save()
      ..clipPath(sheet)
      ..drawRect(const Rect.fromLTRB(-_w, -_h, _w, -_h + 16), Paint()..color = tone);
    for (var i = 0; i < 9; i++) {
      final y = -_h + 36.0 + i * 17;
      canvas.drawLine(Offset(-_w + 14, y), Offset(_w - (i % 4 == 3 ? 64 : 16), y), ink);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(PlanePainter old) => old.from != from || old.to != to || old.tone != tone;
}
