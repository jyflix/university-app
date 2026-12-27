import 'package:campus/core/campus/store.dart';
import 'package:flutter_test/flutter_test.dart';

/// Faces, marks and clouds are thrown with these dice. A browser rounds large
/// products, so they multiply in halves: the result has to be the exact one,
/// or the campus would be another one there.
void main() {
  test('the dice lose nothing on the way', () {
    final mask = BigInt.from(0x7fffffff);
    for (final seed in [
      0,
      1,
      -5,
      4002,
      0x3fffffff,
      0x3fffffff * 31 + 7,
      for (var i = 0; i < 300; i++) i * 7919 + i * i * 31,
    ]) {
      final dice = Dice(seed);
      var state = (BigInt.from(seed) * BigInt.from(2654435761) + BigInt.from(1013904223)) & mask;
      for (var i = 0; i < 20; i++) {
        state = (state * BigInt.from(1103515245) + BigInt.from(12345)) & mask;
        expect(dice.next(10000), (state >> 8).toInt() % 10000, reason: 'throw $i with $seed');
      }
    }
  });
}
