import 'dart:math' as math;

import '../../../core/core.dart';
import '../../shared/applicants/plant_brush.dart';
import '../plant/pot_motion.dart';

/// Part of the bench where everybody is at the same stage.
typedef Bay = ({Stage stage, double from, double to});

/// The long bench of the greenhouse, worked out from the room the scene has.
/// It is wider than the screen: you walk along it from the seeds to the
/// flowers. Seeds and sprouts are small, so they stand in two rows.
class BenchPlan {
  BenchPlan(this.size, this.clear, this.stages) {
    final least = math.max(size.width * .42, 150.0);
    var x = 0.0;
    for (final MapEntry(key: stage, value: ids) in stages.entries) {
      final step = pitch(stage) * unit;
      final double_ = stage.index < 2 && ids.length > 3;
      final front = double_ ? (ids.length / 2).ceil() : ids.length;
      final row = math.max(0, front - 1) * step + (double_ && ids.length.isEven ? step / 2 : 0);
      final wide = math.max(least, row + step + 34 * unit);
      final first = x + (wide - row) / 2;
      for (final (i, id) in ids.indexed) {
        final back = double_ && i.isOdd;
        spots[id] = (
          at: Offset(first + (double_ ? i / 2 : i) * step, soil - (back ? _riser * unit : 0)),
          unit: unit * (back ? .9 : 1),
          back: back,
        );
      }
      bays.add((stage: stage, from: x, to: x + wide));
      x += wide;
    }
    width = math.max(x, size.width);
  }

  final Size size;

  /// Where the headline ends. Nothing on the bench grows higher.
  final double clear;

  /// The ids of the applicants at each stage, from left to right.
  final Map<Stage, List<String>> stages;

  /// Where the pot of each applicant stands, by their id.
  final Map<String, PotSpot> spots = {};
  final List<Bay> bays = [];
  late final double width;

  /// How much higher the back row stands.
  static const _riser = 30.0;

  /// How far apart the pots of a stage stand, before [unit] is applied.
  static double pitch(Stage s) => switch (s) {
    Stage.enquiry || Stage.applied => 54,
    Stage.verified => 62,
    _ => 74,
  };

  /// The top of the bench. Its front and the floor are below, and the last 36
  /// pixels belong to the edge of the page.
  late final double top = size.height - 36 - (size.height * .1).clamp(34.0, 46.0);

  /// The scale of the pots and plants. A plant in flower fits under the
  /// headline with it.
  late final double unit = ((top - clear - 6) / (potTall + stemAt(4) + 22)).clamp(.6, 1.14);

  /// Soil level of the front row. Pots stand a little back from the edge.
  double get soil => top - potTall * unit - 1;

  /// The top of the step that carries the back row.
  double get riser => top - _riser * unit;

  /// Whether the pots of [b] stand in two rows.
  bool hasRiser(Bay b) => b.stage.index < 2 && (stages[b.stage]?.length ?? 0) > 3;

  Bay bay(Stage s) => bays[s.index];

  /// The scroll offset that brings [x] to the middle of the screen.
  double walkTo(double x) => (x - size.width / 2).clamp(0, width - size.width);
}
