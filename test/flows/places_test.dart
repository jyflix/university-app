import 'package:campus/core/core.dart';
import 'package:campus/features/shared/places/found/found_art.dart';
import 'package:campus/features/shared/places/map/campus_view.dart';
import 'package:campus/features/shared/places/map/layout.dart';
import 'package:campus/features/shared/places/map/map_page.dart';
import 'package:campus/features/shared/places/map/place_now.dart';
import 'package:campus/features/shared/places/notices/board_page.dart';
import 'package:campus/features/shared/places/notices/notice_page.dart';
import 'package:campus/features/shared/places/people/people_page.dart';
import 'package:campus/features/shared/places/people/person_sheet.dart';
import 'package:campus/features/shared/places/places.dart';
import 'package:campus/features/shared/places/search/search_page.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shots.dart';
import '../support/stage.dart';

/// Opens [child] as [role]. Links that lead out of this feature are not opened,
/// only collected in `left`.
Future<({Campus campus, Session session, List<AppLink> left})> _open(
  WidgetTester tester,
  Widget child, {
  Role role = Role.student,
}) async {
  usePhone(tester);
  final t = testCampus(role: role);
  final left = <AppLink>[];
  await tester.pumpWidget(
    stage(
      campus: t.campus,
      session: t.session,
      calm: true,
      onLink: (context, link) {
        final page = placesPage(context, link);
        page == null ? left.add(link) : context.push(page);
      },
      child: child,
    ),
  );
  await settle(tester, const Duration(milliseconds: 800));
  return (campus: t.campus, session: t.session, left: left);
}

Widget _page(String kind, [String? id]) =>
    Builder(builder: (context) => placesPage(context, AppLink(kind, id))!);

Future<void> _tap(WidgetTester tester, String text) async {
  final it = find.text(text).hitTestable().last;
  await tester.tap(it);
  await settle(tester, const Duration(milliseconds: 700));
}

/// A spot on screen that belongs to a building and not to one in front of it.
Offset _building(WidgetTester tester, String id) {
  final view = find.byType(CampusView);
  final cam = tester.widget<CampusView>(view).camera.value;
  final r = Layout.outline(id).getBounds();
  for (var y = .3; y < 1; y += .1) {
    for (var x = .2; x < .9; x += .1) {
      final o = cam.toScreen(Offset(r.left + r.width * x, r.top + r.height * y));
      if (CampusView.placeAt(o, cam) == id) return tester.getTopLeft(view) + o;
    }
  }
  throw StateError('$id cannot be tapped');
}

