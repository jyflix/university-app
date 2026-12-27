import 'dart:math' as math;
import 'dart:ui' as ui;

import '../../../core/core.dart';
import '../bus/bus_art.dart';

/// Where the seats are inside a bus drawn in a scene of [size]. The bus is cut
/// open on the side towards you; there are two rows, one behind the other.
class CabinLayout {
  CabinLayout(this.size, double clear, int riders) : columns = math.max(4, (riders / 2).ceil()) {
    top = clear + 25;
    floor = size.height - 50;
    pitch = (size.width - 20) / (columns + .62);
    tall = math.min(pitch * 1.42, (floor - top - 26) * .98);
  }
  final Size size;
  final int columns;

  /// The ceiling, and the front edge of the floor, from the top of the scene.
  late final double top, floor;

  /// From one seat to the next, and how tall a rider would be standing.
  late final double pitch, tall;

  double get _back => floor - tall * .4;

  /// The middle of seat [i]. Seats are counted from the front of the bus, which
  /// is on the right: even ones are in the far row, odd ones in the near row.
  Offset seat(int i) {
    final column = i ~/ 2, near = i.isOdd;
    return Offset(
      size.width - 12 - pitch * (column + (near ? 1.06 : .6)),
      near ? floor - tall * .22 : _back - tall * .16,
    );
  }

  /// Seats shown in the picture.
  int get seats => columns * 2;
}

/// The inside of the bus, with the country behind the windows. Handles swing
/// from the bar when it drives.
class CabinPainter extends CustomPainter {
  CabinPainter(this.layout, this.tone, this.time, {required this.moving, required this.near})
    : super(repaint: time);
  final CabinLayout layout;
  final SkyTone tone;
  final ValueNotifier<double> time;
  final bool moving;

  /// Whether to paint only the seats of the near row, which cover the people in
  /// the far row. Otherwise everything behind them is painted.
  final bool near;

