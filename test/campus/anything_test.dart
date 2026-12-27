import 'package:campus/core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/everything.dart';
import '../support/sanity.dart';

/// Anything may happen in any order, and most things twice: a finger that
/// presses again, a page that was left open, two people at the same desk.
void main() {
  var at = DateTime(2026, 7, 14, 10, 20);

  Campus make([DateTime? from]) {
    at = from ?? DateTime(2026, 7, 14, 10, 20);
    return Campus(clock: CampusClock(source: () => at), persist: false)..reset();
  }

  test('every example day makes sense', () {
    for (final day in [
      DateTime(2026, 7, 14),
      DateTime(2026, 7, 19),
      DateTime(2026, 2, 28),
      DateTime(2026, 12, 31),
    ]) {
      for (var minute = 10; minute < 24 * 60; minute += 47) {
        final c = make(dayPlus(day, 0, minute));
        expect(impossible(c), isEmpty, reason: '${c.clock.now}');
      }
    }
  });

  test('whatever people do, the campus goes on making sense', () {
    for (var seed = 0; seed < 12; seed++) {
      final c = make(DateTime(2026, 7, 14 + seed % 6, 6 + seed, 5)), anything = Everything(c, seed);
      final done = <String>[];
      for (var i = 0; i < 300; i++) {
        done.add(anything.any());
        at = at.add(const Duration(seconds: 20));
        expect(
          impossible(c),
          isEmpty,
          reason: 'seed $seed, after ${done.reversed.take(6).join(', ')}',
        );
      }
    }
  });

  for (final name in Everything(make(), 0).once.keys) {
    test('to $name a second time changes nothing', () {
      for (var seed = 0; seed < 12; seed++) {
        final c = make(), anything = Everything(c, seed);
        for (var i = 0; i < seed * 16; i++) {
          anything.any();
        }
        final act = anything.once[name]!()..call();
        // Later, and still nothing new to say.
        at = at.add(const Duration(minutes: 1));
        final before = c.encode();
        act();
        expect(c.encode(), before, reason: 'seed $seed');
      }
    });
  }
}