/// The campus picture, the map with its walks, the places and the search.
void main() {
  setUpAll(loadFonts);

  testWidgets('a building tells what goes on there, and a second tap opens the map', (
    tester,
  ) async {
    final t = await _open(tester, const CampusTab());
    final free = t.campus.library.seatsTotal - t.campus.library.seatsTaken;
    await tester.tapAt(_building(tester, 'library'));
    await settle(tester, const Duration(milliseconds: 400));
    expect(find.text('$free seats free'), findsWidgets);
    expect(find.byType(MapPage), findsNothing);
    await tester.tapAt(_building(tester, 'library'));
    await settle(tester);
    expect(find.byType(MapPage), findsOneWidget);
    expect(find.text('Find a book'), findsOneWidget);
  });

  testWidgets('a finger run along the campus picks up one building after another', (tester) async {
    await _open(tester, const CampusTab());
    final seen = <String>{};
    final hand = await tester.startGesture(_building(tester, 'hall'));
    for (var i = 0; i < 26; i++) {
      await hand.moveBy(const Offset(11, 0));
      await tester.pump(const Duration(milliseconds: 30));
      for (final p in University.places) {
        if (find.text(p.name).evaluate().isNotEmpty) seen.add(p.id);
      }
    }
    await hand.up();
    expect(seen.length, greaterThan(3));
  });

  testWidgets('the map moves, zooms and walks', (tester) async {
    await _open(tester, const MapPage());
    Camera camera() => tester.widget<CampusView>(find.byType(CampusView)).camera.value;
    final before = camera();
    await tester.dragFrom(const Offset(200, 500), const Offset(-90, 30));
    await settle(tester, const Duration(milliseconds: 600));
    expect(camera().origin.dx, lessThan(before.origin.dx - 40));

    final zoom = camera().zoom;
    await tester.tapAt(const Offset(200, 420));
    await tester.pump(const Duration(milliseconds: 80));
    await tester.tapAt(const Offset(200, 420));
    await settle(tester, const Duration(milliseconds: 800));
    expect(camera().zoom, greaterThan(zoom));

    // Nobody has walked anywhere yet.
    await tester.pumpWidget(const SizedBox());
    await _open(tester, const MapPage(open: 'gate'));
    expect(find.text('Walks start here'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await _open(tester, const MapPage(open: 'canteen'));
    await _tap(tester, 'Walk there');
    expect(find.text('Your walk ended here'), findsOneWidget);
  });

  testWidgets('a panel on its way down sends nobody off', (tester) async {
    usePhone(tester);
    final t = testCampus(role: Role.student);
    // A fresh start, not where the walk of the test before has ended.
    await tester.pumpWidget(
      stage(
        campus: t.campus,
        session: t.session,
        child: const MapPage(open: 'library'),
      ),
    );
    await settle(tester);
    await tester.fling(find.text('Walk there'), const Offset(0, 60), 1400);
    await tester.pump(const Duration(milliseconds: 40));
    await tester.tap(find.text('Walk there'));
    await settle(tester);
    expect(find.text('Walk there'), findsNothing);
  });

  testWidgets('no flag flies under a button, even on a small phone', (tester) async {
    usePhone(tester, size: const Size(360, 640), inset: const EdgeInsets.only(top: 24));
    final t = testCampus(role: Role.student);
    for (final place in University.places) {
      await tester.pumpWidget(
        stage(
          campus: t.campus,
          session: t.session,
          calm: true,
          textScale: 1.3,
          child: MapPage(key: ValueKey(place.id), open: place.id),
        ),
      );
      await settle(tester, const Duration(milliseconds: 600));
      final view = tester.widget<CampusView>(find.byType(CampusView));
      expect(view.springs.chosen, place.id);
      expect(view.covered, hasLength(2));
      for (final button in [
        for (final r in view.covered) ...[
          r.centerLeft + const Offset(22, 0),
          r.centerRight - const Offset(22, 0),
        ],
      ]) {
        expect(
          flagHit(
            button,
            const Size(360, 640),
            view.camera.value,
            view.springs,
            covered: view.covered,
          ),
          isFalse,
          reason: '${place.name} at $button',
        );
      }
    }
  });

  test('what a place says fits the hour and the day', () {
    PlaceNow at(String place, int day, int hour, [int minute = 0]) => placeNow(
      testCampus(at: DateTime(2026, 7, day, hour, minute)).campus,
      University.place(place),
    );
    // The 14th is a Tuesday, the 18th a Saturday.
    expect(
      (at('admin', 14, 10).line, at('admin', 14, 10).below),
      ('4 in line', 'At the admissions counter'),
    );
    expect(
      (at('admin', 14, 7).line, at('admin', 14, 7).below),
      ('Counters are closed', 'They open today at 9:00\u00A0am'),
    );
    expect(
      (at('admin', 14, 8).line, at('admin', 14, 8).below),
      ('4 in line', 'The counter opens at 9:00\u00A0am'),
    );
    expect(
      (at('admin', 14, 23).line, at('admin', 14, 23).below),
      ('Counters are closed', 'They open tomorrow at 9:00\u00A0am'),
    );
    final saturday = testCampus(at: DateTime(2026, 7, 18, 18)).campus..admissions.counter.clear();
    expect(placeNow(saturday, University.place('admin')).below, 'They open Monday at 9:00\u00A0am');
    expect(at('banyan', 14, 18).line, 'Classes are over');
    expect(at('banyan', 19, 18).line, 'No classes today');
    expect(at('bus', 14, 10, 20).line, 'Old Town bus at 11:50\u00A0am');
    expect(at('bus', 14, 23).below, 'The next bus out. All three are in the bay');
    expect([
      for (final (_, fact) in at('canteen', 14, 23).facts) fact,
    ], contains('The night counter is open'));
    expect([
      for (final (_, fact) in at('canteen', 14, 13).facts) fact,
    ], isNot(contains('The night counter is open')));
  });

  test('where people are fits the hour too', () {
    String at(Role role, int day, int hour) {
      final c = testCampus(at: DateTime(2026, 7, day, hour)).campus;
      return whereabouts(c, c.people.persona(role)).line;
    }

    expect(at(Role.admin, 14, 10), 'Clock Tower');
    expect(at(Role.admin, 14, 23), 'Clock Tower, tomorrow at 9:00\u00A0am');
    expect(at(Role.accounts, 18, 20), 'Clock Tower, Monday at 9:00\u00A0am');
    expect(at(Role.cafeteria, 14, 10), University.canteen);
    expect(at(Role.cafeteria, 14, 5), University.canteen);
    expect(at(Role.student, 14, 23), 'No class now');
    expect(at(Role.health, 14, 23), University.clinic);
  });

  testWidgets('taking a ticket and giving it back', (tester) async {
    final t = await _open(tester, _page(LinkKind.event, 'ev-4'));
    CampusEvent event() => t.campus.board.events.firstWhere((e) => e.id == 'ev-4');
    final before = event().count;
    await _tap(tester, 'I am going');
    expect(event().going, contains(Cast.student));
    expect(event().count, before + 1);
    await _tap(tester, 'Give the ticket back');
    expect(event().going, isNot(contains(Cast.student)));
    expect(find.text('I am going'), findsOneWidget);
  });

  testWidgets('reading a notice marks it read', (tester) async {
    final t = await _open(tester, _page(LinkKind.notice));
    final before = t.campus.board.unreadNotices(t.session.me);
    await _tap(tester, 'The gulmohars are out');
    expect(t.campus.board.unreadNotices(t.session.me), before - 1);
  });

  testWidgets('a guardian cannot pin a notice, a warden can', (tester) async {
    await _open(tester, _page(LinkKind.notice), role: Role.guardian);
    expect(find.text('Pin a notice'), findsNothing);
    await tester.pumpWidget(const SizedBox());

    final t = await _open(tester, _page(LinkKind.notice), role: Role.warden);
    await _tap(tester, 'Pin a notice');
    await tester.enterText(find.byType(EditableText), 'Roof is closed tonight');
    await tester.pump();
    await _tap(tester, 'Next');
    await tester.enterText(
      find.byType(EditableText),
      'The tiles are wet. It opens again tomorrow.',
    );
    await tester.pump();
    await _tap(tester, 'Next');
    await _tap(tester, 'Hostel');
    await _tap(tester, 'Students');
    await _tap(tester, 'Pin it up');
    await settle(tester);
    final n = t.campus.board.notices.firstWhere((n) => n.title == 'Roof is closed tonight');
    expect(n.byId, t.session.me.id);
    expect(n.kind, NoticeKind.hostel);
    expect(n.audience, {Role.student, Role.warden});
    expect(find.text('Roof is closed tonight'), findsOneWidget);
  });

  testWidgets('the registrar unpins a notice and takes it down', (tester) async {
    final t = await _open(tester, _page(LinkKind.notice, 'nt-1'), role: Role.admin);
    await _tap(tester, 'Unpin');
    expect(t.campus.board.notices.firstWhere((n) => n.id == 'nt-1').pinned, isFalse);
    await _tap(tester, 'Take it down');
    await _tap(tester, 'Take it down');
    expect(t.campus.board.notices.any((n) => n.id == 'nt-1'), isFalse);
  });

  testWidgets('claiming a lost thing hands over to security', (tester) async {
    final t = await _open(tester, _page(LinkKind.found));
    await _tap(tester, 'Steel water bottle');
    await _tap(tester, 'This is mine');
    expect(t.campus.board.found.firstWhere((f) => f.id == 'fd-1').claimedBy, Cast.student);
    expect(find.byType(Handoff), findsOneWidget);
    t.campus.board.reject('fd-1');
    await settle(tester);
    expect(find.byType(Handoff), findsNothing);
    expect(find.textContaining('Security did not think it is yours'), findsOneWidget);
    expect(find.text('This is mine'), findsOneWidget);
  });

  testWidgets('handing something in puts it on the shelf', (tester) async {
    final t = await _open(tester, _page(LinkKind.found), role: Role.cafeteria);
    await _tap(tester, 'I found something');
    await tester.enterText(find.byType(EditableText), 'Red lunch box');
    await tester.pump();
    await _tap(tester, 'Next');
    await _tap(tester, University.canteen);
    await _tap(tester, 'Done');
    await _tap(tester, 'Hand it in');
    await settle(tester);
    final f = t.campus.board.found.firstWhere((f) => f.what == 'Red lunch box');
    expect(f.place, University.canteen);
    expect(f.byId, t.session.me.id);
    expect(find.text('Red lunch box'), findsOneWidget);
  });

  test('a found keyboard is nobody’s key', () {
    for (final (what, thing) in const [
      ('Bunch of keys', Thing.keys),
      ('Two notebooks', Thing.book),
      ('My sunglasses', Thing.glasses),
      ('Keyboard', Thing.other),
      ('Hockey stick', Thing.other),
      ('Ballpoint pen', Thing.other),
    ]) {
      expect(Thing.of(what), thing, reason: what);
    }
    final (:campus, :session) = testCampus(role: Role.student);
    final me = session.me.id;
    int asked() =>
        campus.inbox.of(me).where((i) => i.title.startsWith('Is this what you miss')).length;
    campus.board.miss(me, what: Thing.keys.label, words: Thing.keys.words);
    campus.board.reportFound(what: 'Keyboard', place: 'Bus Bay', byId: Cast.guard);
    expect(asked(), 0);
    campus.board.reportFound(what: 'Three keys', place: 'Bus Bay', byId: Cast.guard);
    expect(asked(), 1);
  });

  testWidgets('people are found by name and written to', (tester) async {
    final t = await _open(tester, const PeoplePage());
    final teacher = t.campus.people.persona(Role.teacher);
    await tester.enterText(find.byType(EditableText), teacher.first);
    await settle(tester, const Duration(milliseconds: 300));
    await _tap(tester, teacher.styled);
    expect(find.text(teacher.phone), findsOneWidget);
    await _tap(tester, 'Write');
    expect(t.left.single, AppLink(LinkKind.write, teacher.id));
  });

  testWidgets('students keep their numbers to themselves', (tester) async {
    final t = await _open(tester, const PeoplePage());
    final other = t.campus.people.byId('s-22');
    showPersonSheet(tester.element(find.byType(PeoplePage)), other).ignore();
    await settle(tester, const Duration(milliseconds: 600));
    expect(find.text('Number not shown'), findsOneWidget);
    expect(find.text(other.phone), findsNothing);
    expect(find.text('Call'), findsNothing);
    // A guardian finds their own child and nobody else's.
    final guardian = t.campus.people.persona(Role.guardian);
    expect(
      [
        for (final p in t.campus.people.students)
          if (mayFind(guardian, p)) p.id,
      ],
      [guardian.wardId],
    );
  });

  testWidgets('every page fits a small phone with large text', (tester) async {
    for (final role in const [Role.student, Role.guardian, Role.cafeteria, Role.admin]) {
      for (final page in [
        const CampusTab(),
        const PeoplePage(),
        const SearchPage(),
        for (final (kind, id) in const [
          (LinkKind.map, 'bus'),
          (LinkKind.map, 'gone'),
          (LinkKind.event, 'ev-5'),
          (LinkKind.event, 'gone'),
          (LinkKind.notice, 'nt-3'),
          (LinkKind.notice, 'gone'),
          (LinkKind.found, 'fd-4'),
          (LinkKind.found, 'gone'),
        ])
          _page(kind, id),
        for (final kind in const [LinkKind.map, LinkKind.event, LinkKind.notice, LinkKind.found])
          _page(kind),
      ]) {
        usePhone(tester, size: const Size(360, 690), dpr: 1);
        final t = testCampus(role: role);
        await tester.pumpWidget(
          stage(campus: t.campus, session: t.session, textScale: 1.3, child: page),
        );
        await settle(tester, const Duration(milliseconds: 300));
        await tester.dragFrom(const Offset(180, 560), const Offset(0, -500));
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.takeException(), isNull, reason: '$role $page');
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 2));
      }
    }
  });

  testWidgets('one field finds dishes, books, places and events', (tester) async {
    final t = await _open(tester, const SearchPage());
    final field = find.byType(EditableText);
    await tester.enterText(field, t.campus.canteen.menu.first.name);
    await settle(tester, const Duration(milliseconds: 300));
    expect(find.text('Food'), findsOneWidget);
    await tester.enterText(field, 'algorithms');
    await settle(tester, const Duration(milliseconds: 300));
    expect(find.text('Books'), findsOneWidget);
    await tester.enterText(field, 'raga');
    await settle(tester, const Duration(milliseconds: 300));
    await _tap(tester, 'Monsoon Raga');
    expect(find.text('Give the ticket back'), findsOneWidget);
  });

  testWidgets('whatever the search suggests can be found', (tester) async {
    for (final role in Role.values) {
      final t = await _open(tester, const SearchPage(), role: role);
      final ideas = [
        for (final p in tester.widgetList<ChoicePill>(
          find.descendant(of: find.byType(ChoiceWrap<String>), matching: find.byType(ChoicePill)),
        ))
          p.label,
      ];
      expect(ideas, isNotEmpty, reason: '$role');
      for (final idea in ideas) {
        await tester.enterText(find.byType(EditableText), idea);
        await settle(tester, const Duration(milliseconds: 200));
        expect(
          find.text('Nothing on campus matches'),
          findsNothing,
          reason: '$role looks for $idea',
        );
        expect(find.byType(SectionHead), findsWidgets, reason: '$role looks for $idea');
      }
      expect(t.left, isEmpty);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('every word counts in a search', (tester) async {
    final t = await _open(tester, const SearchPage());
    final field = find.byType(EditableText);
    final person = t.campus.people.persona(Role.teacher);
    await tester.enterText(field, '${person.name.split(' ').last} ${person.first}'.toLowerCase());
    await settle(tester, const Duration(milliseconds: 300));
    expect(find.text(person.styled), findsOneWidget);
    await tester.enterText(field, 'steel bottle');
    await settle(tester, const Duration(milliseconds: 300));
    expect(find.text('Steel water bottle'), findsOneWidget);
    await tester.enterText(field, 'steel ${person.first}');
    await settle(tester, const Duration(milliseconds: 300));
    expect(find.text('Nothing on campus matches'), findsOneWidget);
  });

  testWidgets('one unread notice leads to the next, and back to the board', (tester) async {
    final t = await _open(tester, _page(LinkKind.notice));
    final me = t.session.me.id;
    final board = t.campus.board;
    for (final n in board.notices) {
      if (n.id != 'nt-1' && n.id != 'nt-2' && !n.readBy.contains(me)) board.read(n.id, me);
    }
    await settle(tester);
    await _tap(tester, board.notices.firstWhere((n) => n.id == 'nt-1').title);
    expect(find.text('Not read yet'), findsOneWidget);
    await _tap(tester, board.notices.firstWhere((n) => n.id == 'nt-2').title);
    expect(find.text('Not read yet'), findsNothing);
    expect(board.noticesFor(t.session.me).where((n) => !n.readBy.contains(me)), isEmpty);
    Navigator.of(tester.element(find.byType(NoticePage))).pop();
    await settle(tester, const Duration(seconds: 1));
    expect(find.byType(BoardPage), findsOneWidget);
    expect(find.byType(NoticePage), findsNothing);
  });

  testWidgets('what was looked at on the map stays chosen on the tab', (tester) async {
    await _open(tester, const CampusTab());
    await tester.tap(find.bySemanticsLabel('Open the map'));
    await settle(tester, const Duration(seconds: 1));
    await tester.tapAt(_building(tester, 'library'));
    await settle(tester, const Duration(seconds: 1));
    Navigator.of(tester.element(find.byType(MapPage))).pop();
    await settle(tester, const Duration(seconds: 1));
    expect(find.byType(MapPage), findsNothing);
    expect(
      find.descendant(of: find.byType(SceneHome), matching: find.text(University.library)),
      findsWidgets,
    );
  });

  testWidgets('the wrong owner is told, and the thing goes back on the shelf', (tester) async {
    final t = await _open(tester, _page(LinkKind.found, 'fd-1'), role: Role.security);
    final board = t.campus.board;
    board.claim('fd-1', Cast.student);
    await settle(tester);
    expect(find.text('Asked for by'), findsOneWidget);
    await _tap(tester, 'Not Ira’s, back on the shelf');
    expect(board.found.firstWhere((f) => f.id == 'fd-1').claimedBy, isNull);
    expect(find.text('Asked for by'), findsNothing);
    expect(t.campus.inbox.of(Cast.student).first.link, const AppLink(LinkKind.found, 'fd-1'));

    board.claim('fd-1', Cast.student);
    await settle(tester);
    await _tap(tester, 'Hand it to Ira');
    expect(board.found.firstWhere((f) => f.id == 'fd-1').returned, isTrue);
    expect(find.text('Went home with'), findsOneWidget);
  });
}
