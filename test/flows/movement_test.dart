import 'dart:math' as math;

import 'package:campus/core/core.dart';
import 'package:campus/features/facilities/jobs/bolt.dart';
import 'package:campus/features/facilities/jobs/job_page.dart';
import 'package:campus/features/facilities/jobs/jobs_page.dart';
import 'package:campus/features/facilities/jobs/order.dart';
import 'package:campus/features/facilities/plan/buildings.dart';
import 'package:campus/features/facilities/plan/walks.dart';
import 'package:campus/features/facilities/store/store_page.dart';
import 'package:campus/features/transport/drive/dash.dart';
import 'package:campus/features/transport/drive/trip_view.dart';
import 'package:campus/features/transport/drive/weather.dart';
import 'package:campus/features/transport/riders/riders_page.dart';
import 'package:campus/features/transport/walk/checks.dart';
import 'package:campus/features/transport/walk/walk_page.dart';

import '../support/shots.dart';
import '../support/stage.dart';
import '../support/tests.dart';

const _r = 'r-lake';

Future<Campus> _open(
  WidgetTester tester,
  Role role,
  Widget child, {
  bool calm = false,
  Size size = const Size(390, 1400),
  double scale = 1,
  void Function(Campus c)? before,
  List<AppLink>? links,
}) async {
  usePhone(tester, size: size);
  final t = testCampus(role: role);
  before?.call(t.campus);
  await tester.pumpWidget(
    stage(
      campus: t.campus,
      session: t.session,
      calm: calm,
      textScale: scale,
      onLink: (_, l) => links?.add(l),
      child: child,
    ),
  );
  await settle(tester, const Duration(seconds: 4));
  return t.campus;
}

void _checked(Campus c) {
  for (final i in TransitStore.checklist) {
    c.transit.check(_r, i, ok: true);
  }
}

/// A tap as people do it: the finger stays for a moment. Rows and buttons then
/// both begin to give way, and the button has to win.
Future<void> _thumb(WidgetTester tester, Finder at) async {
  final finger = await tester.startGesture(tester.getCenter(at));
  for (var i = 0; i < 9; i++) {
    await tester.pump(const Duration(milliseconds: 17));
  }
  await finger.up();
  await settle(tester);
}

/// Moves a finger clockwise around [middle] by [turns], or the other way when
/// it is negative.
Future<void> _circle(
  WidgetTester tester,
  Offset middle,
  double radius,
  double turns, {
  double from = 0,
}) async {
  final finger = await tester.startGesture(middle + Offset.fromDirection(from, radius));
  final steps = (turns.abs() * 36).round();
  for (var i = 1; i <= steps; i++) {
    await finger.moveTo(
      middle + Offset.fromDirection(from + turns.sign * i * math.pi / 18, radius),
    );
    await tester.pump(const Duration(milliseconds: 12));
  }
  await finger.up();
  await settle(tester);
}

