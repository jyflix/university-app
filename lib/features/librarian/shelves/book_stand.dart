import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/physics.dart';

import '../../../core/core.dart';

/// A book on the reading stand under a brass lamp. Turn it with a finger. The
/// other copies that are in lie beside it.
class BookStand extends StatefulWidget {
  const BookStand(this.book, {super.key, required this.clear, required this.copiesIn});
  final Book book;

  /// Where the headline ends, in pixels from the top.
  final double clear;
  final int copiesIn;

  @override
  State<BookStand> createState() => _BookStandState();
}

class _BookStandState extends State<BookStand> with SingleTickerProviderStateMixin {
  late final _spin = AnimationController.unbounded(vsync: this);

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  /// Lets the book swing on to the front or the back, whichever is nearer.
  void _letGo(double speed) {
    final aim = ((_spin.value - speed * .0016) / math.pi).round() * math.pi;
    if (context.calm) {
      _spin.value = aim;
      return;
    }
    _spin.animateWith(
      SpringSimulation(
        const SpringDescription(mass: 1, stiffness: 120, damping: 14),
        _spin.value,
        aim,
        -speed * .011,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final light = LibraryLight(
      context.select<CampusClock, double>((c) => (c.hour * 2).floor() / 2),
      dark: context.hues.dark,
    );
    final time = Ambient.of(context);
    return LayoutBuilder(
      builder: (context, box) {
        final size = box.biggest;
        final table = size.height - 44;
        final tall = math.min(250.0, table - widget.clear - 34);
        final at = Offset(size.width * .4, table - tall / 2 + 4);
        return Stack(
          children: [
            Positioned.fill(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _StandPainter(
                    light,
                    widget.book,
                    math.min(5, widget.copiesIn - 1),
                    table: table,
                    at: at,
                    tall: tall,
                    clear: widget.clear,
                  ),
                ),
              ),
            ),
            Positioned(
              left: at.dx - tall * .6,
              top: at.dy - tall / 2,
              width: tall * 1.2,
              height: tall,
              child: Semantics(
                image: true,
                label: '${widget.book.title}, front cover',
                hint: 'Slide sideways to turn it',
                child: EagerDrag(
                  onStart: (_) => _spin.stop(),
                  onMove: (d) => _spin.value -= d.delta.dx * .011,
                  onEnd: (v) => _letGo(v.dx),
                  child: Center(
                    child: Appear(
                      from: const Offset(0, -46),
                      child: AnimatedBuilder(
                        animation: Listenable.merge([_spin, time]),
                        builder: (context, _) => Book3D(
                          widget.book,
                          height: tall,
                          spine: spineSize(widget.book, 210),
                          turn:
                              1.2 +
                              _spin.value +
                              (context.calm ? 0 : math.sin(time.value * .8) * .04),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _StandPainter extends CustomPainter {
  _StandPainter(
    this.light,
    this.book,
    this.others, {
    required this.table,
    required this.at,
    required this.tall,
    required this.clear,
  });
  final LibraryLight light;
  final Book book;

  /// Copies lying beside the one on the stand.
  final int others;
  final double table;
  final Offset at;
  final double tall;
  final double clear;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint();
    canvas
      ..clipRect(Offset.zero & size)
      ..drawRect(Offset.zero & size, p..color = light.wall);
    // Panels on the wall.
    final panel = Color.lerp(light.wall, light.wallDeep, .7)!;
    for (var x = -30.0; x < size.width; x += 118) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(x, clear + 16, x + 104, table - 16),
          const Radius.circular(5),
        ),
        p..color = panel,
      );
    }
    // The lamp and the light it throws.
    final bulb = Offset(size.width - 62, math.max(clear + 26, table - 196));
    final glow = .24 + .28 * light.lamps;
    canvas.drawPath(
      Path()..addPolygon([
        bulb + const Offset(-30, 14),
        bulb + const Offset(30, 14),
        Offset(size.width + 30, table),
        Offset(size.width * .18, table),
      ], true),
      Paint()
        ..shader = ui.Gradient.linear(bulb, Offset(bulb.dx - 60, table), [
          const Color(0xFFFFE6A3).withValues(alpha: glow),
          const Color(0x00FFE6A3),
        ]),
    );
    canvas
      ..drawRect(Rect.fromLTRB(0, table, size.width, size.height), p..color = light.wood)
      ..drawRect(Rect.fromLTWH(0, table, size.width, 5), p..color = light.woodLight)
      ..drawOval(
        Rect.fromCenter(center: Offset(at.dx, table + 9), width: tall * .8, height: 14),
        p..color = const Color(0xFF1A0E14).withValues(alpha: .34),
      );
    final arm = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..color = light.brass;
    final foot = Offset(size.width - 26, table + 4);
    canvas
      ..drawPath(
        Path()
          ..moveTo(foot.dx, foot.dy)
          ..lineTo(foot.dx, bulb.dy + 6)
          ..quadraticBezierTo(foot.dx, bulb.dy - 18, bulb.dx, bulb.dy - 14),
        arm,
      )
      ..drawOval(
        Rect.fromCenter(center: foot + const Offset(-4, 4), width: 50, height: 12),
        p..color = light.brass,
      )
      ..drawCircle(bulb + const Offset(0, 13), 7, p..color = const Color(0xFFFFF4D0))
      ..drawPath(
        Path()
          ..moveTo(bulb.dx - 34, bulb.dy + 14)
          ..quadraticBezierTo(bulb.dx - 28, bulb.dy - 15, bulb.dx, bulb.dy - 15)
          ..quadraticBezierTo(bulb.dx + 28, bulb.dy - 15, bulb.dx + 34, bulb.dy + 14)
          ..close(),
        p..color = light.on(const Color(0xFF1F8A5F)),
      );
    // The other copies, flat on the table.
    final spine = spineSize(book, 128);
    final art = SpineArt(book, spine, light: light.on);
    final d = Dice(stableHash(book.id));
    const small = .82;
    for (var i = 0; i < others; i++) {
      canvas
        ..save()
        ..translate(size.width - 48 + d.unit() * 9, table + 5 - (i + 1) * spine.width * small)
        ..scale(small)
        ..rotate(math.pi / 2);
      art.paint(canvas);
      canvas.restore();
    }
    art.dispose();
  }

  @override
  bool shouldRepaint(_StandPainter old) =>
      old.light != light ||
      old.book != book ||
      old.others != others ||
      old.table != table ||
      old.at != at ||
      old.tall != tall ||
      old.clear != clear;
}
