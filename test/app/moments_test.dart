import 'package:campus/app/app.dart';
import 'package:campus/app/registry.dart';
import 'package:campus/core/core.dart';
import 'package:campus/features/shared/shared_module.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shots.dart';
import '../support/stage.dart';

/// Hours at which sentences are easily wrong: a minute into a meal, between two
/// classes, a Sunday, the last minutes of a year and the first of the next.
final _moments = [
  DateTime(2026, 7, 14, 12, 35),
  DateTime(2026, 7, 14, 16, 20),
  DateTime(2026, 7, 19, 9),
  DateTime(2026, 2, 28, 21, 31),
  DateTime(2026, 12, 31, 23, 50),
  DateTime(2027, 1, 1, 0, 10),
];

/// What is wrong about [line] when somebody reads it at [now], or null.
String? _wrong(String line, DateTime now) {
  DateTime at(RegExpMatch m) => DateTime(
    now.year,
    now.month,
    now.day,
    int.parse(m[1]!) % 12 + (m[3] == 'pm' ? 12 : 0),
    int.parse(m[2]!),
  );
  bool any(String pattern, bool Function(RegExpMatch m) which) =>
      RegExp(pattern).allMatches(line).any(which);
  const clock = r'(\d+):(\d\d) (am|pm)';
  return switch (null) {
    _ when any(r'\b(null|NaN|Infinity)\b|Instance of', (_) => true) => 'a slip of the programmer',
    _ when any(r'(in|for|after) [-\u2212]\d', (_) => true) => 'time does not run backwards',
    _
        when any(
          r'\b1 (minutes|hours|days|weeks|people|classes|students|slips|bills|books|jobs|repairs|registers|sheets|seats|tokens|visitors|parcels|notices|messages|readers|petals|plates|portions|cards|papers|files|stops|riders|rooms)\b',
          (_) => true,
        ) =>
      'one of them is not many',
    _ when any(r'(^|[^\d.,])0 (minutes|min|hours|h|days) (ago|left|late)\b', (_) => true) =>
      'that is now',
    _
        when any(
          '^(?:Breakfast|Lunch|Tea|Dinner|First class) at $clock',
          (m) => at(m).isBefore(now),
        ) =>
      'that has been already',
    _ when any('until $clock', (m) => !at(m).isAfter(now)) => 'that is over',
    _
        when now.weekday == DateTime.sunday &&
            any(r'\bclasses are on\b|\bclass is on\b|^Now in class', (_) => true) =>
      'nobody teaches on a Sunday',
    _ => null,
  };
}

/// Everything written on the screen, with plain spaces.
Iterable<String> _lines(WidgetTester tester) sync* {
  for (final e in find.byType(RichText).evaluate()) {
    final s = (e.widget as RichText).text
        .toPlainText(includePlaceholders: false)
        .replaceAll('\u00A0', ' ')
        .replaceAll('\n', ' ')
        .trim();
    if (s.isNotEmpty) yield s;
  }
}

/// What the screens say about time is right at any hour of any day.
void main() {
  setUpAll(loadFonts);

  test('the reader knows a wrong sentence', () {
    final now = DateTime(2026, 7, 19, 15);
    for (final s in [
      'Lunch at 12:30 pm',
      'Data Structures in -3 min',
      '1 days late',
      '2 classes are on',
      '0 min ago',
      'Banyan 204, until 2:50 pm',
      'null',
    ]) {
      expect(_wrong(s, now), isNotNull, reason: s);
    }
    for (final s in [
      'Dinner at 7:30 pm',
      'Data Structures in 3 min',
      '1 day late',
      '21 days late',
      '10 min ago',
      'Banyan 204, until 3:50 pm',
      'Lunch tomorrow at 12:30 pm',
    ]) {
      expect(_wrong(s, now), isNull, reason: s);
    }
  });

  for (final role in Role.values) {
    testWidgets('${role.name}: every tab tells the truth at any moment', (tester) async {
      usePhone(tester, size: const Size(390, 2600), dpr: 1);
      for (final now in _moments) {
        final t = testCampus(at: now, role: role);
        t.session.calm = true;
        await tester.pumpWidget(
          CampusApp(key: ValueKey(now), campus: t.campus, session: t.session, alive: false),
        );
        await settle(tester, const Duration(milliseconds: 200));
        for (final tab in [...moduleFor(role).tabs, campusTab]) {
          await tester.tap(
            find.descendant(of: find.byType(BloomNavBar), matching: find.text(tab.label)),
          );
          await settle(tester, const Duration(milliseconds: 300));
          for (final line in _lines(tester)) {
            expect(_wrong(line, now), isNull, reason: '“$line” on ${tab.label} at $now');
          }
        }
        await tester.pumpWidget(const SizedBox());
      }
    });
  }
}