/// The driver, the technician and the ways across the campus.
void main() {
  setUpAll(loadFonts);

  group('transport', () {
    testWidgets('walks round the bus and ticks everything', (tester) async {
      final c = await _open(tester, Role.transport, const WalkPage());
      expect(
        Check.all.map((c) => c.name).toSet(),
        TransitStore.checklist.toSet(),
        reason: 'every item has a place on the bus',
      );
      for (var i = 0; i < TransitStore.checklist.length; i++) {
        expect(c.transit.checksDone(_r), isFalse);
        await tester.tap(find.text('Fine'));
        await settle(tester);
      }
      expect(c.transit.checksDone(_r), isTrue);
      expect(find.text('Fit to drive'), findsWidgets);
    });

    testWidgets('a fault raises a repair and holds the bus back', (tester) async {
      final c = await _open(tester, Role.transport, const WalkPage());
      final before = c.jobs.all.length;
      await tester.tap(find.text('Something is wrong'));
      await settle(tester);
      await tester.tap(find.text('Sticks half way'));
      await settle(tester);
      final job = c.jobs.all.first;
      expect(c.jobs.all.length, before + 1);
      expect(job.title, 'Door sticks half way');
      expect((job.placeId, job.raisedBy, job.urgent), ('bus', Cast.driver, true));
      expect(c.transit.trip(_r).checks['Doors'], isFalse);
      expect(c.transit.checksDone(_r), isFalse);
      // Once the door is repaired, the driver has to check it again.
      c.transit.start(_r);
      expect(c.transit.trip(_r).status, TripStatus.parked, reason: 'not with a broken door');
      c.jobs
        ..assign(job.id, Cast.fixer)
        ..start(job.id)
        ..finish(job.id);
      await settle(tester);
      expect(find.text('Try it'), findsOneWidget);
      c.jobs.confirm(job.id, 5);
      await settle(tester);
      expect(c.transit.trip(_r).checks['Doors'], isTrue);
      expect(find.text('First-aid box'), findsOneWidget, reason: 'the walk goes on by itself');
    });

    testWidgets('the key turns only after the walk round', (tester) async {
      final c = await _open(tester, Role.transport, const TripView(_r));
      final dash = find.byType(Dash);
      await _circle(tester, tester.getCenter(dash), 34, .5, from: math.pi);
      expect(c.transit.trip(_r).status, TripStatus.parked);
      _checked(c);
      await settle(tester);
      final middle = tester.getCenter(dash) + const Offset(0, 14);
      final finger = await tester.startGesture(middle + const Offset(-40, 0));
      for (var i = 1; i <= 16; i++) {
        await finger.moveTo(middle + Offset.fromDirection(math.pi + i * math.pi / 18, 40));
        await tester.pump(const Duration(milliseconds: 16));
      }
      // Held against the spring until the engine catches.
      await settle(tester, const Duration(milliseconds: 500));
      expect(c.transit.trip(_r).status, TripStatus.parked);
      await settle(tester, const Duration(milliseconds: 700));
      await finger.up();
      await settle(tester);
      expect(c.transit.trip(_r).status, TripStatus.running);
    });

    testWidgets('the plain button turns the key too', (tester) async {
      final c = await _open(tester, Role.transport, const TripView(_r), before: _checked);
      await tester.tap(find.text('Turn the key for me'));
      await settle(tester, const Duration(seconds: 4));
      expect(c.transit.trip(_r).status, TripStatus.running);
    });

    testWidgets('a whole run, late, to the end', (tester) async {
      final c = await _open(
        tester,
        Role.transport,
        const TripView(_r),
        before: (c) {
          _checked(c);
          c.transit.start(_r);
        },
      );
      await tester.tap(find.text('Running late'));
      await settle(tester);
      await tester.tap(find.text('10'));
      await settle(tester, const Duration(milliseconds: 400));
      await tester.tap(find.text('Cattle on the road'));
      await settle(tester);
      expect(c.transit.trip(_r).delay, 10);
      await tester.tap(find.text('Running late'));
      await settle(tester);
      await tester.tap(find.text('We have caught up'));
      await settle(tester);
      expect(c.transit.trip(_r).delay, 0);
      while (c.transit.trip(_r).status == TripStatus.running) {
        final leg = c.transit.trip(_r).leg;
        await tester.tap(find.textContaining('We are at'));
        await settle(tester, const Duration(seconds: 6));
        expect(c.transit.trip(_r).leg, greaterThan(leg));
      }
      await tester.tap(find.text('Park the bus'));
      await settle(tester);
      expect(c.transit.trip(_r).status, TripStatus.parked);
      expect(c.transit.checksDone(_r), isFalse);
      // The page speaks of the next run only once the bus is back in its bay.
      expect(find.text('Back to the bay'), findsWidgets);
      expect(find.text('Nobody rode along'), findsOneWidget);
      expect(find.text('Walk round the bus'), findsNothing);
      for (var i = 0; i < 300 && find.text('Walk round the bus').evaluate().isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 33));
      }
      await settle(tester);
      expect(find.text('Back to the bay'), findsNothing);
      expect(find.text('Walk round the bus'), findsOneWidget);
    }, moves: true);

    testWidgets('whoever parks a bus without having seen the last stop is told nothing false', (
      tester,
    ) async {
      final c = await _open(
        tester,
        Role.transport,
        const TripView(_r),
        before: (c) {
          _checked(c);
          c.transit.board(_r, c.transit.riders(_r).first.id, on: true);
          c.transit.start(_r);
          while (c.transit.trip(_r).status == TripStatus.running) {
            c.transit.arrive(_r);
          }
        },
      );
      await tester.tap(find.text('Park the bus'));
      await settle(tester);
      expect(c.transit.trip(_r).status, TripStatus.parked);
      expect(find.text('Everyone is off'), findsOneWidget);
      expect(find.text('Nobody rode along'), findsNothing);
    }, moves: true);

    testWidgets('without motion the bus is back at once', (tester) async {
      final c = await _open(
        tester,
        Role.transport,
        const TripView(_r),
        calm: true,
        before: (c) {
          _checked(c);
          c.transit.start(_r);
          while (c.transit.trip(_r).status == TripStatus.running) {
            c.transit.arrive(_r);
          }
        },
      );
      await tester.tap(find.text('Park the bus'));
      await settle(tester);
      expect(c.transit.trip(_r).status, TripStatus.parked);
      expect(find.text('Walk round the bus'), findsOneWidget);
    });

    testWidgets('the riders at the Bus Bay get on, or are left behind', (tester) async {
      final c = await _open(tester, Role.transport, const TripView(_r), before: _checked);
      final riders = c.transit.riders(_r);
      String waits(Person p) => '${p.name} waits. Let them on';
      expect(find.bySemanticsLabel(waits(riders[2])), findsNothing);
      await tester.tap(find.bySemanticsLabel(waits(riders[1])));
      await tester.pump(const Duration(milliseconds: 100));
      expect(c.transit.trip(_r).onBoard, {riders[1].id});
      expect(
        find.bySemanticsLabel('${riders[1].name} gets on'),
        findsOneWidget,
        reason: 'on the way to the door',
      );
      await settle(tester, const Duration(seconds: 3));
      expect(find.bySemanticsLabel('${riders[1].name} gets on'), findsNothing);
      expect(
        find.bySemanticsLabel(waits(riders[2])),
        findsOneWidget,
        reason: 'the next one has come up',
      );
      await tester.tap(find.text('Turn the key for me'));
      for (var i = 0; i < 60 && c.transit.trip(_r).status == TripStatus.parked; i++) {
        await settle(tester, const Duration(milliseconds: 100));
      }
      await settle(tester);
      expect(find.bySemanticsLabel(waits(riders[0])), findsOneWidget);
      await settle(tester, const Duration(seconds: 30));
      expect(
        find.bySemanticsLabel(waits(riders[0])),
        findsNothing,
        reason: 'the Bus Bay is far behind',
      );
    }, moves: true);

    testWidgets('nobody waits at the Bus Bay the evening before', (tester) async {
      await _open(tester, Role.transport, const TripView(_r), before: (c) => c.clock.jumpTo(23));
      expect(find.bySemanticsLabel(RegExp('waits. Let them on')), findsNothing);
      expect(find.text('Next run at 7:30 tomorrow'), findsWidgets);
    });

    testWidgets('rain that was reported is seen', (tester) async {
      final c = await _open(
        tester,
        Role.transport,
        const TripView(_r),
        before: (c) => c.transit.start(_r),
      );
      expect(find.bySemanticsLabel(RegExp('in the rain')), findsNothing);
      c.transit.reportDelay(_r, 10, 'Rain, driving slowly');
      await settle(tester);
      expect(find.bySemanticsLabel('GU 07 on the way to Banyan Gate, in the rain'), findsOneWidget);
    });

    test('a shower brings its clouds and takes them away', () {
      final w = Weather()..step(20, wet: false, showers: true, still: false);
      expect(w.rain, 0);
      var wettest = 0.0;
      for (var t = 20.0; t < 130; t += .1) {
        w.step(t, wet: false, showers: true, still: false);
        expect(w.rain == 0 || w.cover > .6, isTrue, reason: 'no rain from a clear sky, at $t');
        wettest = math.max(wettest, w.rain);
      }
      expect(wettest, closeTo(1, .001));
      expect((w.rain, w.cover), (0, 0));
      for (var t = 130.0; t < 160; t += .1) {
        w.step(t, wet: true, showers: false, still: false);
      }
      expect(w.rain, closeTo(1, .001), reason: 'as long as the driver says so');
      expect(
        (Weather()..step(11, wet: true, showers: false, still: true)).rain,
        closeTo(1, .001),
        reason: 'a still picture does not wait',
      );
    });

    testWidgets('riders hop on and off', (tester) async {
      final c = await _open(tester, Role.transport, const RidersPage());
      final riders = c.transit.riders(_r);
      await tester.tap(find.text(riders.first.first));
      await settle(tester);
      expect(c.transit.trip(_r).onBoard, contains(riders.first.id));
      await tester.tap(find.text(riders.first.first));
      await settle(tester);
      expect(c.transit.trip(_r).onBoard, isEmpty);
      await tester.tap(find.text('Everyone is here'));
      await settle(tester, const Duration(seconds: 4));
      expect(c.transit.trip(_r).onBoard.length, riders.length);
      expect(find.text('All ${riders.length} are on'), findsWidgets);
    });

    testWidgets('the pump runs while it is held', (tester) async {
      final c = await _open(tester, Role.transport, const WalkPage());
      final before = c.transit.fuel[_r]!;
      final hold = await tester.startGesture(tester.getCenter(find.text('Hold to fill up')));
      await tester.pump(const Duration(milliseconds: 16));
      for (var i = 0; i < 60; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      await hold.up();
      await settle(tester);
      final now = c.transit.fuel[_r]!;
      expect(now, greaterThan(before + 5));
      expect(now, lessThan(before + 30));
    });
  });

  group('facilities', () {
    testWidgets('takes a free job from the plan', (tester) async {
      final links = <AppLink>[];
      final c = await _open(tester, Role.facilities, const JobsPage(), links: links);
      await tester.tap(find.bySemanticsLabel(RegExp('^Leaking tap, Kaveri 304')).first);
      await settle(tester);
      await tester.tap(find.text('Take it').first);
      await settle(tester);
      expect(c.jobs.byId('jb-1').assigneeId, Cast.fixer);
      await tester.tap(find.text('Open the card'));
      await settle(tester);
      expect(links.last.id, 'jb-1');
    });

    testWidgets('takes a free job from the list, and the plan shows it', (tester) async {
      final links = <AppLink>[];
      final c = await _open(tester, Role.facilities, const JobsPage(), links: links);
      await tester.drag(find.text('Yours, in this order'), const Offset(0, -320));
      await settle(tester);
      await _thumb(tester, find.widgetWithText(CampusButton, 'Take it').hitTestable().last);
      expect(c.jobs.byId('jb-1').assigneeId, Cast.fixer);
      expect(links, isEmpty, reason: 'the card stays shut');
      expect(find.text('Open the card').hitTestable(), findsOneWidget);
    });

    testWidgets('a thumb on a button in a row does not open the row', (tester) async {
      final links = <AppLink>[];
      await _open(tester, Role.facilities, const JobPage('jb-3'), links: links);
      await _thumb(tester, find.byIcon(Icons.edit_rounded));
      await _thumb(tester, find.byIcon(Icons.call_rounded));
      await _open(tester, Role.transport, const TripView('r-town'), links: links);
      await _thumb(tester, find.byIcon(Icons.call_rounded));
      expect([for (final l in links) l.kind], [LinkKind.write, LinkKind.call, LinkKind.call]);
    });

    testWidgets('starts, notes the parts, turns the bolt', (tester) async {
      final c = await _open(tester, Role.facilities, const JobPage('jb-3'));
      final stock = c.jobs.parts['Fan capacitor']!;
      await tester.tap(find.text('Start'));
      await settle(tester);
      expect(c.jobs.byId('jb-3').status, JobStatus.started);
      final row = find.ancestor(of: find.text('Fan capacitor'), matching: find.byType(CampusRow));
      await tester.tap(find.descendant(of: row, matching: find.byIcon(Icons.add_rounded)));
      await settle(tester, const Duration(milliseconds: 500));
      await tester.tap(find.text('New capacitor.'));
      await settle(tester, const Duration(milliseconds: 500));
      final bolt = tester.getCenter(find.byType(Bolt));
      // Turned the wrong way, the bolt only clicks.
      await _circle(tester, bolt, 60, -2);
      expect(c.jobs.byId('jb-3').status, JobStatus.started);
      await _circle(tester, bolt, 60, 1);
      expect(c.jobs.byId('jb-3').status, JobStatus.started);
      await _circle(tester, bolt, 60, 4);
      final job = c.jobs.byId('jb-3');
      expect(job.status, JobStatus.done);
      expect(job.fixed, 'New capacitor. Used 1 fan capacitor.');
      expect(c.jobs.parts['Fan capacitor'], stock - 1);
      expect(find.byType(Handoff), findsOneWidget);
    });

    testWidgets('a drawer knows where its parts went', (tester) async {
      final links = <AppLink>[];
      final campus = await _open(
        tester,
        Role.facilities,
        const StorePage(),
        links: links,
        before: (c) {
          c.jobs
            ..take('jb-1', Cast.fixer)
            ..finish(
              'jb-1',
              note: 'New washer.',
              used: {'Tap washer': 2, 'Bolts, box': 1, 'Door hinge': 0},
            )
            ..finish('jb-4', note: 'Thermostat reset.');
        },
      );
      expect(campus.jobs.byId('jb-1').fixed, 'New washer. Used 2 tap washers and 1 box of bolts.');
      expect(campus.jobs.byId('jb-4').fixed, 'Thermostat reset.');
      await tester.tap(find.bySemanticsLabel(RegExp('^Tap washer')).first);
      await settle(tester);
      expect(find.text('2 for Kaveri 304'), findsOneWidget);
      await tester.tap(find.text('2 for Kaveri 304'));
      expect(links.single, const AppLink(LinkKind.job, 'jb-1'));
      await tester.tap(find.text('Shut it'));
      await settle(tester);
      await tester.tap(find.bySemanticsLabel(RegExp('^Door hinge')).first);
      await settle(tester);
      expect(find.text('Where they went'), findsNothing);
    });

    for (final (size, scale) in [(const Size(390, 760), 1.0), (const Size(360, 560), 1.3)]) {
      testWidgets(
        'an open drawer can be reached and shut at ${size.width.round()} by ${size.height.round()}',
        (tester) async {
          final c = await _open(
            tester,
            Role.facilities,
            const StorePage(),
            size: size,
            scale: scale,
          );
          final had = c.jobs.parts['Door hinge']!;
          await tester.tap(find.bySemanticsLabel(RegExp('^Door hinge')).first);
          await settle(tester, const Duration(seconds: 2));
          await tester.tap(find.text('Put in 10').hitTestable());
          await settle(tester);
          expect(c.jobs.parts['Door hinge'], had + 10);
          await tester.tap(find.text('Shut it').hitTestable());
          await settle(tester, const Duration(seconds: 2));
          expect(find.text('Shut it'), findsNothing);
          expect(
            tester.state<ScrollableState>(find.byType(Scrollable).first).position.pixels,
            0,
            reason: 'back up at the cabinet',
          );
        },
      );
    }

    for (final calm in [false, true]) {
      testWidgets('the plain button does the same${calm ? ' without motion' : ''}', (tester) async {
        final c = await _open(tester, Role.facilities, const JobPage('jb-5'), calm: calm);
        await tester.tap(find.text('Done'));
        await settle(tester, const Duration(seconds: 3));
        expect(c.jobs.byId('jb-5').status, JobStatus.done);
        // Sent back, it can be done again.
        c.jobs
          ..reopen('jb-5')
          ..start('jb-5');
        await settle(tester);
        await tester.tap(find.text('Done'));
        await settle(tester, const Duration(seconds: 3));
        expect(c.jobs.byId('jb-5').status, JobStatus.done);
      });
    }

    testWidgets('pulls a drawer out, takes one, pushes it back', (tester) async {
      final c = await _open(tester, Role.facilities, const StorePage());
      final front = tester.getCenter(find.bySemanticsLabel(RegExp('^Door hinge')).first);
      await tester.dragFrom(front, const Offset(0, 190));
      await settle(tester);
      expect(find.text('Shut it'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.remove_rounded));
      await settle(tester);
      expect(c.jobs.parts['Door hinge'], 15);
      await tester.tap(find.text('Put in 10'));
      await settle(tester);
      expect(c.jobs.parts['Door hinge'], 25);
      await tester.tap(find.text('Shut it'));
      await settle(tester);
      expect(find.text('Shut it'), findsNothing);
    });

    test('jobs come in a sensible order', () {
      final c = testCampus(role: Role.facilities).campus;
      expect(
        [
          for (final j in inOrder(
            c.jobs.assignedTo(Cast.fixer).where((j) => j.open),
            University.place('admin'),
          ))
            j.id,
        ],
        ['jb-5', 'jb-4', 'jb-3'],
      );
      expect(whereabouts(c.jobs, Cast.fixer, c.clock.now).id, 'library');
    });

    test('the order of the jobs does not depend on how they come in', () {
      final from = University.place('admin');
      double far(Place p) => (Offset(p.x, p.y) - Offset(from.x, from.y)).distance;
      final places = [...University.places]..sort((a, b) => far(a).compareTo(far(b)));
      final noon = DateTime(2026, 7, 14, 12);
      Job job(String id, Place at, int minutes) => Job(
        id: id,
        kind: JobKind.other,
        title: id,
        detail: '',
        place: at.name,
        placeId: at.id,
        raisedBy: Cast.warden,
        raisedAt: noon.add(Duration(minutes: minutes)),
      );
      // Each was reported within an hour of the one before, but the last more
      // than an hour after the first.
      final a = job('far', places.last, 0),
          b = job('middle', places[places.length ~/ 2], 40),
          c = job('near', places[1], 80);
      for (final jobs in [
        [a, b, c], [a, c, b], [b, a, c], [b, c, a], [c, a, b], [c, b, a], //
      ]) {
        expect([for (final j in inOrder(jobs, from)) j.id], ['middle', 'far', 'near']);
      }
    });

    test('every building has a plan and a way to every other', () {
      final walks = Walks(const Size(350, 236));
      for (final a in University.places) {
        expect(Building.of(a).size.isEmpty, isFalse);
        for (final b in University.places) {
          if (a == b) continue;
          final way = walks.between(a, b).computeMetrics().single;
          expect((way.getTangentForOffset(0)!.position - walks.at(a)).distance, lessThan(1));
          expect(
            (way.getTangentForOffset(way.length)!.position - walks.at(b)).distance,
            lessThan(1),
          );
          // The way never goes round more than half of the campus.
          expect(way.length, lessThan(620), reason: '${a.id} to ${b.id}');
        }
      }
      expect(Building.of(University.place('kaveri')).room('Kaveri 206'), isNotNull);
      expect(Building.of(University.place('kaveri')).room('Kaveri 3rd floor'), isNull);
    });
  });
}
