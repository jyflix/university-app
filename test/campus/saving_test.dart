import 'dart:convert';

import 'package:campus/core/core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

import '../support/everything.dart';

const _campus = 'campus.v2', _session = 'session.v1';

/// A phone whose storage does not work.
class _BrokenPhone extends SharedPreferencesStorePlatform {
  @override
  Future<bool> clear() => throw PlatformException(code: 'full');
  @override
  Future<Map<String, Object>> getAll() => throw PlatformException(code: 'full');
  @override
  Future<bool> remove(String key) => throw PlatformException(code: 'full');
  @override
  Future<bool> setValue(String valueType, String key, Object value) =>
      throw PlatformException(code: 'full');
}

/// What the app writes to the phone, and how it opens again: later the same
/// day, on another day, and when the storage is broken.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  var at = DateTime(2026, 7, 14, 10, 20);
  final print = debugPrint;
  setUp(() {
    at = DateTime(2026, 7, 14, 10, 20);
    SharedPreferences.setMockInitialValues({});
    // Reading and writing both print what went wrong. This keeps it out of the
    // test output.
    debugPrint = (_, {wrapWidth}) {};
  });
  tearDown(() => debugPrint = print);

  Campus make({bool persist = false}) {
    final c = Campus(
      clock: CampusClock(source: () => at),
      persist: persist,
    );
    addTearDown(c.dispose);
    return c;
  }

  test('whatever has happened, a campus opens as it was put away', () {
    for (var seed = 0; seed < 12; seed++) {
      at = DateTime(2026, 7, 14 + seed % 6, seed * 2, 20);
      final was = make()..reset();
      final anything = Everything(was, seed);
      for (var i = 0; i < 300; i++) {
        anything.any();
        if (i % 10 == 0 && at.hour < 23) at = at.add(const Duration(minutes: 1));
        if (i == 150) was.clock.jumpTo(13);
      }
      final saved = was.encode();
      final opened = make();
      expect(opened.decode(saved), isTrue, reason: 'seed $seed');
      expect(opened.encode(), saved, reason: 'seed $seed');
      expect(opened.clock.now, was.clock.now);
    }
  });

  group('opening', () {
    Future<Campus> open(Object? saved) async {
      SharedPreferences.setMockInitialValues({_campus: ?saved});
      final c = make(persist: true);
      await c.open();
      return c;
    }

    String fresh() => (make()..reset()).encode();

    test('a day that cannot be read is a fresh one', () async {
      final good = jsonDecode(fresh()) as Json;
      Json without(String key) => {...good}..remove(key);
      for (final (what, bad) in [
        ('nothing', ''),
        ('no text', 42),
        ('half of it', fresh().substring(0, 9000)),
        ('something else', '[1, 2]'),
        for (final key in good.keys)
          if (key != 'shift') ('without $key', jsonEncode(without(key))),
        for (final key in good.keys)
          if (key != 'shift') ('$key is something else', jsonEncode({...good, key: 'x'})),
        ('a pass without a date', fresh().replaceFirst('"l":', '"nothing":')),
      ]) {
        final c = await open(bad);
        expect(c.encode(), fresh(), reason: what);
      }
    });

    test('yesterday is put away, today is not', () async {
      final before = make()..reset();
      before.canteen.place(Cast.student, {'chai': 1});
      final saved = before.encode();

      SharedPreferences.setMockInitialValues({_campus: saved});
      final same = make(persist: true);
      expect(await same.open(), isFalse);
      expect(same.canteen.of(Cast.student), hasLength(before.canteen.of(Cast.student).length));

      at = at.add(const Duration(days: 1));
      SharedPreferences.setMockInitialValues({_campus: saved});
      final next = make(persist: true);
      expect(await next.open(), isTrue);
      expect(next.canteen.of(Cast.student).length, before.canteen.of(Cast.student).length - 1);
      expect(next.over, isFalse);
    });

    test('the very first day puts nothing away', () async {
      expect(await make(persist: true).open(), isFalse);
    });

    test('the campus keeps the hour it was turned to, for that day', () async {
      final evening = make()..reset();
      evening.clock.jumpTo(21);
      final saved = evening.encode();

      at = at.add(const Duration(minutes: 5));
      final back = await open(saved);
      expect(back.clock.now, DateTime(2026, 7, 14, 21, 5));

      at = at.add(const Duration(days: 1));
      expect((await open(saved)).clock.followsDevice, isTrue);
    });
  });

  group('writing', () {
    test('happens only when something has changed', () async {
      final c = make(persist: true)..reset();
      await c.saveNow();
      final prefs = await SharedPreferences.getInstance();
      final first = prefs.getString(_campus);
      expect(first, isNotNull);

      await prefs.remove(_campus);
      await c.saveNow();
      expect(prefs.getString(_campus), isNull);

      c.canteen.setStock('chai', 3);
      await c.saveNow();
      expect(prefs.getString(_campus), isNot(first));
    });

    test('on a phone that cannot is no reason to stop', () async {
      SharedPreferences.setMockInitialValues({});
      SharedPreferencesStorePlatform.instance = _BrokenPhone();
      final c = make(persist: true);
      expect(await c.open(), isFalse);
      expect(c.people.students, isNotEmpty);
      c.canteen.setStock('chai', 3);
      await c.saveNow();
      final s = Session(c);
      await s.open();
      s.enter(Role.student);
      await pumpEventQueue();
      expect(s.role, Role.student);
    });
  });

  group('the session', () {
    Future<Session> open(Object? saved) async {
      SharedPreferences.setMockInitialValues({_session: ?saved});
      final s = Session(make()..reset());
      await s.open();
      return s;
    }

    test('lasts longer than the day', () async {
      final s = await open(null);
      s
        ..enter(Role.warden)
        ..look = ThemeMode.dark
        ..calm = true
        ..haptics = false
        ..live = false
        ..meet();
      await pumpEventQueue();
      final saved = (await SharedPreferences.getInstance()).getString(_session);
      at = at.add(const Duration(days: 40));
      final next = await open(saved);
      expect(
        (next.role, next.last, next.look, next.calm, next.haptics, next.live, next.met),
        (Role.warden, Role.warden, ThemeMode.dark, true, false, false, true),
      );
    });

    test('from an older app keeps what it knows', () async {
      final s = await open('{"role":"teacher","welcomed":true}');
      expect(
        (s.role, s.last, s.look, s.calm, s.haptics, s.live),
        (Role.teacher, Role.teacher, ThemeMode.system, false, true, true),
      );
    });

    test('that is damaged starts with nobody signed in', () async {
      for (final bad in ['', 7, '{', '[]', '{"role":5,"calm":"yes"}', '{"role":"juggler"}']) {
        final s = await open(bad);
        expect((s.role, s.calm, s.live), (null, false, true), reason: '$bad');
      }
    });
  });
}
