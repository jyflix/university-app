import 'package:campus/core/core.dart';
import 'package:campus/features/shared/places/map/campus_view.dart';
import 'package:campus/features/shared/places/map/layout.dart';
import 'package:campus/features/shared/places/map/map_page.dart';
import 'package:campus/features/shared/places/notices/notice_form.dart';
import 'package:campus/features/shared/places/people/people_page.dart';
import 'package:campus/features/shared/places/people/person_sheet.dart';
import 'package:campus/features/shared/places/places.dart';
import 'package:campus/features/shared/places/search/search_page.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shots.dart';
import '../support/stage.dart';

const _small = Size(360, 690);

typedef _On = ({Campus campus, Session session});

/// Puts [child] on a phone. Links to pages of the same feature open, others do
/// nothing.
Future<_On> _show(
  WidgetTester tester,
  Widget child, {
  Role role = Role.student,
  DateTime? at,
  bool dark = false,
  bool small = false,
  bool calm = false,
  Size? size,
  void Function(_On)? before,
}) async {
  await loadFonts();
  usePhone(
    tester,
    size: size ?? (small ? _small : const Size(390, 844)),
    inset: small ? const EdgeInsets.only(top: 24) : const EdgeInsets.only(top: 47, bottom: 34),
  );
  final t = testCampus(role: role, at: at);
  before?.call(t);
  await tester.pumpWidget(
    stage(
      campus: t.campus,
      session: t.session,
      brightness: dark ? Brightness.dark : Brightness.light,
      calm: calm,
      textScale: small ? 1.3 : 1,
      onLink: (context, link) {
        final page = placesPage(context, link);
        if (page != null) context.push(page);
      },
      child: child,
    ),
  );
  await settle(tester);
  return t;
}

Widget _page(String kind, [String? id]) =>
    Builder(builder: (context) => placesPage(context, AppLink(kind, id))!);

DateTime _at(int hour, [int minute = 0]) => DateTime(2026, 7, 14, hour, minute);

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

Future<void> _scroll(WidgetTester tester, double by) async {
  await tester.drag(find.byType(Scrollable).first, Offset(0, -by), warnIfMissed: false);
  await settle(tester, const Duration(milliseconds: 1500));
}

