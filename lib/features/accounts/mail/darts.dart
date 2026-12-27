import 'dart:math' as math;

import '../../../core/core.dart';

/// Several small paper planes leaving one place at once, each for a face of
/// its own. For sending the same letter to many people.
class Darts extends StatefulWidget {
  const Darts({super.key, required this.from, required this.to, required this.onLand});
  final Offset from;
  final List<Offset> to;

  /// Called with the place in [to] of each plane that arrives, and once more with
  /// null at the end.
  final ValueChanged<int?> onLand;

  @override
  State<Darts> createState() => _DartsState();
}

class _DartsState extends State<Darts> with SingleTickerProviderStateMixin {
  static const _flight = 860, _gap = 130;
  late final int _long = _flight + _gap * (widget.to.length - 1);
  late final _c =
      AnimationController(
          vsync: this,
          duration: Duration(milliseconds: _long),
        )
        ..addListener(_arrive)
        ..forward().whenComplete(() => widget.onLand(null));
  int _landed = 0;

  void _arrive() {
    while (_landed < widget.to.length && _c.value * _long >= _flight + _gap * _landed) {
      Buzz.tap(context);
      widget.onLand(_landed++);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: CustomPaint(
      size: Size.infinite,
      painter: _DartsPainter(_c, _long, widget.from, widget.to),
    ),
  );
}

class _DartsPainter extends CustomPainter {
  _DartsPainter(this.t, this.long, this.from, this.to) : super(repaint: t);
  final Animation<double> t;
  final int long;
  final Offset from;
  final List<Offset> to;

  @override
  void paint(Canvas canvas, Size size) {
    for (final (i, goal) in to.indexed) {
      final k = (t.value * long - _DartsState._gap * i) / _DartsState._flight;
      if (k <= 0 || k >= 1) continue;
      final side = i.isEven ? 1.0 : -1.0;
      final bend = Offset.lerp(from, goal, .45)! + Offset(side * size.width * .3 - 40, -70);
      Offset path(double v) {
        final e = Curves.easeInOutSine.transform(v.clamp(0, 1));
        return Offset.lerp(Offset.lerp(from, bend, e), Offset.lerp(bend, goal, e), e)!;
      }

      final ahead = path(k + .02) - path(k - .02);
      canvas
        ..save()
        ..translate(path(k).dx, path(k).dy)
        ..rotate(math.atan2(ahead.dx, -ahead.dy))
        ..scale(1.15 - .6 * k);
      _plane(canvas);
      canvas.restore();
    }
  }

  static void _plane(Canvas canvas) {
    const nose = Offset(0, -20);
    canvas
      ..drawPath(
        Path()..addPolygon(const [
          Offset(2, -13),
          Offset(19, 21),
          Offset(2, 27),
          Offset(-15, 21),
        ], true),
        Paint()..color = const Color(0x2E1C1030),
      )
      ..drawPath(
        Path()..addPolygon(const [nose, Offset(-17, 14), Offset(-3, 10)], true),
        Paint()..color = const Color(0xFFFFFFFF),
      )
      ..drawPath(
        Path()..addPolygon(const [nose, Offset(17, 14), Offset(3, 10)], true),
        Paint()..color = const Color(0xFFE4E9F5),
      )
      ..drawPath(
        Path()..addPolygon(const [nose, Offset(-3, 10), Offset(0, 19), Offset(3, 10)], true),
        Paint()..color = const Color(0xFF9DB9DE),
      );
  }

  @override
  bool shouldRepaint(_DartsPainter old) => old.from != from || old.to != to;
}
