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
import 'package:campus/features/transport/riders/riders_page.dart';
import 'package:campus/features/transport/walk/checks.dart';
import 'package:campus/features/transport/walk/walk_page.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shots.dart';
import '../support/stage.dart';

const _r = 'r-lake';

Future<Campus> _open(WidgetTester tester, Role role, Widget child, {bool calm = false, void Function(Campus c)? before, List<AppLink>? links}) async {
  usePhone(tester, size: const Size(390, 1400));
  final t = testCampus(role: role);
  before?.call(t.campus);
  await tester.pumpWidget(stage(campus: t.campus, session: t.session, calm: calm, onLink: (_, l) => links?.add(l), child: child));
  await settle(tester, const Duration(seconds: 4));
  return t.campus;
}

void _checked(Campus c) {
  for (final i in TransitStore.checklist) {
    c.transit.check(_r, i, ok: true);
  }
}

/// Moves a finger clockwise around [middle] by [turns].
Future<void> _circle(WidgetTester tester, Offset middle, double radius, double turns, {double from = 0}) async {
  final finger = await tester.startGesture(middle + Offset.fromDirection(from, radius));
  final steps = (turns.abs() * 36).round();
  for (var i = 1; i <= steps; i++) {
    await finger.moveTo(middle + Offset.fromDirection(from + turns.sign * i * math.pi / 18, radius));
    await tester.pump(const Duration(milliseconds: 12));
  }
  await finger.up();
  await settle(tester);
}

void main() {
  setUpAll(loadFonts);

  group('transport', () {
    testWidgets('walks round the bus and ticks everything', (tester) async {
      final c = await _open(tester, Role.transport, const WalkPage());
      expect(Check.all.map((c) => c.name).toSet(), TransitStore.checklist.toSet(), reason: 'every item has a place on the bus');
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
      expect(job.title, 'Doors: sticks half way');
      expect((job.placeId, job.raisedBy, job.urgent), ('bus', Cast.driver, true));
      expect(c.transit.trip(_r).checks['Doors'], isFalse);
      expect(c.transit.checksDone(_r), isFalse);
      // Once it is fixed the driver looks again.
      c.jobs
        ..assign(job.id, Cast.fixer)
        ..start(job.id)
        ..finish(job.id);
      await settle(tester);
      await tester.tap(find.text('It is fine now'));
      await settle(tester);
      expect(c.transit.trip(_r).checks['Doors'], isTrue);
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
      final c = await _open(tester, Role.transport, const TripView(_r), before: (c) {
        _checked(c);
        c.transit.start(_r);
      });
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
      // The wrong way only clicks.
      await _circle(tester, bolt, 60, -2);
      expect(c.jobs.byId('jb-3').status, JobStatus.started);
      await _circle(tester, bolt, 60, 1);
      expect(c.jobs.byId('jb-3').status, JobStatus.started);
      await _circle(tester, bolt, 60, 4);
      final job = c.jobs.byId('jb-3');
      expect(job.status, JobStatus.done);
      expect(job.fixNote, 'New capacitor. Used 1 fan capacitor.');
      expect(c.jobs.parts['Fan capacitor'], stock - 1);
      expect(find.byType(Handoff), findsOneWidget);
    });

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
      expect([for (final j in inOrder(c.jobs.assignedTo(Cast.fixer).where((j) => j.open), University.place('admin'))) j.id], ['jb-5', 'jb-4', 'jb-3']);
      expect(whereabouts(c.jobs, Cast.fixer, c.clock.now).id, 'library');
    });

    test('every building has a plan and a way to every other', () {
      final walks = Walks(const Size(350, 236));
      for (final a in University.places) {
        expect(Building.of(a).size.isEmpty, isFalse);
        for (final b in University.places) {
          if (a == b) continue;
          final way = walks.between(a, b).computeMetrics().single;
          expect((way.getTangentForOffset(0)!.position - walks.at(a)).distance, lessThan(1));
          expect((way.getTangentForOffset(way.length)!.position - walks.at(b)).distance, lessThan(1));
          // Never more than half way round.
          expect(way.length, lessThan(620), reason: '${a.id} to ${b.id}');
        }
      }
      expect(Building.of(University.place('kaveri')).room('Kaveri 206'), isNotNull);
      expect(Building.of(University.place('kaveri')).room('Kaveri 3rd floor'), isNull);
    });
  });
}
