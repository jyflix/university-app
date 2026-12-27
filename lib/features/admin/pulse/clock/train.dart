import 'dart:math' as math;

import '../../../../core/core.dart';
import '../parts.dart';

/// One toothed wheel of the train: its shape, its place, and how it meshes with
/// its neighbours.
class Wheel {
  Wheel(this.part, this.teeth, this.hub, this.radius, this.module, this.rest, this.way) {
    outline = _outline();
    rim = Path.combine(
      PathOperation.difference,
      outline,
      Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: radius * .8)),
    );
    body = Path.combine(PathOperation.difference, outline, _holes());
  }
  final Part part;
  final int teeth;
  final Offset hub;

  /// Radius at which it touches its neighbours.
  final double radius;

  /// The size of a tooth: [radius] times two, divided by [teeth]. Wheels only
  /// mesh when it is the same for both.
  final double module;

  /// Angle at which its teeth fall into the gaps of the wheel before it.
  final double rest;

  /// 1 when it turns clockwise, -1 when it turns the other way, as its neighbours
  /// do.
  final int way;

  /// The whole wheel, only its toothed edge, and the wheel with its openings cut
  /// out. All lie around the origin, at angle zero.
  late final Path outline, rim, body;

  /// How far the teeth reach from the hub.
  double get reach => radius + module;

  /// The angle after the train has moved on by [travel] teeth.
  double turned(double travel) => rest + way * travel * 2 * math.pi / teeth;

  Path _outline() {
    final pitch = 2 * math.pi / teeth, tip = radius + module * .92, root = radius - module * 1.12;
    final p = Path();
    for (var i = 0; i < teeth; i++) {
      final a = i * pitch;
      for (final (at, r) in [
        (-.29, root),
        (-.23, radius - module * .3),
        (-.14, tip),
        (.14, tip),
        (.23, radius - module * .3),
        (.29, root),
      ]) {
        final o = Offset.fromDirection(a + at * pitch, r);
        i == 0 && at == -.29 ? p.moveTo(o.dx, o.dy) : p.lineTo(o.dx, o.dy);
      }
    }
    return p..close();
  }

  /// What is cut out of the plate: petals, windows, crescents or plain spokes.
  Path _holes() {
    final p = Path(), inner = radius * .32, outer = radius * .72;
    void ring(int n, Path Function() hole, [double from = 0]) {
      for (var i = 0; i < n; i++) {
        p.addPath(
          hole().transform(Matrix4.rotationZ(from + i * 2 * math.pi / n).storage),
          Offset.zero,
        );
      }
    }

    Path spoke(int n, double bar) {
      // An opening between two spokes with soft corners.
      final half = math.pi / n, a = half - bar / outer, b = half - bar / inner;
      return Path()
        ..moveTo(inner * math.cos(-b), inner * math.sin(-b))
        ..lineTo(outer * .95 * math.cos(-a), outer * .95 * math.sin(-a))
        ..quadraticBezierTo(
          outer * math.cos(-a),
          outer * math.sin(-a),
          outer * math.cos(-a * .9),
          outer * math.sin(-a * .9),
        )
        ..arcToPoint(
          Offset(outer * math.cos(a * .9), outer * math.sin(a * .9)),
          radius: Radius.circular(outer),
        )
        ..quadraticBezierTo(
          outer * math.cos(a),
          outer * math.sin(a),
          outer * .95 * math.cos(a),
          outer * .95 * math.sin(a),
        )
        ..lineTo(inner * math.cos(b), inner * math.sin(b))
        ..arcToPoint(
          Offset(inner * math.cos(-b), inner * math.sin(-b)),
          radius: Radius.circular(inner),
          clockwise: false,
        )
        ..close();
    }

    switch (part) {
      case Part.classes:
        ring(6, () => spoke(6, radius * .055));
      case Part.hostel:
        ring(
          6,
          () =>
              Path()
                ..addOval(Rect.fromCircle(center: Offset(radius * .54, 0), radius: radius * .17)),
        );
      case Part.library:
        ring(5, () => spoke(5, radius * .06));
      case Part.kitchen:
        ring(4, () => spoke(4, radius * .08));
      case Part.fees:
        // The petals of the registrar's lotus.
        ring(
          8,
          () => Path()
            ..moveTo(inner * 1.02, 0)
            ..cubicTo(radius * .44, -radius * .2, radius * .62, -radius * .17, outer, 0)
            ..cubicTo(radius * .62, radius * .17, radius * .44, radius * .2, inner * 1.02, 0)
            ..close(),
        );
      case Part.repairs:
        ring(3, () => spoke(3, radius * .09), .4);
    }
    return p;
  }
}

