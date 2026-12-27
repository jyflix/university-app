import 'dart:async';
import 'dart:math' as math;

import '../../../core/core.dart';

/// Once the lamps are out and everybody has gone, the library's cat comes in,
/// hops on the middle table, turns around and goes to sleep. When the lamps
/// come on again it leaves by the other door. Lies over a
/// [ReadingRoomPicture].
class NightCat extends StatefulWidget {
  const NightCat({super.key, required this.here, required this.dark});

  /// Whether the cat should be in the room. A change makes it walk in or out.
  final bool here;

  /// How dark the room is, 0 to 1.
  final double dark;

  @override
  State<NightCat> createState() => _NightCatState();
}

class _NightCatState extends State<NightCat> with SingleTickerProviderStateMixin {
  /// 0 outside on the left, 1 asleep on the table, 2 outside on the right.
  late final _way = AnimationController(vsync: this, upperBound: 2, value: widget.here ? 1 : 0)
    ..addStatusListener(_arrived);

  static const _in = Duration(milliseconds: 5200), _out = Duration(milliseconds: 3800);

  @override
  void didUpdateWidget(NightCat old) {
    super.didUpdateWidget(old);
    if (old.here == widget.here) return;
    if (context.calm) {
      _way.value = widget.here ? 1 : 0;
    } else if (!widget.here) {
      unawaited(_way.animateTo(2, duration: _out));
    } else if (_way.value <= 1) {
      unawaited(_way.animateTo(1, duration: _in));
    }
    // A cat that is just leaving goes out first. [_arrived] then sends it
    // back in.
  }

  void _arrived(AnimationStatus status) {
    if (_way.value < 2) return;
    setState(() => _way.value = 0);
    if (widget.here) unawaited(_way.animateTo(1, duration: _in));
  }

  @override
  void dispose() {
    _way.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.here && _way.value == 0) return const SizedBox.expand();
    final light = LibraryLight(
      context.select<CampusClock, double>((c) => (c.hour * 2).floor() / 2),
      dark: context.hues.dark,
    );
    return RepaintBoundary(
      child: CustomPaint(painter: _CatPainter(_way, Ambient.of(context), light, widget.dark)),
    );
  }
}

class _CatPainter extends CustomPainter {
  _CatPainter(this.way, this.time, this.light, this.dark)
    : super(repaint: Listenable.merge([way, time]));
  final Animation<double> way;
  final ValueNotifier<double> time;
  final LibraryLight light;
  final double dark;

  /// The middle table of the picture, and the free floor on either side of it.
  static const _table = 221.0, _near = 288.0, _far = 154.0;

  /// The length of the back, from the neck to the root of the tail, and the
  /// length of the tail.
  static const _back = 25.0, _tail = 25.0;

  static double _part(double v, double from, double to) =>
      ((v - from) / (to - from)).clamp(0.0, 1.0);

  @override
  void paint(Canvas canvas, Size size) {
    final v = way.value;
    if (v == 0 || v == 2) return;
    final middle = size.width / 2;
    final coming = v <= 1;
    final path = coming
        ? (Path()
            ..moveTo(-44, _near)
            ..lineTo(middle - 18, _near)
            ..quadraticBezierTo(middle, _near, middle, _near - 18)
            ..lineTo(middle, _table))
        : (Path()
            ..moveTo(middle, _table)
            ..lineTo(middle, _far + 18)
            ..quadraticBezierTo(middle, _far, middle + 18, _far)
            ..lineTo(size.width + 44, _far));
    final way_ = path.computeMetrics().first;
    // The hop takes it over the last stretch of the way in, and the first of
    // the way out.
    const hop = _near - 18 - _table;
    final u = coming ? v : v - 1;
    final jump = coming ? _part(u, .62, .7) : _part(u, .32, .42);
    final walk = coming ? _part(u, 0, .58) : _part(u, .44, 1);
    final leap = Curves.easeInOutSine.transform(jump);
    final gone = coming
        ? (way_.length - hop) * walk + hop * leap
        : hop * leap + (way_.length - hop) * walk;
    final at = way_.getTangentForOffset(gone)!;
    // It crouches before it jumps, and stretches after it has slept.
    final crouch = coming
        ? math.sin(math.pi * _part(u, .57, .64))
        : math.sin(math.pi * _part(u, .22, .33));
    final stretch = coming ? 0.0 : math.sin(math.pi * _part(u, .1, .24));
    final curl = Curves.easeInOutCubic.transform(coming ? _part(u, .76, 1) : 1 - _part(u, 0, .14));
    final turn = coming ? Curves.easeInOutSine.transform(_part(u, .71, .96)) * math.pi * 2 : 0.0;
    final steps = walk > 0 && walk < 1
        ? 1.0
        : (coming ? math.sin(math.pi * _part(u, .7, .96)) * .6 : 0.0);
    canvas
      ..save()
      ..translate(at.position.dx, at.position.dy)
      ..rotate(at.vector.direction + turn);
    _cat(
      canvas,
      curl: curl,
      gait: (gone + turn * 9) / 23 * math.pi * 2,
      steps: steps,
      lift: math.sin(math.pi * jump),
      length: 1 - .16 * crouch + .2 * stretch + .1 * math.sin(math.pi * jump),
    );
    canvas.restore();
  }

