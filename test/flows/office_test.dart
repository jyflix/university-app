import 'dart:ui' show PictureRecorder;

import 'package:campus/core/core.dart';
import 'package:campus/features/accounts/accounts_module.dart';
import 'package:campus/features/accounts/bills/bill_form.dart';
import 'package:campus/features/accounts/bills/bill_page.dart';
import 'package:campus/features/accounts/bills/bills_page.dart';
import 'package:campus/features/accounts/cash/cash_count.dart';
import 'package:campus/features/accounts/cash/piles.dart';
import 'package:campus/features/accounts/jar/jar_scene.dart';
import 'package:campus/features/accounts/today/day_close_page.dart';
import 'package:campus/features/accounts/today/today_page.dart';
import 'package:campus/features/health/health_module.dart';
import 'package:campus/features/health/medicines/medicines_page.dart';
import 'package:campus/features/health/medicines/restock_page.dart';
import 'package:campus/features/health/queue/queue_page.dart';
import 'package:campus/features/health/room/room_scene.dart';
import 'package:campus/features/health/room/token_paper.dart';
import 'package:campus/features/health/visit/note_form.dart';
import 'package:campus/features/health/visit/rest_moons.dart';
import 'package:campus/features/health/visit/thermometer.dart';
import 'package:campus/features/health/visit/visit_page.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shots.dart';
import '../support/stage.dart';

