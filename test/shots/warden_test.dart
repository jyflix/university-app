import 'package:campus/core/core.dart';
import 'package:campus/features/warden/house/house_page.dart';
import 'package:campus/features/warden/house/house_view.dart';
import 'package:campus/features/warden/repairs/give_page.dart';
import 'package:campus/features/warden/repairs/job_deck.dart';
import 'package:campus/features/warden/repairs/repairs_page.dart';
import 'package:campus/features/warden/rooms/residents_page.dart';
import 'package:campus/features/warden/rooms/room_page.dart';
import 'package:campus/features/warden/slips/pass_page.dart';
import 'package:campus/features/warden/slips/slips_page.dart';
import 'package:campus/features/warden/slips/stamp_tool.dart';
import 'package:campus/features/warden/word/word_form.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shots.dart';
import '../support/stage.dart';

const _small = Size(360, 690);

/// Pictures of the warden's pages.
void main() {
  setUpAll(loadFonts);

  Future<({Campus campus, Session session})> open(
    WidgetTester tester,
    Widget page, {
    double hour = 10.33,
    bool dark = false,
    bool small = false,
    bool calm = false,
    void Function(Campus c)? given,
    Duration wait = const Duration(seconds: 2),
  }) async {
    usePhone(tester, size: small ? _small : const Size(390, 844));
    final t = testCampus(
      role: Role.warden,
      at: DateTime(2026, 7, 14, hour.floor(), (hour % 1 * 60).round()),
    );
    given?.call(t.campus);
    await tester.pumpWidget(
      stage(
        campus: t.campus,
        session: t.session,
        brightness: dark ? Brightness.dark : Brightness.light,
        textScale: small ? 1.3 : 1,
        calm: calm,
        child: page,
      ),
    );
    await settle(tester, wait);
    return t;
  }

  Offset window(WidgetTester tester, int floor, int index) {
    final view = find.byType(HouseView).last;
    return tester.getTopLeft(view) +
        tester.widget<HouseView>(view).layout.window(floor, index).center;
  }

  testWidgets('house', (tester) async {
    for (final (name, hour, dark, small) in [
      ('07', 7.0, false, false),
      ('12', 12.0, false, false),
      ('18', 18.33, false, false),
      ('23', 23.0, true, false),
      ('07s', 7.0, true, true),
      ('21s', 21.0, false, true),
    ]) {
      await open(
        tester,
        HousePage(key: ValueKey(name)),
        hour: hour,
        dark: dark,
        small: small,
        wait: const Duration(milliseconds: 1600),
      );
      await shoot(tester, 'house_$name');
      await tester.pump(const Duration(seconds: 3));
    }
  });

  testWidgets('list', (tester) async {
    await open(tester, const HousePage());
    await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -620));
    await settle(tester);
    await shoot(tester, 'house_list_1');
    await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -700));
    await settle(tester);
    await shoot(tester, 'house_list_2');
  });

  testWidgets('window', (tester) async {
    await open(tester, const HousePage(), hour: 20.5);
    await tester.tapAt(window(tester, 3, 3));
    for (final (i, ms) in [160, 200, 200, 1500].indexed) {
      for (var t = 0; t < ms; t += 20) {
        await tester.pump(const Duration(milliseconds: 20));
      }
      await shoot(tester, 'window_$i');
    }
  });

  testWidgets('round', (tester) async {
    await open(tester, const HousePage(), hour: 21.1);
    await tester.tap(find.text('Start roll call'));
    await tester.pump();
    for (var i = 0; i < 3; i++) {
      for (var t = 0; t < 300; t += 20) {
        await tester.pump(const Duration(milliseconds: 20));
      }
      await shoot(tester, 'round_open_$i');
    }
    await settle(tester);
    final finger = await tester.startGesture(window(tester, 2, 0));
    for (var i = 1; i < 8; i++) {
      await finger.moveTo(window(tester, 2, i));
      await tester.pump(const Duration(milliseconds: 60));
    }
    await shoot(tester, 'round_sweep_a');
    for (var i = 7; i >= 0; i--) {
      await finger.moveTo(window(tester, 3, i));
      await tester.pump(const Duration(milliseconds: 60));
    }
    await finger.up();
    await settle(tester, const Duration(milliseconds: 600));
    await shoot(tester, 'round_sweep_b');
    await tester.tap(find.text('Everyone who is in'));
    await settle(tester);
    await shoot(tester, 'round_all');
    await tester.tap(find.textContaining('as not in'));
    await settle(tester);
    await shoot(tester, 'round_done');
    await tester.tap(find.text('Good night'));
    await settle(tester, const Duration(milliseconds: 1300));
    await shoot(tester, 'round_night_a');
    await settle(tester, const Duration(seconds: 4));
    await shoot(tester, 'round_night_b');
  });

  testWidgets('round on a small phone', (tester) async {
    await open(tester, const HousePage(), hour: 21.1, small: true);
    await tester.tap(find.text('Start roll call'));
    await settle(tester);
    await shoot(tester, 'round_small_0');
    await tester.tap(find.text('Everyone who is in'));
    await settle(tester);
    await shoot(tester, 'round_small_1');
    // The first tap on a window counts the room, the second opens its sheet.
    for (var i = 0; i < 2; i++) {
      await tester.tapAt(window(tester, 2, 7));
      await settle(tester);
    }
    await shoot(tester, 'round_small_room');
    await tester.tapAt(const Offset(180, 30));
    await settle(tester);
    await tester.tap(find.textContaining('as not in'));
    await settle(tester);
    await shoot(tester, 'round_small_2');
    await tester.tap(find.text('Good night'));
    await settle(tester, const Duration(seconds: 4));
    await shoot(tester, 'round_small_3');
  });

  testWidgets('sheets of the roll call', (tester) async {
    await open(tester, const HousePage(), hour: 21.1);
    await tester.tap(find.text('Start roll call'));
    await settle(tester);
    await tester.tap(find.text('Everyone who is in'));
    await settle(tester);
    // One room with somebody missing, and one with somebody out on a pass.
    for (final (i, (floor, index)) in [(2, 7), (3, 0)].indexed) {
      for (var knock = 0; knock < 2; knock++) {
        await tester.tapAt(window(tester, floor, index));
        await settle(tester);
      }
      await shoot(tester, 'round_room_$i');
      await tester.tapAt(const Offset(195, 30));
      await settle(tester);
    }
    await tester.tap(find.bySemanticsLabel('As a list'));
    await settle(tester);
    await shoot(tester, 'round_list');
  });

  testWidgets('declining', (tester) async {
    for (final small in [false, true]) {
      await open(
        tester,
        PassPage('op-3', key: ValueKey(small)),
        dark: small,
        small: small,
      );
      await tester.tap(find.text('Not this time'));
      await settle(tester);
      await shoot(tester, 'decline_${small ? 'small' : 'sheet'}');
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('slips', (tester) async {
    await open(tester, const SlipsPage());
    await shoot(tester, 'slips');
    await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -700));
    await settle(tester);
    await shoot(tester, 'slips_book');
    await open(tester, const SlipsPage(key: ValueKey(2)), dark: true, small: true);
    await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -260));
    await settle(tester);
    await shoot(tester, 'slips_small');
    await open(tester, const SlipsPage(key: ValueKey(3)), given: (c) => c.outpass.all.clear());
    await shoot(tester, 'slips_empty');
  });

  testWidgets('stamp', (tester) async {
    await open(tester, const PassPage('op-3'));
    await shoot(tester, 'stamp_0');
    final pad = tester.getBottomRight(find.byType(StampTool)) - const Offset(66, 90);
    final finger = await tester.startGesture(pad);
    for (var i = 0; i < 14; i++) {
      await finger.moveBy(const Offset(-7, -26));
      await tester.pump(const Duration(milliseconds: 20));
    }
    for (var i = 0; i < 6; i++) {
      await finger.moveBy(const Offset(8, 0));
      await tester.pump(const Duration(milliseconds: 20));
    }
    await shoot(tester, 'stamp_1');
    await finger.up();
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    await shoot(tester, 'stamp_2');
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    await shoot(tester, 'stamp_3');
    await settle(tester, const Duration(seconds: 3));
    await shoot(tester, 'stamp_4');
    await open(tester, const PassPage('op-4', key: ValueKey(2)), dark: true, small: true);
    await shoot(tester, 'stamp_small');
  });

  testWidgets('pass', (tester) async {
    for (final id in ['op-2', 'op-5', 'op-8', 'op-1']) {
      await open(tester, PassPage(id, key: ValueKey(id)), dark: id == 'op-5');
      await shoot(tester, 'pass_$id');
    }
  });

  testWidgets('repairs', (tester) async {
    await open(tester, const RepairsPage());
    await shoot(tester, 'repairs_0');
    final at = tester.getTopLeft(find.byType(JobDeck)) + const Offset(120, 60);
    final finger = await tester.startGesture(at);
    for (var i = 0; i < 15; i++) {
      await finger.moveBy(const Offset(7, -15));
      await tester.pump(const Duration(milliseconds: 20));
    }
    await settle(tester, const Duration(milliseconds: 400));
    await shoot(tester, 'repairs_1');
    await finger.up();
    await settle(tester, const Duration(milliseconds: 700));
    await shoot(tester, 'repairs_2');
    await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -900));
    await settle(tester);
    await shoot(tester, 'repairs_3');
    await open(tester, const RepairsPage(key: ValueKey(2)), dark: true, small: true);
    await shoot(tester, 'repairs_small');
    await open(tester, const GivePage('jb-1'), dark: true);
    await shoot(tester, 'give_0');
    await open(tester, const GivePage('jb-3', key: ValueKey(2)));
    await shoot(tester, 'give_1');
    await open(tester, const RepairsPage(key: ValueKey(3)), given: (c) => c.jobs.all.clear());
    await shoot(tester, 'repairs_empty');
  });

  testWidgets('rooms', (tester) async {
    await open(tester, const RoomPage('206'));
    await shoot(tester, 'room_day');
    await open(tester, const RoomPage('508', key: ValueKey(1)), hour: 22, dark: true, small: true);
    await shoot(tester, 'room_small');
    await open(tester, const RoomPage('201', key: ValueKey(2)), hour: 18.33);
    await shoot(tester, 'room_late');
    await open(tester, const ResidentsPage());
    await shoot(tester, 'residents');
    await open(tester, const ResidentsPage(key: ValueKey(4)), dark: true, small: true);
    await shoot(tester, 'residents_small');
    await tester.enterText(find.byType(TextField), 'zzz');
    await settle(tester);
    await shoot(tester, 'residents_none');
    await open(tester, const WordForm());
    await shoot(tester, 'word');
  });
}