  void _cat(
    Canvas canvas, {
    required double curl,
    required double gait,
    required double steps,
    required double lift,
    required double length,
  }) {
    final t = time.value;
    final long = _back * length;
    Color tone(Color c) => Color.lerp(light.on(c), const Color(0xFF07150F), .3 * dark)!;
    final coat = tone(const Color(0xFFE79343)),
        dim = tone(const Color(0xFFD37F33)),
        stripe = tone(const Color(0xFFB9642A)),
        cream = tone(const Color(0xFFFFF0DA));
    // The back is an arc: straight on the way, a ring once it is asleep.
    final bend = math.max(.02, curl * 4.3), r = long / bend;
    final breath = math.sin(t * 1.3) * .5 * curl;
    Offset on(double s, [double off = 0]) {
      final a = s / r;
      final sway = math.sin(gait - s * .13) * 1.3 * steps;
      return Offset(-math.sin(a) * (r + off), r - math.cos(a) * (r + off) + sway);
    }

    // The point of the cat that is placed on its spot: the middle of the ring
    // when it lies, the middle of its back when it walks.
    final rest = Offset.lerp(on(long / 2), Offset(1, r - 3), curl)!;
    canvas
      ..scale(1.12 + .16 * lift)
      ..translate(-rest.dx, -rest.dy);
    final spine = Path()..moveTo(on(0).dx, on(0).dy);
    for (var i = 1; i <= 14; i++) {
      final p = on(long * i / 14);
      spine.lineTo(p.dx, p.dy);
    }
    // The tail swings behind it, or lies around it.
    final flick = curl > .98 && math.sin(t * .37) > .6 ? math.sin(t * 5) * 1.6 : 0.0;
    final tail = Path()..moveTo(on(long).dx, on(long).dy);
    final tip = Path();
    for (var i = 1; i <= 12; i++) {
      final s = _tail * i / 12, f = i / 12;
      final free = on(long) + Offset(-s, math.sin(gait * .5 - f * 2.4) * 4 * f * (1 - curl));
      final a = bend - .25 + s / 12, wide = r + 6.4 * math.min(1, f * 2) + flick * f;
      final p = Offset.lerp(free, Offset(-math.sin(a) * wide, r - math.cos(a) * wide), curl)!;
      tail.lineTo(p.dx, p.dy);
      if (i == 10) tip.moveTo(p.dx, p.dy);
      if (i > 10) tip.lineTo(p.dx, p.dy);
    }
    final brush = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint();
    final head = Offset.lerp(on(-7), on(-3.5, 5.4), curl)!;
    final nose = -.95 * curl;
    canvas
      ..save()
      ..translate(1.5 + lift * 5, 2.5 + lift * 8)
      ..drawPath(
        spine,
        brush
          ..strokeWidth = 13
          ..color = const Color(0xFF04100C).withValues(alpha: .4 - .16 * lift),
      )
      ..drawCircle(head, 6.4, fill..color = brush.color)
      ..restore();
    // The paws, in two pairs. They are tucked away once it curls up.
    if (curl < .6) {
      for (final (i, s) in const [3.0, 3.0, 21.0, 21.0].indexed) {
        final side = i.isEven ? 1.0 : -1.0;
        final swing =
            math.sin(gait + (i == 0 || i == 3 ? 0 : math.pi)) * 4.6 * steps +
            (s < 10 ? 5 : -4) * lift;
        final p = on(s * length) + Offset(swing, side * 5.2 * (1 - curl));
        canvas.drawOval(Rect.fromCenter(center: p, width: 7, height: 4.2), fill..color = cream);
      }
    }
    canvas.drawPath(
      spine,
      brush
        ..strokeWidth = 12.4 + breath
        ..color = coat,
    );
    // Fill the hole in the middle of the ring.
    if (curl > .7) canvas.drawCircle(Offset(0, r), r, fill..color = coat);
    // Stripes run across the back.
    brush
      ..strokeWidth = 1.9
      ..color = stripe;
    for (final s in const [.3, .5, .7, .9]) {
      canvas.drawLine(on(long * s, 1), on(long * s, 5 + breath * .5), brush);
      if (curl < .7) canvas.drawLine(on(long * s, -1), on(long * s, -5 * (1 - curl)), brush);
    }
    canvas
      ..drawPath(
        tail,
        brush
          ..strokeWidth = 6.6
          ..color = stripe.withValues(alpha: curl),
      )
      ..drawPath(
        tail,
        brush
          ..strokeWidth = 4.8
          ..color = dim,
      )
      ..drawPath(tip, brush..color = cream)
      ..save()
      ..translate(head.dx, head.dy)
      ..rotate(nose);
    for (final side in const [-1.0, 1.0]) {
      canvas
        ..drawPath(
          Path()..addPolygon([
            Offset(1.6, side * 2.2),
            Offset(-3.4, side * 5.4),
            Offset(1.4, side * 8.4),
          ], true),
          fill..color = coat,
        )
        ..drawPath(
          Path()..addPolygon([
            Offset(.6, side * 3.6),
            Offset(-2, side * 5.4),
            Offset(.8, side * 7),
          ], true),
          fill..color = stripe,
        );
    }
    canvas
      ..drawCircle(Offset.zero, 6.2, fill..color = coat)
      ..drawOval(
        Rect.fromCenter(center: const Offset(4.4, 0), width: 4.6, height: 5.4),
        fill..color = cream,
      )
      ..drawCircle(const Offset(6.4, 0), .9, fill..color = tone(const Color(0xFFC24D5A)));
    brush
      ..strokeWidth = 1.3
      ..color = stripe;
    for (final y in const [-2.3, 0.0, 2.3]) {
      canvas.drawLine(Offset(-4.4, y), Offset(-.8, y * .8), brush);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CatPainter old) =>
      old.light != light || old.dark != dark || old.way != way || old.time != time;
}
