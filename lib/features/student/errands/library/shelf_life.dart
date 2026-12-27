import 'dart:math' as math;
import 'dart:ui' as ui;

import '../../../../core/core.dart';
import 'shelf_layout.dart';
import 'shelf_painter.dart';

/// Draws what moves by itself in the library: the cat asleep on the window
/// sill, and by day the sunbeam from the window with dust in it. It lies over
/// the [ShelfPainter], which then does not have to paint on every frame.
class ShelfLifePainter extends CustomPainter {
  ShelfLifePainter(this.motion, this.light, this.time, {required this.awakeUntil})
    : super(repaint: Listenable.merge([motion, time]));

  /// Only its offset is used, so the cat moves along with the window.
  final ShelfMotion motion;

  /// Decides how strong the sunbeam is and how far it reaches.
  final LibraryLight light;

  /// Seconds of the ambient clock, for the breath of the cat and the dust.
  final ValueNotifier<double> time;

  /// Second of the ambient clock until which the cat has its eyes open and its
  /// head up.
  final double awakeUntil;

  @override
  void paint(Canvas canvas, Size size) {
    // Nothing to draw once the window has been scrolled out of sight.
    if (motion.offset > size.width * 1.4) return;
    final f = ShelfFrame(size.height);
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..translate(-motion.offset, 0);
    _sun(canvas, size, f);
    _cat(canvas, Offset(ShelfLayout.window * .5, f.floor - 8));
    canvas.restore();
  }

  void _sun(Canvas canvas, Size size, ShelfFrame f) {
    final strength = 1 - light.lamps;
    if (strength < .1) return;
    // Low sun reaches further into the room.
    final reach = 150 + 150 * light.sky.glow;
    final beam = Path()
      ..addPolygon([
        Offset(ShelfLayout.window + ShelfLayout.upright, f.beam + 26),
        Offset(ShelfLayout.window + ShelfLayout.upright, f.floor - 10),
        Offset(ShelfLayout.window + reach * .62, f.height),
        Offset(ShelfLayout.window + reach * 1.5, f.height),
      ], true);
    canvas.drawPath(
      beam,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(ShelfLayout.window + ShelfLayout.upright, f.beam),
          Offset(ShelfLayout.window + reach, f.height),
          [const Color(0xFFFFE9B0).withValues(alpha: .34 * strength), const Color(0x00FFE9B0)],
        ),
    );
    final d = Dice(12), t = time.value;
    final mote = Paint();
    for (var i = 0; i < 14; i++) {
      final along = (d.unit() + t * (.008 + d.unit() * .01)) % 1;
      final at = Offset(
        ShelfLayout.window - 10 + along * reach * .9,
        f.beam + 50 + along * f.tall * .8 + (d.unit() - .5) * 60 + math.sin(t * .7 + i) * 6,
      );
      canvas.drawCircle(
        at,
        1 + d.unit() * .8,
        mote
          ..color = const Color(0xFFFFF4D8)
              .withValues(alpha: .75 * strength * math.sin(along * math.pi)),
      );
    }
  }

  void _cat(Canvas canvas, Offset at) {
    final t = time.value;
    final awake = t < awakeUntil;
    final breath = math.sin(t * 1.3) * .9;
    final coat = Paint()..color = light.on(const Color(0xFFE79343));
    final stripe = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..color = light.on(const Color(0xFFB9642A));
    final cream = Paint()..color = light.on(const Color(0xFFFFF0DA));
    final ink = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF3A2420);
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(-50, -11, 100, 11), const Radius.circular(5.5)),
        Paint()..color = light.on(const Color(0xFFD65A9E)),
      )
      ..drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(-50, -5, 100, 5), const Radius.circular(3)),
        Paint()..color = light.on(const Color(0xFFA83C78)),
      );
    final back = Path()
      ..moveTo(-34, -10)
      ..cubicTo(-32, -36 - breath, 4, -42 - breath, 26, -30 - breath * .6)
      ..cubicTo(40, -22, 42, -13, 36, -10)
      ..close();
    canvas.drawPath(back, coat);
    canvas
      ..save()
      ..clipPath(back);
    for (final x in const [2.0, 13.0, 24.0]) {
      canvas.drawLine(Offset(x, -42 - breath), Offset(x + 2.5, -27 - breath * .5), stripe);
    }
    canvas.restore();
    // The tail lies around the body up to the nose. Its tip twitches now and
    // then.
    final flick = math.sin(t * 4) * (math.sin(t * .41) > .72 ? 3.0 : 0);
    canvas
      ..drawPath(
        Path()
          ..moveTo(35, -13)
          ..cubicTo(26, -5, -2, -7, -14, -12 - flick),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 8.5
          ..strokeCap = StrokeCap.round
          ..color = light.on(const Color(0xFFD37F33)),
      )
      ..translate(-27, -21 - (awake ? 7 : 0))
      ..rotate(awake ? .04 : -.16);
    for (final s in const [-1.0, 1.0]) {
      canvas.drawPath(
        Path()..addPolygon([Offset(s * 3, -10), Offset(s * 12, -5), Offset(s * 12.5, -18)], true),
        coat,
      );
    }
    canvas
      ..drawOval(const Rect.fromLTWH(-15, -13, 30, 25), coat)
      ..drawOval(const Rect.fromLTWH(-7.5, 0, 15, 10), cream)
      ..drawLine(const Offset(0, -12), const Offset(0, -7), stripe..strokeWidth = 2.4)
      ..drawLine(const Offset(-5, -11), const Offset(-4, -7.5), stripe)
      ..drawLine(const Offset(5, -11), const Offset(4, -7.5), stripe)
      ..drawCircle(const Offset(0, 2), 1.7, Paint()..color = const Color(0xFFC24D5A));
    for (final s in const [-1.0, 1.0]) {
      if (awake) {
        canvas
          ..drawOval(
            Rect.fromCenter(center: Offset(s * 6.4, -1.4), width: 6, height: 6.6),
            Paint()..color = const Color(0xFFD9E86B),
          )
          ..drawOval(
            Rect.fromCenter(center: Offset(s * 6.4, -1.4), width: 2, height: 5.6),
            Paint()..color = const Color(0xFF2A1A1C),
          );
      } else {
        canvas.drawArc(
          Rect.fromCenter(center: Offset(s * 6.4, -1.6), width: 6.4, height: 4.6),
          .35,
          2.4,
          false,
          ink,
        );
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(ShelfLifePainter old) => old.light != light || old.awakeUntil != awakeUntil;
}
