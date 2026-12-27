import 'dart:math' as math;

import '../../../core/core.dart';
import 'plant_brush.dart';
import 'plant_look.dart';
import 'words.dart';

/// Somebody's plant in its pot, small, for lists.
class PlantThumb extends StatelessWidget {
  const PlantThumb(this.a, {super.key, this.size = 52});
  final Applicant a;
  final double size;

  @override
  Widget build(BuildContext context) {
    final look = PlantLook.of(a);
    final droop = droopOf(a, a.need, context.campus.clock.now);
    final dim = context.hues.dark;
    // Seedlings are shown closer, so they do not get lost over their pots.
    final tall = stemAt(a.stage.level) * look.tall + (a.stage.index > 2 ? 24 : 12);
    final unit = math.min(size * 1.02 / (tall + potTall), size / 62);
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size(size * .92, size),
          painter: _ThumbPainter(look, a.stage.level, droop, unit, dim),
        ),
      ),
    );
  }
}

class _ThumbPainter extends CustomPainter {
  _ThumbPainter(this.look, this.growth, this.droop, this.unit, this.dim);
  final PlantLook look;
  final double growth;
  final double droop;
  final double unit;
  final bool dim;

  @override
  void paint(Canvas canvas, Size size) {
    Color light(Color c) => dim ? Color.lerp(c, const Color(0xFF17122E), .1)! : c;
    canvas.translate(size.width / 2, size.height - potTall * unit);
    paintPlant(canvas, look, growth, unit: unit, droop: droop, light: light);
    paintPot(canvas, look, unit: unit, light: light);
  }

  @override
  bool shouldRepaint(_ThumbPainter old) =>
      old.look != look ||
      old.growth != growth ||
      old.droop != droop ||
      old.unit != unit ||
      old.dim != dim;
}
