import 'dart:math' as math;
import 'dart:ui' as ui;

import '../../../core/core.dart';
import '../rounds/plan_layout.dart';
import '../rounds/plan_painter.dart';

/// The plan in red light, with whoever needs help standing where they are.
class AlertPlan extends StatelessWidget {
  const AlertPlan({super.key, required this.alert, required this.clear});
  final SosAlert alert;
  final double clear;

  /// The place on the plan that an alert names, if it is on it.
  static Place? placeOf(String name) => University.places.where((p) => name.toLowerCase().contains(p.name.toLowerCase())).firstOrNull;

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final people = context.campus.people;
    return LayoutBuilder(builder: (context, box) {
      final plan = PlanLayout(box.biggest, clear, [for (final c in context.campus.safety.patrol) c.id]);
      return ExcludeSemantics(
        child: Stack(children: [
          Positioned.fill(child: RepaintBoundary(child: CustomPaint(painter: PlanPainter(plan, now.hour + now.minute / 60)))),
          Positioned.fill(
            child: RepaintBoundary(
              child: CustomPaint(painter: _RedPainter(plan, placeOf(alert.place), alert.status, people.byId(alert.personId).face, people.find(alert.responderId)?.face, Ambient.of(context))),
            ),
          ),
        ]),
      );
    });
  }
}

class _RedPainter extends CustomPainter {
  _RedPainter(this.plan, this.place, this.status, this.face, this.helper, this.time) : super(repaint: time);
  final PlanLayout plan;
  final Place? place;
  final AlertStatus status;
  final Face face;
  final Face? helper;
  final ValueNotifier<double> time;

  static const _dark = Color(0xFF4A0D16);

  @override
  void paint(Canvas canvas, Size size) {
    final t = time.value;
    final over = status == AlertStatus.resolved;
    final all = Path()..addRect(Offset.zero & size);
    final at = place == null ? null : plan.at(place!.id);
    final u = plan.unit;
    final tint = over ? const Color(0xFF12303A) : _dark;
    if (at == null) {
      canvas.drawPath(all, Paint()..color = tint.withValues(alpha: .78));
    } else {
      for (final grow in const [0.0, 14.0]) {
        canvas.drawPath(Path.combine(PathOperation.difference, all, Path()..addOval(Rect.fromCircle(center: at - Offset(0, u * .3), radius: u * 1.35 + grow))), Paint()..color = tint.withValues(alpha: .54));
      }
      if (!over) {
        for (var i = 0; i < 3; i++) {
          final beat = (t * .5 + i / 3) % 1;
          canvas.drawCircle(
              at,
              u * (.5 + 1.9 * beat),
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = 5 * (1 - beat) + .5
                ..color = const Color(0xFFFF6A52).withValues(alpha: .95 * (1 - beat)));
        }
      }
      if (status == AlertStatus.responding) _way(canvas, at, t);
      paintFigure(canvas, at + const Offset(0, 6), u * 1.5, face, raise: over ? .1 : .86 + .1 * math.sin(t * 4), lids: 0);
      if (helper != null && status != AlertStatus.open) {
        final from = plan.at('gate');
        paintFigure(canvas, over ? at + Offset(u * .8, 7) : Offset.lerp(from, at, .3)! + const Offset(0, 5), u * 1.3, helper!, step: over ? 0 : t * 2.4);
      }
    }
    canvas.drawRect(Rect.fromLTRB(0, 0, size.width, plan.clear + 34), Paint()..shader = ui.Gradient.linear(Offset(0, plan.clear - 26), Offset(0, plan.clear + 34), [tint.withValues(alpha: .86), tint.withValues(alpha: 0)]));
  }

  /// Dots that run from the gate to whoever waits.
  void _way(Canvas canvas, Offset to, double t) {
    final from = plan.at('gate');
    final far = (to - from).distance;
    final p = Paint()..color = const Color(0xFFFFE9B8);
    for (var d = (t * 22) % 11; d < far; d += 11) {
      canvas.drawCircle(Offset.lerp(from, to, d / far)!, 2.6, p);
    }
  }

  @override
  bool shouldRepaint(_RedPainter old) => old.plan != plan || old.status != status || old.place != place || old.face != face;
}
