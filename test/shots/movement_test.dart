import 'package:campus/core/core.dart';
import 'package:campus/features/facilities/jobs/job_page.dart';
import 'package:campus/features/facilities/jobs/jobs_page.dart';
import 'package:campus/features/facilities/store/store_page.dart';
import 'package:campus/features/transport/drive/trip_view.dart';
import 'package:campus/features/transport/riders/riders_page.dart';
import 'package:campus/features/transport/walk/walk_page.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shots.dart';
import '../support/stage.dart';

typedef _Phone = ({String name, DateTime at, bool dark, Size size, double scale});

const _r = 'r-lake';

_Phone _at(
  String name,
  int hour,
  int minute, {
  bool dark = false,
  bool small = false,
  double? tall,
}) => (
  name: name,
  at: DateTime(2026, 7, 14, hour, minute),
  dark: dark,
  size: small ? Size(360, tall ?? 690) : Size(390, tall ?? 844),
  scale: small ? 1.3 : 1,
);

Future<({Campus campus, Session session})> _show(
  WidgetTester tester,
  Role role,
  Widget child,
  _Phone p, {
  bool calm = false,
  int? steps,
  void Function(Campus c)? before,
}) async {
  usePhone(tester, size: p.size);
  final t = testCampus(role: role, at: p.at);
  before?.call(t.campus);
  await tester.pumpWidget(
    stage(
      campus: t.campus,
      session: t.session,
      brightness: p.dark ? Brightness.dark : Brightness.light,
      textScale: p.scale,
      calm: calm,
      child: child,
    ),
  );
  await (steps == null ? settle(tester) : _run(tester, steps));
  return t;
}

/// Steps of 20 ms, so that springs and rides look as they do on a phone.
Future<void> _run(WidgetTester tester, int ms) async {
  for (var t = 0; t < ms; t += 20) {
    await tester.pump(const Duration(milliseconds: 20));
  }
}

void _allChecked(Campus c) {
  for (final i in TransitStore.checklist) {
    c.transit.check(_r, i, ok: true);
  }
}

void _driving(Campus c, {int leg = 2, double by = .5, int riders = 7}) {
  _allChecked(c);
  c.transit.start(_r);
  for (final p in c.transit.riders(_r).take(riders)) {
    c.transit.board(_r, p.id, on: true);
  }
  for (var i = 0; i < leg; i++) {
    c.transit.arrive(_r);
  }
  c.transit.roll(_r, by);
}