  @override
  void paint(Canvas canvas, Size size) {
    if (near) {
      _seats(canvas, odd: true);
      return;
    }
    final at = layout, t = time.value, p = Paint();
    final lit = tone.night > .3;
    // By night the lamps inside are on, and the walls keep their colour.
    Color inside(Color c) => lit ? Color.lerp(c, const Color(0xFF4A2C1E), .22)! : c;
    final wall = Rect.fromLTRB(0, at.top, size.width, at.floor);
    canvas
      ..drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTRB(-20, at.top - 13, size.width + 20, size.height),
          topLeft: const Radius.circular(20),
          topRight: const Radius.circular(20),
        ),
        p..color = tone.on(busYellow, .55),
      )
      ..drawRect(wall, p..color = inside(const Color(0xFFFFEFD3)))
      ..drawRect(
        Rect.fromLTRB(0, at.top, size.width, at.top + 7),
        p..color = inside(const Color(0xFFE3CBA0)),
      );

    final glass = Rect.fromLTRB(
      0,
      at.top + 24,
      size.width,
      at.top + 24 + (at.floor - at.top) * .42,
    );
    final wide = size.width / 3.3;
    for (var i = -1; i < 4; i++) {
      final pane = RRect.fromLTRBR(
        size.width - wide * (i + 1) + 6,
        glass.top,
        size.width - wide * i - 6,
        glass.bottom,
        const Radius.circular(12),
      );
      canvas
        ..drawRRect(pane.inflate(4), p..color = inside(const Color(0xFFC9B38C)))
        ..save()
        ..clipRRect(pane);
      _outside(canvas, size, glass, moving ? t : 0);
      canvas
        ..drawPath(
          Path()
            ..moveTo(pane.left + wide * .2, glass.bottom)
            ..lineTo(pane.left + wide * .48, glass.top)
            ..lineTo(pane.left + wide * .62, glass.top)
            ..lineTo(pane.left + wide * .34, glass.bottom)
            ..close(),
          p..color = Colors.white.withValues(alpha: lit ? .06 : .16),
        )
        ..restore();
    }
    // The bar with its handles.
    final bar = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..color = inside(const Color(0xFFE9A92B));
    canvas.drawLine(Offset(0, at.top + 15), Offset(size.width, at.top + 15), bar);
    for (var i = 0; i < 7; i++) {
      canvas
        ..save()
        ..translate(size.width * (i + .5) / 7, at.top + 16)
        ..rotate(math.sin(t * (moving ? 2.7 : .8) + i * .5) * (moving ? .17 : .025))
        ..drawLine(
          Offset.zero,
          const Offset(0, 11),
          bar
            ..strokeWidth = 3
            ..color = inside(const Color(0xFF6D6480)),
        )
        ..drawCircle(
          const Offset(0, 17),
          6,
          bar
            ..strokeWidth = 3.4
            ..color = inside(const Color(0xFFFFF9EC)),
        )
        ..restore();
    }
    // Side wall, floor and the step.
    canvas
      ..drawRect(
        Rect.fromLTRB(0, at._back - at.tall * .02, size.width, at.floor + 6),
        p..color = inside(const Color(0xFFB98F6C)),
      )
      ..drawRect(
        Rect.fromLTRB(0, at._back - at.tall * .02, size.width, at._back + 3),
        p..color = inside(const Color(0xFF9C7253)),
      )
      ..drawRect(
        Rect.fromLTRB(0, at.floor + 6, size.width, size.height),
        p..color = tone.on(const Color(0xFFE29F16), .55),
      )
      ..drawRect(
        Rect.fromLTRB(0, at.floor + 6, size.width, at.floor + 12),
        p..color = tone.on(const Color(0xFFFFF4E2), .55),
      );
    _seats(canvas, odd: false);
  }

  void _outside(Canvas canvas, Size size, Rect glass, double t) {
    final p = Paint();
    final ground = glass.top + glass.height * .66;
    canvas
      ..drawRect(
        glass,
        Paint()
          ..shader = ui.Gradient.linear(glass.topCenter, glass.bottomCenter, [
            tone.middle,
            tone.low,
          ]),
      )
      ..drawRect(
        Rect.fromLTRB(0, ground, size.width, glass.bottom),
        p..color = tone.haze(const Color(0xFF86BE66), .12),
      );
    for (var i = 0; i < 6; i++) {
      final far = size.width + 120;
      final x = (i * far / 6 - t * 70) % far - 60;
      canvas.drawOval(
        Rect.fromCenter(center: Offset(x + 30, ground + 2), width: 150, height: 34),
        p..color = tone.haze(const Color(0xFF4F9271), .32),
      );
      paintTree(
        canvas,
        Offset(x, glass.bottom - 3),
        glass.height * .62,
        tone,
        far: .1,
        seed: i + 2,
      );
    }
  }

  void _seats(Canvas canvas, {required bool odd}) {
    final p = Paint();
    final lit = tone.night > .3;
    Color inside(Color c) => lit ? Color.lerp(c, const Color(0xFF2A1A3E), .2)! : c;
    final u = layout.tall;
    for (var i = odd ? 1 : 0; i < layout.seats; i += 2) {
      final s = layout.seat(i);
      canvas
        ..drawRRect(
          RRect.fromLTRBR(
            s.dx - u * .3,
            s.dy - u * .5,
            s.dx + u * .3,
            s.dy + u * .06,
            Radius.circular(u * .1),
          ),
          p..color = inside(const Color(0xFF0A5F88)),
        )
        ..drawRRect(
          RRect.fromLTRBR(
            s.dx - u * .25,
            s.dy - u * .45,
            s.dx + u * .25,
            s.dy,
            Radius.circular(u * .07),
          ),
          p..color = inside(const Color(0xFF1F86B5)),
        )
        ..drawRRect(
          RRect.fromLTRBAndCorners(
            s.dx - u * .18,
            s.dy - u * .5,
            s.dx + u * .18,
            s.dy - u * .34,
            topLeft: Radius.circular(u * .06),
            topRight: Radius.circular(u * .06),
            bottomLeft: Radius.circular(u * .04),
            bottomRight: Radius.circular(u * .04),
          ),
          p..color = inside(const Color(0xFFFFF4E2)),
        )
        ..drawRRect(
          RRect.fromLTRBR(
            s.dx - u * .33,
            s.dy - u * .02,
            s.dx + u * .33,
            s.dy + u * .1,
            Radius.circular(u * .05),
          ),
          p..color = inside(const Color(0xFF0A5F88)),
        )
        ..drawRect(
          Rect.fromLTRB(s.dx - u * .24, s.dy + u * .1, s.dx - u * .19, s.dy + u * .2),
          p..color = inside(const Color(0xFF3A3148)),
        )
        ..drawRect(
          Rect.fromLTRB(s.dx + u * .19, s.dy + u * .1, s.dx + u * .24, s.dy + u * .2),
          p..color = inside(const Color(0xFF3A3148)),
        );
    }
  }

  @override
  bool shouldRepaint(CabinPainter old) =>
      old.tone != tone ||
      old.moving != moving ||
      old.near != near ||
      old.layout.size != layout.size ||
      old.layout.top != layout.top ||
      old.layout.columns != layout.columns;
}
