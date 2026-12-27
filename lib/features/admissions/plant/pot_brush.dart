import 'dart:math' as math;
import 'dart:ui' as ui;

import '../../../core/core.dart';
import '../../shared/applicants/plant_brush.dart';
import 'pot_motion.dart';

/// How far the draught bends a plant just now.
double breeze(MovingPot p, double t) =>
    (math.sin(t * 1.1 + p.at.dx * .011) * .045 + math.sin(t * 2.3 + p.look.seed) * .018) *
    math.min(1, p.growth);

/// Paints pots that can move, grow, shake their heads and be watered.
class PotBrush {
  PotBrush(this.canvas, this.light, this.t);
  final Canvas canvas;
  final Color Function(Color) light;

  /// Seconds, for everything that sways.
  final double t;

  /// The plant in its pot, wherever it is on its way.
  void pot(MovingPot p, {TextPainter? name, bool picked = false}) {
    canvas
      ..save()
      ..translate(p.at.dx, p.at.dy - p.lift);
    if (p.lift < 2) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(5 * p.unit, (potTall + .5) * p.unit),
          width: 42 * p.unit,
          height: 6 * p.unit,
        ),
        Paint()..color = const Color(0xFF2A1038).withValues(alpha: .2),
      );
    }
    if (p.fall > 0) {
      // The seed drops from above and bounces on the soil.
      final drop = Curves.bounceOut.transform(1 - p.fall);
      paintPot(canvas, p.look, unit: p.unit, name: name, picked: picked, light: light);
      canvas.translate(0, -(1 - drop) * 120 * p.unit);
      paintPlant(canvas, p.look, 0, unit: p.unit, light: light);
    } else {
      paintPlant(
        canvas,
        p.look,
        p.growth,
        unit: p.unit,
        droop: p.droop,
        bend: breeze(p, t) + p.wag,
        light: light,
      );
      paintPot(canvas, p.look, unit: p.unit, name: name, picked: picked, light: light);
    }
    canvas.restore();
    if (p.water > 0) _watering(p);
  }

  /// Two small arrows rising over the plant, to show that it can be pulled up.
  void nudge(MovingPot p) {
    if (p.fall > 0 || p.water > 0 || p.held) return;
    final top = p.at.dy - (stemAt(p.growth) * p.look.tall + (p.growth > 2.4 ? 24 : 12)) * p.unit;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (var i = 0; i < 2; i++) {
      final f = (t * .8 + i * .5) % 1;
      final y = top - f * 17, a = math.sin(f * math.pi);
      final arrow = Path()
        ..moveTo(p.at.dx - 7, y)
        ..lineTo(p.at.dx, y - 6)
        ..lineTo(p.at.dx + 7, y);
      canvas
        ..drawPath(
          arrow,
          line
            ..strokeWidth = 5.4
            ..color = const Color(0xFF241C30).withValues(alpha: .5 * a),
        )
        ..drawPath(
          arrow,
          line
            ..strokeWidth = 2.8
            ..color = Colors.white.withValues(alpha: a),
        );
    }
  }

  void _watering(MovingPot p) {
    final f = 1 - p.water / 1.9;
    final show = math.min(1.0, math.min(f * 7, (1 - f) * 7));
    final tilt =
        Curves.easeInOut.transform(((f - .1) / .2).clamp(0, 1)) *
        (1 - Curves.easeInOut.transform(((f - .78) / .16).clamp(0, 1)));
    final top = p.at.dy - (stemAt(p.growth) * p.look.tall + 30) * p.unit;
    final drops = Paint()..color = const Color(0xFFDDF6FF);
    if (tilt > .6) {
      for (var i = 0; i < 9; i++) {
        final k = (f * 5 + i * .37) % 1;
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(p.at.dx + (i % 3 - 1) * 8 * p.unit, ui.lerpDouble(top, p.at.dy, k * k)!),
            width: 2.6,
            height: 6,
          ),
          drops,
        );
      }
    }
    canvas
      ..save()
      ..translate(p.at.dx + 42 * p.unit, top - 6)
      ..scale(p.unit * show)
      ..rotate(-.55 * tilt);
    paintCan(canvas, light);
    canvas.restore();
  }
}

/// A tin watering can with its rose on the left, about 40 wide, standing on the
/// origin.
void paintCan(Canvas canvas, Color Function(Color) light) {
  final tin = Paint()..color = light(const Color(0xFF3C8E9E));
  final dark = Paint()..color = light(const Color(0xFF2B6C7C));
  final line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3
    ..color = dark.color;
  canvas
    ..drawPath(
      Path()
        ..moveTo(6, -20)
        ..cubicTo(8, -40, 32, -34, 24, -8),
      line,
    )
    ..drawPath(
      Path()..addPolygon(const [
        Offset(-7, -5),
        Offset(-24, -22),
        Offset(-21, -25),
        Offset(-6, -14),
      ], true),
      dark,
    )
    ..drawPath(
      Path()..addPolygon(const [
        Offset(-20, -28),
        Offset(-28, -19),
        Offset(-25, -17),
        Offset(-17, -25),
      ], true),
      tin,
    )
    ..drawRRect(RRect.fromLTRBR(-10, -20, 16, 0, const Radius.circular(3)), tin)
    ..drawRRect(RRect.fromLTRBR(6, -20, 16, 0, const Radius.circular(3)), dark)
    ..drawRRect(
      RRect.fromLTRBR(-6, -16, -3.4, -5, const Radius.circular(1.2)),
      Paint()..color = light(const Color(0xFFFFF4E2)).withValues(alpha: .6),
    );
}