/// Where everything in the clock room is, for one size of the scene. The
/// picture belongs below [top], where the usual headline ends. A wheel that
/// comes closer brings a longer headline, so it stays below [clear].
class TrainPlan {
  TrainPlan(this.size, this.top, this.clear) {
    final w = size.width, field = size.height - top;
    // On a flat scene the outer wheels have to come down, or their tops would
    // reach into the headline, and the inner ones apart, or their plates would
    // lie on each other.
    final flat = ((232 - field) / 60).clamp(0.0, 1.0);
    final rows = [
      for (final (tall, low) in const [
        (.48, .5),
        (.87, .88),
        (.63, .42),
        (.9, .38),
        (.65, .82),
        (.4, .54),
      ])
        top + field * (tall + (low - tall) * flat),
    ];
    const first = 38.0;
    final last = w - 38;

    double wide(double m) {
      var x = 0.0;
      for (var i = 1; i < _teeth.length; i++) {
        final d = m * (_teeth[i - 1] + _teeth[i]) / 2, dy = rows[i] - rows[i - 1];
        x += math.sqrt(math.max(0, d * d - dy * dy));
      }
      return x;
    }

    // Look for the size of a tooth that lets six meshing wheels span the screen.
    var lo = .5, hi = 14.0;
    for (var i = 0; i < 40; i++) {
      final mid = (lo + hi) / 2;
      wide(mid) < last - first ? lo = mid : hi = mid;
    }
    final m = lo;
    var hub = Offset(first, rows.first);
    var rest = 0.0;
    for (var i = 0; i < _teeth.length; i++) {
      if (i > 0) {
        final d = m * (_teeth[i - 1] + _teeth[i]) / 2, dy = rows[i] - rows[i - 1];
        final next = Offset(hub.dx + math.sqrt(math.max(0, d * d - dy * dy)), rows[i]);
        // Where a tooth of the wheel before touches, this one has a gap.
        final toward = (next - hub).direction;
        rest = toward + math.pi - math.pi / _teeth[i] + (toward - rest) * _teeth[i - 1] / _teeth[i];
        hub = next;
      }
      wheels.add(
        Wheel(Part.values[i], _teeth[i], hub, m * _teeth[i] / 2, m, rest, i.isEven ? 1 : -1),
      );
    }
  }

  static const _teeth = [32, 20, 24, 18, 20, 30];

  final Size size;
  final double top;
  final double clear;
  final wheels = <Wheel>[];

  double get field => size.height - top;

  double get dialRadius => math.min(size.width * .36, field * .64);
  Offset get dial => Offset(size.width * .5, top + dialRadius * 1.1);

  /// The middle of a wheel that has come closer.
  Offset get front => Offset(size.width / 2, clear + (size.height - clear) * .5);
  double get frontRadius => math.min((size.height - clear) * .47, size.width * .31);

  /// The point where wheel [i] touches the next one.
  Offset mesh(int i) {
    final a = wheels[i], b = wheels[i + 1];
    return a.hub + (b.hub - a.hub) * (a.radius / (a.radius + b.radius));
  }

  /// The scale of the enamel plates. They get smaller on a flat scene.
  double get plates => (field / 210).clamp(.8, 1);

  /// The middle of the red wheel that turns when somebody needs help.
  Offset get alarm => Offset(size.width * .5, top + alarmRadius + 6);
  double get alarmRadius => math.min(38, field * .24);
}
