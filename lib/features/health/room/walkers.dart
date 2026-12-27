import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import '../../../core/core.dart';
import 'room_motion.dart';
import 'room_plan.dart';

/// Paints somebody on the way between the bench and the chair, or on the chair.
/// They grow as they come closer. [time] makes them blink.
void paintPatient(Canvas canvas, RoomPlan plan, Walker who, double time, {SkyTone? tone}) {
  final way = who.way, far = plan.person, near = plan.near, blink = time % 3.7;
  final lids = blink < .16 ? math.sin(blink / .16 * math.pi) : 0.0;
  final gate = Offset(plan.opening.center.dx, plan.opening.bottom + 4);
  if (way < Walker.door) {
    // Off the bench with a small hop, then along it.
    final k = way / Walker.door, hop = Offset(0, math.sin(who.up * math.pi) * far * .06);
    final x = who.from * plan.size.width;
    who.up < .5
        ? paintFigure(
            canvas,
            Offset(x, plan.bench) - hop,
            far,
            who.face,
            tone: tone,
            sitting: true,
            lids: lids,
            held: who.held,
          )
        : paintFigure(
            canvas,
            Offset.lerp(Offset(x, plan.porch), gate, k)! - hop,
            far * (1 + .1 * k),
            who.face,
            tone: tone,
            step: way * 11,
            lids: lids,
            held: who.held,
          );
    return;
  }
  // The closer somebody comes, the faster they grow.
  final k = (way - Walker.door) / (1 - Walker.door), low = far * 1.1;
  final tall = low * math.pow(near / low, k);
  final feet = Offset.lerp(gate, plan.seat + Offset(0, near * .147), (tall - low) / (near - low))!;
  if (who.sit == 0) {
    paintFigure(canvas, feet, tall, who.face, step: way * 11, lids: lids, held: who.held);
  } else {
    final down = Curves.easeInOut.transform(who.sit), held = who.held;
    paintFigure(
      canvas,
      feet + Offset(math.sin(time * .8) * .8 * down, near * lerpDouble(-.267, -.147, down)!),
      tall,
      who.face,
      sitting: true,
      lids: lids,
      // The token goes under the desk with their hands.
      held: held == null || down == 1
          ? null
          : (canvas) {
              canvas.translate(0, 52 * down);
              held(canvas);
              canvas.translate(0, -52 * down);
            },
    );
  }
}

/// Paints whoever is walking on the veranda, on the way in or out. It lies behind
/// the door. Inside the room [ChairPainter] takes over.
class VerandaWalkPainter extends CustomPainter {
  VerandaWalkPainter(this.plan, this.tone, this.motion, this.time)
    : super(repaint: Listenable.merge([motion, time]));
  final RoomPlan plan;
  final SkyTone tone;
  final RoomMotion motion;
  final ValueNotifier<double> time;

  @override
  void paint(Canvas canvas, Size size) {
    final out = [
      for (final w in [motion.leaver, motion.guest])
        if (w != null && w.way < Walker.door) w,
    ];
    if (out.isEmpty) return;
    canvas
      ..save()
      ..clipRect(plan.opening);
    for (final w in out) {
      paintPatient(canvas, plan, w, time.value, tone: tone);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(VerandaWalkPainter old) =>
      old.plan != plan || old.tone != tone || old.motion != motion || old.time != time;
}
