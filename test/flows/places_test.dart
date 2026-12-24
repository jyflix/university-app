import 'package:campus/core/core.dart';
import 'package:campus/features/shared/places/map/campus_view.dart';
import 'package:campus/features/shared/places/map/layout.dart';
import 'package:campus/features/shared/places/map/map_page.dart';
import 'package:campus/features/shared/places/people/people_page.dart';
import 'package:campus/features/shared/places/people/person_sheet.dart';
import 'package:campus/features/shared/places/places.dart';
import 'package:campus/features/shared/places/search/search_page.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shots.dart';
import '../support/stage.dart';

/// Opens [child] as [role]. Links that leave the area are only written down.
Future<({Campus campus, Session session, List<AppLink> left})> _open(WidgetTester tester, Widget child, {Role role = Role.student}) async {
  usePhone(tester);
  final t = testCampus(role: role);
  final left = <AppLink>[];
  await tester.pumpWidget(stage(
    campus: t.campus,
    session: t.session,
    calm: true,
    onLink: (context, link) {
      final page = placesPage(context, link);
      page == null ? left.add(link) : context.push(page);
    },
    child: child,
  ));
  await settle(tester, const Duration(milliseconds: 800));
  return (campus: t.campus, session: t.session, left: left);
}

Widget _page(String kind, [String? id]) => Builder(builder: (context) => placesPage(context, AppLink(kind, id))!);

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

void main() {
  setUpAll(loadFonts);

  testWidgets('a building tells what goes on there, and a second tap opens the map', (tester) async {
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

    await tester.pumpWidget(const SizedBox());
    await _open(tester, const MapPage(open: 'canteen'));
    await _tap(tester, 'Walk there');
    expect(find.text('Your walk ended here'), findsOneWidget);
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
    await tester.enterText(find.byType(EditableText), 'The tiles are wet. It opens again tomorrow.');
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

  testWidgets('people are found by name and written to', (tester) async {
    final t = await _open(tester, const PeoplePage());
    final teacher = t.campus.people.persona(Role.teacher);
    await tester.enterText(find.byType(EditableText), teacher.first);
    await settle(tester, const Duration(milliseconds: 300));
    await _tap(tester, teacher.styled);
    expect(find.text(teacher.phone), findsOneWidget);
    await _tap(tester, 'Write');
    expect(t.left.single, AppLink(LinkKind.thread, t.campus.chat.between(Cast.student, teacher.id).id));
  });

  testWidgets('students keep their numbers to themselves', (tester) async {
    final t = await _open(tester, const PeoplePage());
    final other = t.campus.people.byId('s-22');
    showPerson(tester.element(find.byType(PeoplePage)), other).ignore();
    await settle(tester, const Duration(milliseconds: 600));
    expect(find.text('Number not shown'), findsOneWidget);
    expect(find.text(other.phone), findsNothing);
    expect(find.text('Call'), findsNothing);
    // A guardian finds their own child and nobody else's.
    final guardian = t.campus.people.persona(Role.guardian);
    expect([for (final p in t.campus.people.students) if (mayFind(guardian, p)) p.id], [guardian.wardId]);
  });

  testWidgets('every page fits a small phone with large text', (tester) async {
    for (final role in const [Role.student, Role.guardian, Role.cafeteria, Role.admin]) {
      for (final page in [
        const CampusTab(),
        const PeoplePage(),
        const SearchPage(),
        for (final (kind, id) in const [(LinkKind.map, 'bus'), (LinkKind.map, 'gone'), (LinkKind.event, 'ev-5'), (LinkKind.event, 'gone'), (LinkKind.notice, 'nt-3'), (LinkKind.notice, 'gone'), (LinkKind.found, 'fd-4'), (LinkKind.found, 'gone')]) _page(kind, id),
        for (final kind in const [LinkKind.map, LinkKind.event, LinkKind.notice, LinkKind.found]) _page(kind),
      ]) {
        usePhone(tester, size: const Size(360, 690), dpr: 1);
        final t = testCampus(role: role);
        await tester.pumpWidget(stage(campus: t.campus, session: t.session, textScale: 1.3, child: page));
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
}
