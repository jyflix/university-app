import 'dart:math' as math;

import '../../../../core/core.dart';

/// Paints a round of dug earth with its middle at [c]. [hole] is how far the
/// hole in it is open, 0 to 1.
void paintSoil(Canvas canvas, Offset c, SkyTone tone, {double hole = 1}) {
  final soil = tone.on(const Color(0xFF7A5442)), deep = tone.on(const Color(0xFF4A3230));
  canvas
    ..drawOval(
      Rect.fromCenter(center: c + const Offset(0, 6), width: 118, height: 34),
      Paint()..color = deep,
    )
    ..drawOval(
      Rect.fromCenter(center: c + const Offset(0, 2), width: 112, height: 30),
      Paint()..color = soil,
    );
  if (hole > 0) {
    canvas.drawOval(
      Rect.fromCenter(center: c, width: 46 * hole, height: 14 * hole),
      Paint()..color = deep,
    );
  }
}

/// A seed on a small mound. While a finger is held on it, it sinks into the
/// ground. [onPlanted] is called when it is all the way in.
class SeedPress extends StatefulWidget {
  const SeedPress({super.key, required this.tone, required this.color, required this.onPlanted});
  final SkyTone tone;
  final Color color;
  final VoidCallback onPlanted;

  /// The size of the widget, and where in it the middle of the earth lies.
  static const box = Size(150, 104), middle = Offset(75, 78);

  @override
  State<SeedPress> createState() => _SeedPressState();
}

class _SeedPressState extends State<SeedPress> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 850),
    reverseDuration: const Duration(milliseconds: 260),
    animationBehavior: AnimationBehavior.preserve,
  )..addStatusListener(_watch);
  bool _done = false;

  void _watch(AnimationStatus s) {
    if (s != AnimationStatus.completed || _done) return;
    _done = true;
    Buzz.thud(context);
    widget.onPlanted();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _down() {
    if (_done) return;
    Buzz.tick(context);
    _c.forward();
  }

  void _up() {
    if (!_done) _c.reverse();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Plant the seed',
    onTap: () {
      if (_done) return;
      _done = true;
      widget.onPlanted();
    },
    child: Listener(
      onPointerDown: (_) => _down(),
      onPointerUp: (_) => _up(),
      onPointerCancel: (_) => _up(),
      child: RepaintBoundary(
        child: CustomPaint(
          size: SeedPress.box,
          painter: _SeedPainter(_c, Ambient.of(context), widget.tone, widget.color),
        ),
      ),
    ),
  );
}

class _SeedPainter extends CustomPainter {
  _SeedPainter(this.pressed, this.clock, this.tone, this.color)
    : super(repaint: Listenable.merge([pressed, clock]));
  final Animation<double> pressed;
  final ValueNotifier<double> clock;
  final SkyTone tone;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const c = SeedPress.middle;
    final t = pressed.value, time = clock.value;
    paintSoil(canvas, c, tone);
    final hop = t == 0 ? math.max(0.0, math.sin(time * 2.2)) * 5 : 0.0;
    final sink = Curves.easeIn.transform(t);
    final at = c + Offset(math.sin(t * 40) * 1.2 * t, -30 - hop + sink * 54);
    canvas
      ..save()
      ..clipRect(Rect.fromLTRB(0, -40, size.width, c.dy + 3))
      ..translate(at.dx, at.dy)
      ..rotate(.32 * (1 - t));
    final seed = Path()
      ..moveTo(0, -23)
      ..cubicTo(15, -13, 16, 13, 0, 21)
      ..cubicTo(-16, 13, -15, -13, 0, -23);
    canvas
      ..drawPath(seed, Paint()..color = Color.lerp(color, const Color(0xFF3A1A10), .35)!)
      ..drawPath(
        Path()
          ..moveTo(-1, -17)
          ..cubicTo(-11, -9, -11, 5, -6, 12)
          ..quadraticBezierTo(-6, -4, -1, -17),
        Paint()..color = const Color(0xFFFFF4E2).withValues(alpha: .55),
      )
      ..restore()
      // The near lip of the hole closes over it.
      ..drawArc(
        Rect.fromCenter(center: c + const Offset(0, 1), width: 48, height: 15),
        0,
        math.pi,
        true,
        Paint()..color = tone.on(const Color(0xFF7A5442)),
      );
    if (t > 0) {
      canvas.drawArc(
        Rect.fromCenter(center: c + const Offset(0, 4), width: 130, height: 44),
        math.pi * .5 - math.pi * t,
        2 * math.pi * t,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.5
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xFFFFF4E2),
      );
    }
  }

  @override
  bool shouldRepaint(_SeedPainter old) => old.tone != tone || old.color != color;
}