/// Priya at the counter and Dr. Samuel in the clinic.
void main() {
  setUpAll(loadFonts);

  Future<Campus> open(
    WidgetTester tester,
    Role role,
    Widget page, {
    bool calm = false,
    Size size = const Size(390, 844),
    double scale = 1,
    void Function(Campus c)? set,
  }) async {
    usePhone(tester, size: size);
    final t = testCampus(role: role);
    set?.call(t.campus);
    final module = role == Role.accounts ? accountsModule : healthModule;
    await tester.pumpWidget(
      stage(
        campus: t.campus,
        session: t.session,
        calm: calm,
        textScale: scale,
        onLink: (context, link) {
          final to = module.pageFor!(context, link);
          if (to != null) context.push<void>(to);
        },
        child: page,
      ),
    );
    await settle(tester);
    return t.campus;
  }

  Future<void> tap(WidgetTester tester, Finder what, {int ms = 1000}) async {
    // Nobody scrolls for something they can see.
    if (what.hitTestable().evaluate().isEmpty) {
      await Scrollable.ensureVisible(tester.element(what), alignment: .4);
      await settle(tester, const Duration(milliseconds: 300));
    }
    await tester.tap(what);
    await settle(tester, Duration(milliseconds: ms));
  }

  Future<void> say(WidgetTester tester, String text, {int ms = 1000}) =>
      tap(tester, find.text(text).hitTestable().last, ms: ms);

  group('accounts', () {
    testWidgets('the jar takes in a payment while it is being pushed', (tester) async {
      final c = await open(tester, Role.accounts, const AccountsToday());
      expect(find.text('Nothing in yet'), findsWidgets);
      final finger = await tester.startGesture(
        tester.getTopLeft(find.byType(JarScene)) + const Offset(220, 330),
      );
      for (var i = 0; i < 12; i++) {
        await finger.moveBy(Offset(i < 6 ? 14 : -14, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      c.finance.pay('iv-2', method: 'UPI');
      await settle(tester);
      await finger.up();
      await settle(tester);
      expect(find.text('₹9,800 in today'), findsWidgets);
    });

    testWidgets('one reminder flies, then all the others', (tester) async {
      final c = await open(tester, Role.accounts, const AccountsToday());
      final late = c.finance.overdue;
      await tester.scrollUntilVisible(
        find.text('Remind all ${late.length}'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tap(tester, find.text('Remind').hitTestable().first, ms: 3200);
      expect(late.where((i) => i.remindedAt != null), hasLength(1));
      expect(find.text('Sent'), findsOneWidget);
      await say(tester, 'Remind the other ${late.length - 1}', ms: 2500);
      expect(late.where((i) => i.remindedAt == null), isEmpty);
      expect(find.text('Everyone who is late has a letter from today.'), findsOneWidget);
    });

    testWidgets('a bill is reduced, paid in cash and gets its receipt', (tester) async {
      final c = await open(tester, Role.accounts, const BillPage('iv-2'));
      await say(tester, 'Take some off');
      await say(tester, 'Half');
      await say(tester, 'Scholarship');
      await say(tester, 'Write it on the bill');
      expect(c.finance.byId('iv-2').amount, 4900);
      expect(c.finance.byId('iv-2').concessionReason, 'Scholarship');

      await say(tester, 'Take ₹4,900 in cash');
      final piles = tester.getRect(find.byType(CashPiles));
      Offset pile(int i) =>
          Offset(piles.left + piles.width * (i + .5) / CashCount.values.length, piles.bottom - 60);
      for (var i = 0; i < 10; i++) {
        await tester.tapAt(pile(0));
        await tester.pump(const Duration(milliseconds: 50));
      }
      await settle(tester, const Duration(seconds: 1));
      await say(tester, 'Give ₹100 back and stamp it', ms: 6000);
      expect(c.finance.byId('iv-2').status, InvoiceStatus.paid);
      expect(c.finance.byId('iv-2').method, 'Cash');
      expect(find.byType(ReceiptSlip), findsOneWidget);
    });

    testWidgets('a flick upwards never takes notes away', (tester) async {
      await open(tester, Role.accounts, const BillPage('iv-2'));
      await say(tester, 'Take ₹9,800 in cash');
      final piles = tester.getRect(find.byType(CashPiles));
      CashCount count() => tester.widget<CashPiles>(find.byType(CashPiles)).count;
      count().exact();
      // Now push the pile of tens up although nothing is missing any more.
      final finger = await tester.startGesture(
        Offset(piles.right - piles.width / CashCount.values.length / 2, piles.bottom - 40),
      );
      for (var i = 1; i <= 8; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        await finger.moveBy(const Offset(0, -10), timeStamp: Duration(milliseconds: 16 * i));
      }
      final pushed = count().of(10);
      expect(pushed, greaterThan(4));
      await finger.up(timeStamp: const Duration(milliseconds: 130));
      // Frame by frame, as on a phone.
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(count().of(10), pushed);
    });

    testWidgets('a bill that is a week late is not less than a week late', (tester) async {
      await open(
        tester,
        Role.accounts,
        const BillsPage(),
        set: (c) {
          c.finance.all.clear();
          for (final (title, days) in [('Six days', -6), ('Seven days', -7)]) {
            c.finance.raise(
              studentId: Cast.student,
              title: title,
              lines: const [InvoiceLine('Broken glass', 100)],
              due: dayPlus(c.clock.now, days),
            );
          }
        },
      );
      await say(tester, 'Late');
      final seen = [for (final e in find.byType(Text).evaluate()) (e.widget as Text).data ?? ''];
      final old = seen.indexOf('A week or more'), fresh = seen.indexOf('Less than a week');
      final bill = seen.indexWhere((t) => t.startsWith('Seven days'));
      expect((old >= 0, old < bill, bill < fresh), (true, true, true));
    });

    test('change is worked out in as few notes as possible', () {
      expect(CashCount.split(1880), {500: 3, 200: 1, 100: 1, 50: 1, 20: 1, 10: 1});
      final count = CashCount(1234)..exact();
      expect(count.total, 1240);
      expect(count.short, -6);
      expect(count.add(500, -9), -2);
    });

    testWidgets('a new bill reaches the student', (tester) async {
      final c = await open(tester, Role.accounts, const BillForm());
      await tester.enterText(find.byType(EditableText).first, 'Ira');
      await settle(tester, const Duration(milliseconds: 400));
      await say(tester, 'Ira Sen');
      await say(tester, 'Broken glassware', ms: 1400);
      final fields = find.byType(EditableText);
      await tester.enterText(fields.at(0), 'One flask');
      await tester.enterText(fields.at(1), '350');
      await settle(tester, const Duration(milliseconds: 400));
      await say(tester, 'Add this line');
      await say(tester, 'Next');
      await say(tester, '18');
      await say(tester, 'Done');
      await say(tester, 'Tear off and send', ms: 3500);
      final bill = c.finance.of(Cast.student).firstWhere((i) => i.title == 'Broken glassware');
      expect(bill.amount, 350);
      expect(find.byType(BillPage), findsOneWidget);
    });

    testWidgets('the ledger finds a bill whatever its state', (tester) async {
      await open(tester, Role.accounts, const BillsPage());
      await tester.enterText(find.byType(EditableText), 'Ira');
      await settle(tester);
      expect(find.text('Ira Sen'), findsNWidgets(3));
      await tester.enterText(find.byType(EditableText), 'nobody at all');
      await settle(tester);
      expect(find.text('No bill for “nobody at all”'), findsOneWidget);
    });

    testWidgets('the day roll is printed and signed', (tester) async {
      await open(
        tester,
        Role.accounts,
        const DayClosePage(),
        set: (c) => c.finance.pay('iv-3', method: 'UPI'),
      );
      await settle(tester, const Duration(seconds: 3));
      await say(tester, 'Sign the roll', ms: 3000);
      expect(find.text('The day is closed'), findsWidgets);
    });

    testWidgets('a closed day stays closed until more money comes in', (tester) async {
      final c = await open(
        tester,
        Role.accounts,
        const AccountsToday(),
        set: (c) => c.finance.pay('iv-3', method: 'UPI'),
      );
      await tester.tap(find.bySemanticsLabel('Till. Close the day'));
      await settle(tester, const Duration(seconds: 4));
      await say(tester, 'Sign the roll', ms: 3000);
      expect(
        c.inbox.of(Cast.admin).first.body,
        '₹2,500 from 1 payment. Priya Bansal signed the roll.',
      );
      await say(tester, 'Put it on the spike');
      expect(find.text('Closed at 10:20\u00A0am'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Till. See the day roll'));
      await settle(tester);
      expect(find.text('The day is closed'), findsWidgets);
      expect(find.text('Sign the roll'), findsNothing);
      expect(c.inbox.of(Cast.admin).where((i) => i.title == 'The day is closed'), hasLength(1));
      await tester.tap(find.byIcon(Icons.arrow_back_rounded).hitTestable().last);
      await settle(tester);
      c.clock.shift = const Duration(minutes: 5);
      c.finance.pay('iv-2', method: 'Cash');
      await settle(tester);
      expect(find.text('Closed at 10:20\u00A0am'), findsNothing);
      expect(find.bySemanticsLabel('Till. Close the day'), findsOneWidget);
    });

    testWidgets('a thumb on the jar scrolls the page', (tester) async {
      await open(tester, Role.accounts, const AccountsToday());
      final before = tester.getTopLeft(find.byType(JarScene)).dy;
      await tester.dragFrom(
        tester.getTopLeft(find.byType(JarScene)) + const Offset(220, 330),
        const Offset(0, -200),
      );
      await settle(tester);
      expect(tester.getTopLeft(find.byType(JarScene)).dy, lessThan(before - 50));
    });
  });

  group('health', () {
    testWidgets('pulling the door open calls the next person in', (tester) async {
      final c = await open(tester, Role.health, const QueuePage());
      final scene = tester.getTopLeft(find.byType(RoomScene));
      final small = await tester.startGesture(scene + const Offset(280, 300));
      for (var i = 0; i < 5; i++) {
        await small.moveBy(const Offset(9, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await small.up();
      await settle(tester);
      expect(c.health.inRoom, isNull, reason: 'a small pull is not a call');
      final finger = await tester.startGesture(scene + const Offset(120, 300));
      for (var i = 0; i < 14; i++) {
        await finger.moveBy(const Offset(-9, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await finger.up();
      expect(c.health.inRoom?.id, 'vt-1');
      await settle(tester, const Duration(seconds: 5));
      expect(find.text('Lakshmi is in'), findsWidgets);
      expect(find.text('Write the note'), findsOneWidget);
    });

    testWidgets('somebody on the bench can be asked about', (tester) async {
      await open(tester, Role.health, const QueuePage());
      await tester.tap(
        find.descendant(of: find.byType(RoomScene), matching: find.byType(SceneFigure)).at(1),
      );
      await settle(tester);
      expect(find.text('Token 8'), findsOneWidget);
      await say(tester, 'Call Neel in', ms: 6000);
      expect(find.text('Neel is in'), findsWidgets);
    });

    test('a token paper can be painted by the one who sits and by the one who comes in', () {
      final box = TokenBox(), canvas = Canvas(PictureRecorder());
      final waits = box.of(7, next: false);
      box.of(7, next: true)(canvas);
      waits(canvas);
      box.dispose();
    });

    testWidgets('a note with rest reaches everyone it says', (tester) async {
      final c = await open(tester, Role.health, const QueuePage(), set: (c) => c.health.callNext());
      final who = c.people.byId('s-9');
      await say(tester, 'Write the note');
      expect(find.byType(NoteForm), findsOneWidget);
      await settle(tester);
      await tester.tapAt(tester.getTopLeft(find.byType(Thermometer)) + const Offset(230, 96));
      await settle(tester);
      await say(tester, 'Next');
      await say(tester, 'Throat is red');
      await say(tester, 'Next');
      await tap(tester, find.text('Lozenges'));
      await say(tester, 'Next');
      await tester.ensureVisible(find.byType(RestMoons));
      await settle(tester, const Duration(milliseconds: 400));
      await tester.tapAt(tester.getTopLeft(find.byType(RestMoons)) + const Offset(75, 36));
      await settle(tester);
      await say(tester, 'Done');
      expect(find.text('3 people get this'), findsOneWidget);
      final before = c.inbox.unread(Cast.warden);
      await say(tester, 'Sign and tear off', ms: 3500);
      final v = c.health.visit('vt-1');
      expect(v.status, VisitStatus.done);
      expect(v.restDays, 2);
      expect(v.medicines, {'Lozenges': 'morning, noon and night'});
      expect(v.temperature, greaterThan(38));
      expect(c.health.shelf['Lozenges'], 27);
      expect(c.inbox.unread(Cast.warden), before + 1);
      expect(who.room, isNotNull);
      expect(find.byType(RestSlip), findsOneWidget);
    });

    testWidgets('an allergy has to be overruled', (tester) async {
      final c = await open(
        tester,
        Role.health,
        const QueuePage(),
        set: (c) {
          // Neel is waiting, and the shelf has what they must not take.
          c.health.callNext('vt-2');
        },
      );
      await say(tester, 'Write the note');
      await say(tester, 'Next');
      await say(tester, 'Throat is red');
      await say(tester, 'Next');
      await tap(tester, find.text('Amoxicillin 250').last);
      expect(find.text('Give it anyway'), findsOneWidget);
      await say(tester, 'Leave it');
      expect(find.text('Give it anyway'), findsNothing);
      expect(c.health.inRoom, isNotNull);
    });

    testWidgets('the note says how often, and what the chemist has', (tester) async {
      final c = await open(tester, Role.health, const QueuePage(), set: (c) => c.health.callNext());
      await say(tester, 'Write the note');
      for (final word in ['Next', 'Throat is red', 'Next']) {
        await say(tester, word);
      }
      await tap(tester, find.text('Cetirizine 10'));
      expect(find.text('Only 9 strips of Cetirizine 10 are left.'), findsOneWidget);
      await tap(tester, find.text('From the chemist'));
      await tap(tester, find.text('Eye drops').last);
      expect(find.text('Morning and night'), findsOneWidget);
      await tap(tester, find.bySemanticsLabel('Eye drops at noon'));
      await say(tester, 'Next');
      await tester.tapAt(tester.getTopLeft(find.byType(RestMoons)) + const Offset(75, 36));
      await settle(tester);
      await say(tester, 'Done');
      await say(tester, 'Sign and tear off', ms: 3500);
      final v = c.health.visit('vt-1');
      expect(v.medicines, {
        'Cetirizine 10': 'at night',
        'Eye drops': 'morning, noon and night, from the chemist',
      });
      expect(v.note, 'Throat is red.');
      expect(c.health.shelf['Cetirizine 10'], 8);
      expect(
        c.health.shelf.containsKey('Eye drops'),
        isFalse,
        reason: 'the chemist gives it out, not the shelf',
      );
    });

    testWidgets('a long pull opens the door by itself', (tester) async {
      final c = await open(tester, Role.health, const QueuePage());
      final finger = await tester.startGesture(
        tester.getTopLeft(find.byType(RoomScene)) + const Offset(280, 300),
      );
      for (var i = 0; i < 16 && c.health.inRoom == null; i++) {
        await finger.moveBy(const Offset(9, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(c.health.inRoom?.id, 'vt-1', reason: 'the finger is still down');
      await finger.up();
      await settle(tester, const Duration(seconds: 5));
      expect(find.text('Lakshmi is in'), findsWidgets);
    });

    testWidgets('pouring fills the shelf', (tester) async {
      final c = await open(tester, Role.health, const MedicinesPage());
      expect(find.text('Cetirizine 10 and Antiseptic are running low.'), findsOneWidget);
      await tap(tester, find.text('Cetirizine 10'));
      final finger = await tester.startGesture(
        tester.getTopLeft(find.byType(RestockPage)) + const Offset(200, 330),
      );
      for (var i = 0; i < 60; i++) {
        await tester.pump(const Duration(milliseconds: 30));
      }
      await finger.up();
      await say(tester, 'Add ten');
      final button = tester.widget<CampusButton>(
        find.byWidgetPredicate((w) => w is CampusButton && w.label.startsWith('Put ')),
      );
      await say(tester, button.label);
      expect(c.health.shelf['Cetirizine 10'], greaterThan(30));
      expect(find.text('Antiseptic is running low.'), findsOneWidget);
    });

    for (final calm in [false, true]) {
      testWidgets('a quick hand still counts right${calm ? ' without motion' : ''}', (
        tester,
      ) async {
        final c = await open(
          tester,
          Role.health,
          const MedicinesPage(),
          calm: calm,
          size: const Size(360, 640),
          scale: 1.3,
        );
        final had = c.health.shelf['Cetirizine 10']!;
        await tap(tester, find.text('Cetirizine 10'));
        num shown() => tester.widget<RollingNumber>(find.byType(RollingNumber).last).value;
        // One tap on the glass is one strip.
        await tester.tapAt(tester.getTopLeft(find.byType(RestockPage)) + const Offset(180, 330));
        await settle(tester);
        expect(shown(), had + 1);
        for (var i = 0; i < 2; i++) {
          await tester.tap(find.text('Add ten'));
          await tester.pump(const Duration(milliseconds: 60));
        }
        await settle(tester, const Duration(seconds: 2));
        expect(shown(), had + 21);
        await say(tester, 'Take them out');
        expect(shown(), had);
        // Whoever does not wait for the last one to fall has all ten as well.
        await tester.tap(find.text('Add ten'));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.tap(
          find.byWidgetPredicate((w) => w is CampusButton && w.label.startsWith('Put ')),
        );
        await settle(tester, const Duration(seconds: 3));
        expect(c.health.shelf['Cetirizine 10'], had + 10);
        expect(find.bySemanticsLabel(RegExp('^Cetirizine 10, ${had + 10} left')), findsOneWidget);
      });
    }

    testWidgets('somebody booked arrives, and somebody leaves the list', (tester) async {
      final c = await open(tester, Role.health, const VisitPage('vt-3'));
      await say(tester, 'They are here');
      expect(c.health.queue.map((v) => v.id), contains('vt-3'));
      await say(tester, 'Take off the list');
      expect(c.health.visit('vt-3').status, VisitStatus.cancelled);
    });
  });

  for (final (role, tabs) in [
    (Role.accounts, accountsModule.tabs),
    (Role.health, healthModule.tabs),
  ]) {
    testWidgets('$role works on a small phone, with large text, without motion', (tester) async {
      for (final tab in tabs) {
        await open(
          tester,
          role,
          Builder(builder: tab.builder),
          calm: true,
          size: const Size(360, 690),
          scale: 1.3,
        );
        await tester.drag(
          find.byType(Scrollable).first,
          const Offset(0, -900),
          warnIfMissed: false,
        );
        await settle(tester);
      }
    });
  }

  testWidgets('without motion a door still opens and a letter still goes', (tester) async {
    var c = await open(tester, Role.health, const QueuePage(), calm: true);
    await say(tester, 'Next, please');
    expect(c.health.inRoom?.id, 'vt-1');
    c = await open(tester, Role.accounts, const BillPage('iv-2'), calm: true);
    await say(tester, 'Remind Sunil');
    expect(c.finance.byId('iv-2').remindedAt, isNotNull);
    await say(tester, 'Take ₹9,800 in cash');
    await say(tester, 'Exactly ₹9,800');
    await say(tester, 'Stamp it paid');
    expect(find.byType(ReceiptSlip), findsOneWidget);
  });
}