/// Pictures of the driver's and the technician's pages.
void main() {
  setUpAll(loadFonts);

  group('drive', () {
    for (final p in [
      _at('noon', 12, 0),
      _at('dusk', 18, 20),
      _at('night', 23, 0, dark: true),
      _at('morning', 7, 0),
      _at('small', 12, 0, small: true),
    ]) {
      testWidgets('drive ${p.name}', (tester) async {
        await _show(tester, Role.transport, const TripView(_r), p, before: _driving);
        await shoot(tester, 'drive_${p.name}', dpr: 1.5);
      });
    }
    testWidgets('drive parked', (tester) async {
      await _show(tester, Role.transport, const TripView(_r), _at('p', 10, 20, tall: 1400));
      await shoot(tester, 'drive_parked', dpr: 1.5);
    });
    testWidgets('drive ready', (tester) async {
      final t = await _show(
        tester,
        Role.transport,
        const TripView(_r),
        _at('p', 16, 20),
        before: _allChecked,
      );
      await shoot(tester, 'drive_ready', dpr: 1.5);
      t.campus.transit.start(_r);
      await _run(tester, 6000);
      t.campus.transit.roll(_r, 1);
      await _run(tester, 1800);
      await shoot(tester, 'drive_pulling_in', dpr: 1.5);
      await _run(tester, 3000);
      t.campus.transit.arrive(_r);
      await _run(tester, 900);
      await shoot(tester, 'drive_stop', dpr: 1.5);
    });
  });

  group('riders', () {
    void some(Campus c) => _driving(c, riders: 3);
    for (final p in [
      _at('noon', 12, 0),
      _at('night', 23, 0, dark: true),
      _at('small', 7, 0, small: true),
    ]) {
      testWidgets('riders ${p.name}', (tester) async {
        final t = await _show(tester, Role.transport, const RidersPage(), p, before: some);
        await shoot(tester, 'riders_${p.name}', dpr: 1.5);
        if (p.name != 'noon') return;
        final waiting = t.campus.transit.riders(_r).last;
        await tester.tap(find.text(waiting.first));
        await _run(tester, 380);
        await shoot(tester, 'riders_hop', dpr: 1.5);
      });
    }
  });

  group('bus', () {
    for (final p in [
      _at('noon', 12, 0),
      _at('night', 23, 0, dark: true),
      _at('small', 7, 0, small: true),
    ]) {
      testWidgets('bus ${p.name}', (tester) async {
        await _show(tester, Role.transport, const WalkPage(), p);
        await shoot(tester, 'bus_${p.name}', dpr: 1.5);
        if (p.name != 'noon') return;
        for (var i = 0; i < 3; i++) {
          await tester.tap(find.text('Fine'));
          await settle(tester, const Duration(milliseconds: 1600));
        }
        await shoot(tester, 'bus_front', dpr: 1.5);
        await tester.tap(find.text('Fine'));
        await _run(tester, 340);
        await shoot(tester, 'bus_between', dpr: 1.5);
        await settle(tester);
        await shoot(tester, 'bus_driver', dpr: 1.5);
        await tester.tap(find.text('Something is wrong'));
        await settle(tester, const Duration(milliseconds: 700));
        await tester.tap(find.text('The pedal is soft'));
        await settle(tester, const Duration(seconds: 1));
        await shoot(tester, 'bus_wrong', dpr: 1.5);
        await tester.drag(find.byType(CustomScrollView), const Offset(-240, 0));
        await settle(tester, const Duration(seconds: 1));
        await shoot(tester, 'bus_back', dpr: 1.5);
      });
    }
    testWidgets('bus done', (tester) async {
      await _show(
        tester,
        Role.transport,
        const WalkPage(),
        _at('tall', 16, 20, tall: 1100),
        before: _allChecked,
      );
      await shoot(tester, 'bus_done', dpr: 1.5);
    });
  });

  group('plan', () {
    for (final p in [
      _at('noon', 12, 0),
      _at('night', 23, 0, dark: true),
      _at('small', 7, 0, small: true),
    ]) {
      testWidgets('plan ${p.name}', (tester) async {
        final t = await _show(
          tester,
          Role.facilities,
          const JobsPage(),
          p,
          steps: p.name == 'noon' ? 1100 : null,
        );
        if (p.name == 'noon') {
          await shoot(tester, 'plan_drawing', dpr: 1.5);
          await settle(tester);
        }
        await settle(tester);
        await shoot(tester, 'plan_${p.name}', dpr: 1.5);
        await tester.tap(
          find.bySemanticsLabel(RegExp('^${t.campus.jobs.byId('jb-1').title}, Kaveri 304')).first,
        );
        await _run(tester, 1600);
        await shoot(tester, 'plan_${p.name}_near', dpr: 1.5);
      });
    }
  });

  group('job', () {
    for (final p in [
      _at('noon', 12, 0, tall: 1300),
      _at('night', 23, 0, dark: true),
      _at('small', 7, 0, small: true),
    ]) {
      testWidgets('job ${p.name}', (tester) async {
        await _show(tester, Role.facilities, const JobPage('jb-5'), p);
        await shoot(tester, 'job_${p.name}', dpr: 1.5);
        if (p.name != 'noon') return;
        await tester.tap(find.text('Done'));
        await _run(tester, 900);
        await shoot(tester, 'job_turning', dpr: 1.5);
        await settle(tester);
        await shoot(tester, 'job_done', dpr: 1.5);
      });
    }
    for (final id in ['jb-1', 'jb-3', 'jb-4', 'jb-8']) {
      testWidgets('job $id', (tester) async {
        await _show(tester, Role.facilities, JobPage(id), _at('noon', 12, 0));
        await shoot(tester, 'job_$id', dpr: 1.5);
      });
    }
  });

  group('store', () {
    for (final p in [
      _at('noon', 12, 0, tall: 1300),
      _at('night', 23, 0, dark: true),
      _at('small', 7, 0, small: true),
    ]) {
      testWidgets('store ${p.name}', (tester) async {
        await _show(tester, Role.facilities, const StorePage(), p);
        await shoot(tester, 'store_${p.name}', dpr: 1.5);
        await tester.tap(find.bySemanticsLabel(RegExp('^Tap washer')).first);
        await _run(tester, 160);
        if (p.name == 'noon') await shoot(tester, 'store_pulling', dpr: 1.5);
        await settle(tester);
        await shoot(tester, 'store_${p.name}_open', dpr: 1.5);
      });
    }
  });

  group('more', () {
    testWidgets('more other route', (tester) async {
      await _show(tester, Role.transport, const TripView('r-town'), _at('noon', 12, 0));
      await shoot(tester, 'more_other', dpr: 1.5);
    });
    testWidgets('more end of the run', (tester) async {
      await _show(
        tester,
        Role.transport,
        const TripView(_r),
        _at('dusk', 18, 20, dark: true),
        before: (c) {
          _driving(c, leg: 4);
          c.transit
            ..reportDelay(_r, 10, 'Traffic')
            ..arrive(_r);
        },
      );
      await shoot(tester, 'more_end', dpr: 1.5);
    });
    testWidgets('more late', (tester) async {
      await _show(
        tester,
        Role.transport,
        const TripView(_r),
        _at('noon', 12, 0),
        before: (c) {
          _driving(c);
          c.transit.reportDelay(_r, 10, 'Traffic');
        },
      );
      await shoot(tester, 'more_late', dpr: 1.5);
      await tester.tap(find.text('Running late'));
      await settle(tester);
      await shoot(tester, 'more_sheet', dpr: 1.5);
    });
    testWidgets('more calm', (tester) async {
      await _show(
        tester,
        Role.facilities,
        const JobsPage(),
        _at('noon', 12, 0),
        calm: true,
        before: (c) {
          for (final j in c.jobs.openJobs) {
            c.jobs
              ..take(j.id, Cast.fixer)
              ..finish(j.id);
          }
        },
      );
      await shoot(tester, 'more_calm', dpr: 1.5);
    });
    testWidgets('more nobody', (tester) async {
      await _show(tester, Role.transport, const RidersPage(), _at('dusk', 18, 20));
      await shoot(tester, 'more_nobody', dpr: 1.5);
    });
    testWidgets('more rain', (tester) async {
      await _show(tester, Role.transport, const TripView(_r), _at('noon', 14, 0), before: _driving);
      // One shower: the cloud comes, it rains, and it moves on.
      await tester.pump(const Duration(seconds: 47));
      for (final (i, ms) in const [5200, 7000, 20000].indexed) {
        await _run(tester, ms);
        await shoot(tester, 'more_rain_$i', dpr: 1.5);
      }
    });
  });
}
