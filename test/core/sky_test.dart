import 'dart:math' as math;

import 'package:campus/core/core.dart';
import 'package:flutter_test/flutter_test.dart';

double _contrast(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return (math.max(x, y) + .05) / (math.min(x, y) + .05);
}

/// Words and buttons on the sky stand out enough from it at every hour.
void main() {
  test('words in the sky can be read at any hour', () {
    for (final dim in [0.0, .22]) {
      for (var h = 0.0; h < 24; h += .1) {
        final sky = SkyTone.at(h, dim: dim);
        void reads(Color ink, List<double> down) {
          for (final d in down) {
            expect(
              _contrast(ink, Color.lerp(sky.top, sky.middle, d)!),
              greaterThan(4),
              reason: '${h.toStringAsFixed(1)} o’clock, $d down',
            );
          }
        }

        // The greeting, the headline and the line below it.
        reads(sky.ink, [.5, .65, .8]);
        // Buttons and the title at the upper edge.
        reads(sky.barInk, [.15, .3, .4]);
      }
    }
  });
}
