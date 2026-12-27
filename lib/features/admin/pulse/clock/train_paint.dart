import 'dart:math' as math;
import 'dart:ui' as ui;

import '../../../../core/core.dart';
import '../parts.dart';
import 'room_light.dart';
import 'room_paint.dart';
import 'train.dart';
import 'wheel_paint.dart';
import 'works.dart';

/// The three layers of the train. [wheels] lies below the caught slips. [grip]
/// lies over them: the teeth that hold them, and the enamel plates. [front] is
/// the wheel that came closer, over everything else.
enum TrainLayer { wheels, grip, front }

/// Everything needed to draw the works at any moment.
class TrainLook {
  const TrainLook({
    required this.plan,
    required this.light,
    required this.readings,
    required this.ink,
    required this.works,
    required this.flips,
    required this.shown,
    required this.help,
    required this.caught,
  });
  final TrainPlan plan;
  final RoomLight light;
  final Map<Part, Reading> readings;
  final PlateInk ink;
  final Works works;
  final Map<Part, double> flips;

  /// The old numbers of the plates that are turning over.
  final Map<Part, String> shown;
  final String? help;

  /// Where slips are caught: 0 is between the first wheel and the second.
  final List<int> caught;
}

/// Where wheel [w] is and how large, once it has come [t] of the way out of
/// the train. It swings round the middle rather than sliding.
(Offset, double) placeOf(TrainPlan plan, Wheel w, double t) {
  if (t == 0) return (w.hub, 1);
  final way = plan.front - w.hub;
  final side =
      Offset(-way.dy, way.dx) *
      (.22 * math.sin(t.clamp(0, 1) * math.pi) * (w.hub.dx < plan.front.dx ? 1 : -1));
  return (w.hub + way * t + side, 1 + (plan.frontRadius / w.radius - 1) * t);
}

/// Paints one [layer] of the train. The lowest one also has the dust, the
/// pigeon and the red alarm wheel.
class TrainPainter extends CustomPainter {
  TrainPainter(this.look, this.layer, this.time, Listenable moves) : super(repaint: moves);
  final TrainLook look;
  final TrainLayer layer;
  final ValueNotifier<double> time;

  @override
  void paint(Canvas canvas, Size size) {
    final TrainLook(:plan, :light, :works) = look;
    final travel = works.travel(time.value);
    if (layer == TrainLayer.wheels) {
      paintAir(canvas, plan, light, time.value, works.stir);
      if (look.help != null) _alarm(canvas);
    }
    if (layer == TrainLayer.front) {
      final near = works.fronts.fold(0.0, math.max).clamp(0.0, 1.0);
      if (near > 0) {
        canvas.drawRect(
          Offset.zero & size,
          Paint()..color = const Color(0xFF160B20).withValues(alpha: .7 * near),
        );
      }
    }
    switch (layer) {
      case TrainLayer.wheels:
        // Every other wheel lies a little deeper.
        for (final i in const [1, 3, 5, 0, 2, 4]) {
          if (works.fronts[i] == 0) _wheel(canvas, plan.wheels[i], travel, 0);
        }
      case TrainLayer.grip:
        for (final i in look.caught) {
          final w = plan.wheels[i.isEven ? i : i + 1];
          if (works.fronts[w.part.index] > 0) continue;
          canvas
            ..save()
            ..clipPath(_bite(plan, i));
          _wheel(canvas, w, travel, 0);
          canvas.restore();
        }
        for (final w in plan.wheels) {
          if (works.fronts[w.part.index] == 0) _plate(canvas, w, w.hub, plan.plates);
        }
      case TrainLayer.front:
        for (final w in plan.wheels) {
          final t = works.fronts[w.part.index];
          if (t > 0) _wheel(canvas, w, travel, t);
        }
    }
  }

  /// The part of a wheel that lies over the foot of slip [i]: a few teeth and the
  /// rim they sit on.
  static Path _bite(TrainPlan plan, int i) {
    final w = plan.wheels[i.isEven ? i : i + 1], at = plan.mesh(i);
    final toward = (at - w.hub).direction, half = w.module * 4.2 / w.radius;
    return Path()
      ..moveTo(w.hub.dx, w.hub.dy)
      ..lineTo(
        w.hub.dx + math.cos(toward - half) * w.reach * 1.2,
        w.hub.dy + math.sin(toward - half) * w.reach * 1.2,
      )
      ..lineTo(
        w.hub.dx + math.cos(toward + half) * w.reach * 1.2,
        w.hub.dy + math.sin(toward + half) * w.reach * 1.2,
      )
      ..close();
  }

  void _wheel(Canvas canvas, Wheel w, double travel, double t) {
    final (at, scale) = placeOf(look.plan, w, t);
    paintWheel(
      canvas,
      w,
      at,
      w.turned(travel),
      look.readings[w.part]!.polished(w.teeth),
      look.light,
      scale: scale,
      lift: t,
    );
    if (t > 0) {
      _plate(
        canvas,
        w,
        at - Offset(0, w.radius * scale * .24 * t),
        look.plan.plates * (1 + .7 * t),
      );
    }
  }

  void _plate(Canvas canvas, Wheel w, Offset at, double k) {
    final reading = look.readings[w.part]!,
        figure = look.shown[w.part] ?? reading.figure,
        name = reading.of ?? w.part.label;
    // On a wheel that is cut off by the edge the plate stays on the screen.
    final half = plateSize(look.ink, figure, name, k).width / 2 + 5;
    final x = at.dx.clamp(half, math.max(half, look.plan.size.width - half)).toDouble();
    paintPlate(
      canvas,
      Offset(x, at.dy),
      look.ink,
      figure,
      name,
      look.light,
      k: k,
      flip: look.flips[w.part] ?? 0,
    );
  }

  /// The red wheel that says somebody needs help. It turns by itself, much faster
  /// than the train.
  void _alarm(Canvas canvas) {
    final plan = look.plan, t = time.value, at = plan.alarm, r = plan.alarmRadius;
    final glow = .5 + .5 * math.sin(t * 7);
    canvas.drawCircle(
      at,
      r * 3,
      Paint()
        ..shader = ui.Gradient.radial(at, r * 3, [
          const Color(0xFFFF3B28).withValues(alpha: .3 + .4 * glow),
          const Color(0x00FF3B28),
        ]),
    );
    final wheel = _red ??= Wheel(Part.kitchen, 16, Offset.zero, 40, 5, 0, 1);
    paintWheel(canvas, wheel, at, t * 9, glow, look.light, scale: r / 40, metal: alarmMetal);
    paintPlate(canvas, at, look.ink, look.help!, 'Help', look.light, rim: const Color(0xFFB3190F));
  }

  static Wheel? _red;

  @override
  bool shouldRepaint(TrainPainter old) => true;
}