/// Pictures of the campus, the map and the places.
void main() {
  group('campus', () {
    for (final (name, role, at, dark, small) in [
      ('campus_day', Role.student, _at(10, 20), false, false),
      ('campus_noon_cook', Role.cafeteria, _at(12, 40), false, false),
      ('campus_dusk', Role.guardian, _at(18, 40), false, false),
      ('campus_night_dark', Role.student, _at(21, 30), true, false),
      ('campus_day_dark', Role.student, _at(10, 20), true, false),
      ('campus_small', Role.student, _at(10, 20), false, true),
      ('campus_small_dark', Role.guardian, _at(19, 10), true, true),
    ]) {
      testWidgets(name, (tester) async {
        await _show(tester, const CampusTab(), role: role, at: at, dark: dark, small: small);
        await shoot(tester, name);
        await _scroll(tester, 520);
        await shoot(tester, '${name}_low');
        await _scroll(tester, 900);
        await shoot(tester, '${name}_end');
      });
    }

    testWidgets('campus_tap', (tester) async {
      await _show(tester, const CampusTab(), calm: true);
      for (final id in [
        'banyan',
        'kaveri',
        'library',
        'gate',
        'canteen',
        'admin',
        'hall',
        'ground',
      ]) {
        await tester.tapAt(const Offset(380, 225));
        await tester.tapAt(_building(tester, id));
        await settle(tester, const Duration(milliseconds: 400));
        await shoot(tester, 'campus_tap_$id');
      }
    });

    testWidgets('campus_small_tap', (tester) async {
      await _show(tester, const CampusTab(), small: true);
      await tester.tapAt(_building(tester, 'library'));
      await settle(tester);
      await shoot(tester, 'campus_small_tap');
    });

    testWidgets('campus_hop', (tester) async {
      await _show(tester, const CampusTab());
      await tester.tapAt(_building(tester, 'library'));
      await tester.pump();
      for (var i = 1; i <= 4; i++) {
        await tester.pump(const Duration(milliseconds: 60));
        await shoot(tester, 'campus_hop_$i', dpr: 1);
      }
    });
  });

  group('map', () {
    testWidgets('map_opening', (tester) async {
      await _show(tester, const CampusTab());
      final at = _building(tester, 'library');
      await tester.tapAt(at);
      await settle(tester, const Duration(milliseconds: 600));
      await tester.tapAt(at);
      await tester.pump();
      for (var i = 1; i <= 4; i++) {
        await tester.pump(const Duration(milliseconds: 110));
        await shoot(tester, 'map_opening_$i', dpr: 1);
      }
      await settle(tester);
    });
    testWidgets('map_day', (tester) async {
      await _show(tester, const MapPage());
      await shoot(tester, 'map_day');
    });
    testWidgets('map_canteen', (tester) async {
      await _show(tester, const MapPage(open: 'canteen'), at: _at(12, 40));
      await shoot(tester, 'map_canteen');
      await tester.tap(find.text('Walk there'));
      for (var i = 0; i < 9; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await shoot(tester, 'map_walk_mid');
      await settle(tester, const Duration(seconds: 9));
      await shoot(tester, 'map_walk_end');
    });
    testWidgets('map_night', (tester) async {
      await _show(
        tester,
        const MapPage(open: 'kaveri'),
        role: Role.guardian,
        at: _at(21, 30),
        dark: true,
      );
      await shoot(tester, 'map_night');
    });
    testWidgets('map_small', (tester) async {
      await _show(tester, const MapPage(open: 'library'), small: true);
      await shoot(tester, 'map_small');
    });
  });

  group('events', () {
    testWidgets('events', (tester) async {
      await _show(tester, _page(LinkKind.event));
      await shoot(tester, 'events');
      final hand = await tester.startGesture(tester.getCenter(find.byType(PageView)));
      await hand.moveBy(const Offset(-30, 0));
      await hand.moveBy(const Offset(-150, 0));
      await tester.pump(const Duration(milliseconds: 16));
      await shoot(tester, 'events_swipe');
      await hand.up();
      await settle(tester);
      for (var i = 2; i < 6; i++) {
        await tester.fling(find.byType(PageView), const Offset(-200, 0), 900);
        await settle(tester, const Duration(seconds: 1));
        await shoot(tester, 'events_$i');
      }
    });
    testWidgets('events_small_dark', (tester) async {
      await _show(tester, _page(LinkKind.event), small: true, dark: true);
      await shoot(tester, 'events_small_dark');
      await _scroll(tester, 420);
      await shoot(tester, 'events_small_dark_low');
    });
    testWidgets('events_none', (tester) async {
      await _show(
        tester,
        _page(LinkKind.event),
        before: (t) => t.campus.clock.shift = const Duration(days: 30),
      );
      await shoot(tester, 'events_none');
    });
    testWidgets('event_ticket', (tester) async {
      await _show(tester, _page(LinkKind.event, 'ev-4'));
      await shoot(tester, 'event');
      await tester.tap(find.text('I am going'));
      await tester.pump();
      for (var i = 0; i < 9; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await shoot(tester, 'event_printing');
      await settle(tester);
      await shoot(tester, 'event_ticket');
      await tester.tap(find.text('Give the ticket back'));
      await tester.pump();
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await shoot(tester, 'event_tearing');
      await settle(tester);
      await shoot(tester, 'event_back');
    });
    testWidgets('event_small', (tester) async {
      await _show(tester, _page(LinkKind.event, 'ev-1'), small: true, dark: true);
      await shoot(tester, 'event_small');
      await _scroll(tester, 460);
      await shoot(tester, 'event_small_low');
    });
    testWidgets('event_gone', (tester) async {
      await _show(tester, _page(LinkKind.event, 'nope'));
      await shoot(tester, 'event_gone');
    });
  });

  group('notices', () {
    testWidgets('board', (tester) async {
      await _show(tester, _page(LinkKind.notice));
      await shoot(tester, 'board');
    });
    testWidgets('board_dark', (tester) async {
      await _show(tester, _page(LinkKind.notice), role: Role.admin, dark: true);
      await shoot(tester, 'board_dark');
    });
    testWidgets('board_small', (tester) async {
      await _show(tester, _page(LinkKind.notice), role: Role.cafeteria, small: true);
      await shoot(tester, 'board_small');
    });
    testWidgets('notice', (tester) async {
      await _show(tester, _page(LinkKind.notice, 'nt-1'), role: Role.admin);
      await shoot(tester, 'notice');
    });
    testWidgets('notice_small', (tester) async {
      await _show(
        tester,
        _page(LinkKind.notice, 'nt-4'),
        role: Role.guardian,
        small: true,
        dark: true,
      );
      await shoot(tester, 'notice_small');
    });
    testWidgets('notice_unfolding', (tester) async {
      await _show(tester, _page(LinkKind.notice));
      await tester.tap(find.text('The gulmohars are out'));
      await tester.pump();
      for (var i = 1; i <= 4; i++) {
        await tester.pump(const Duration(milliseconds: 90));
        await tester.pump(const Duration(milliseconds: 90));
        await shoot(tester, 'notice_unfolding_$i', dpr: 1);
      }
      await settle(tester);
    });
    testWidgets('notice_form', (tester) async {
      await _show(tester, const NoticeForm(), role: Role.warden);
      await shoot(tester, 'notice_form');
    });
  });

  group('found', () {
    testWidgets('shelf', (tester) async {
      await _show(tester, _page(LinkKind.found));
      await shoot(tester, 'shelf');
    });
    testWidgets('shelf_dark', (tester) async {
      await _show(
        tester,
        _page(LinkKind.found),
        dark: true,
        before: (t) {
          final b = t.campus.board;
          for (final what in [
            'Phone in a red case',
            'Wallet',
            'Notebook',
            'Glasses',
            'ID card',
            'Green jacket',
            'Cricket ball',
          ]) {
            b.reportFound(what: what, place: 'Clock Tower', byId: Cast.student);
          }
        },
      );
      await shoot(tester, 'shelf_dark');
      await _scroll(tester, 420);
      await shoot(tester, 'shelf_dark_low');
    });
    testWidgets('shelf_small', (tester) async {
      await _show(tester, _page(LinkKind.found), small: true);
      await shoot(tester, 'shelf_small');
    });
    testWidgets('shelf_empty', (tester) async {
      await _show(
        tester,
        _page(LinkKind.found),
        before: (t) {
          for (final f in [...t.campus.board.found]) {
            t.campus.board
              ..claim(f.id, Cast.student)
              ..handBack(f.id);
          }
        },
      );
      await shoot(tester, 'shelf_empty');
    });
    testWidgets('found', (tester) async {
      await _show(tester, _page(LinkKind.found, 'fd-1'));
      await shoot(tester, 'found');
      await tester.tap(find.text('This is mine'));
      await settle(tester);
      await shoot(tester, 'found_claimed');
    });
    testWidgets('found_form', (tester) async {
      await _show(tester, _page(LinkKind.found), small: true);
      await tester.tap(find.text('I found something'));
      await settle(tester);
      await tester.enterText(find.byType(EditableText), 'Black umbrella');
      await settle(tester, const Duration(milliseconds: 500));
      await shoot(tester, 'found_form');
      await tester.tap(find.text('Next'));
      await settle(tester, const Duration(milliseconds: 900));
      await shoot(tester, 'found_form_where');
      await tester.tap(find.text(University.place('hall').name));
      await settle(tester, const Duration(milliseconds: 900));
      await tester.tap(find.text('Done'));
      await settle(tester);
      await shoot(tester, 'found_form_ready');
      await tester.tap(find.text('Hand it in'));
      for (var i = 0; i < 24; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await shoot(tester, 'found_form_sent');
      await settle(tester);
      await shoot(tester, 'found_fresh');
    });
    testWidgets('found_small', (tester) async {
      await _show(
        tester,
        _page(LinkKind.found, 'fd-4'),
        small: true,
        dark: true,
        role: Role.guardian,
      );
      await shoot(tester, 'found_small');
    });
  });

  group('people and search', () {
    testWidgets('people', (tester) async {
      await _show(tester, const PeoplePage());
      await shoot(tester, 'people');
    });
    testWidgets('person', (tester) async {
      final t = await _show(tester, const PeoplePage());
      showPersonSheet(
        tester.element(find.byType(PeoplePage)),
        t.campus.people.persona(Role.teacher),
      ).ignore();
      await settle(tester);
      await shoot(tester, 'person');
    });
    testWidgets('person_small', (tester) async {
      final t = await _show(tester, const PeoplePage(), small: true, dark: true);
      showPersonSheet(
        tester.element(find.byType(PeoplePage)),
        t.campus.people.byId('s-22'),
      ).ignore();
      await settle(tester);
      await shoot(tester, 'person_small');
    });
    testWidgets('search', (tester) async {
      await _show(tester, const SearchPage());
      await shoot(tester, 'search');
      await tester.enterText(find.byType(EditableText), 'ma');
      await settle(tester);
      await shoot(tester, 'search_ma');
      await tester.enterText(find.byType(EditableText), 'zzzz');
      await settle(tester);
      await shoot(tester, 'search_none');
    });
    testWidgets('search_small', (tester) async {
      await _show(tester, const SearchPage(), small: true, dark: true, role: Role.cafeteria);
      await shoot(tester, 'search_small');
    });
  });
}
