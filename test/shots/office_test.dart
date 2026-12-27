import 'package:campus/core/core.dart';
import 'package:campus/features/accounts/bills/bill_form.dart';
import 'package:campus/features/accounts/bills/bill_page.dart';
import 'package:campus/features/accounts/bills/bills_page.dart';
import 'package:campus/features/accounts/cash/cash_page.dart';
import 'package:campus/features/accounts/today/day_close_page.dart';
import 'package:campus/features/accounts/today/today_page.dart';
import 'package:campus/features/health/medicines/medicines_page.dart';
import 'package:campus/features/health/medicines/restock_page.dart';
import 'package:campus/features/health/queue/queue_page.dart';
import 'package:campus/features/health/visit/rest_moons.dart';
import 'package:campus/features/health/visit/thermometer.dart';
import 'package:campus/features/health/visit/visit_page.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shots.dart';
import '../support/stage.dart';

typedef _Set = ({Campus campus, Session session});

/// Sets [child] up on a phone and lets it settle.
Future<_Set> _open(
  WidgetTester tester,
  Role role,
  Widget child, {
  bool pushed = false,
  DateTime? at,
  Brightness look = Brightness.light,
  Size size = const Size(390, 844),
  double scale = 1,
  bool calm = false,
  void Function(Campus)? before,
}) async {
  await loadFonts();
  usePhone(tester, size: size);
  final t = testCampus(role: role, at: at);
  before?.call(t.campus);
  await tester.pumpWidget(
    stage(
      campus: t.campus,
      session: t.session,
      brightness: look,
      textScale: scale,
      calm: calm,
      child: pushed ? _pushed(child) : child,
    ),
  );
  await settle(tester);
  return t;
}

/// [page] with a page under it, so it has its back button.
Widget _pushed(Widget page) => Navigator(
  key: UniqueKey(),
  onGenerateInitialRoutes: (_, _) => [
    MaterialPageRoute<void>(builder: (_) => const SizedBox()),
    MaterialPageRoute<void>(builder: (_) => page),
  ],
);

Future<void> _run(WidgetTester tester, int ms) async {
  for (var t = 0; t < ms; t += 20) {
    await tester.pump(const Duration(milliseconds: 20));
  }
}

void _two(Campus c) {
  c.finance
    ..pay('iv-2', method: 'UPI')
    ..pay('iv-3', method: 'UPI');
}

DateTime _hour(int h, [int m = 0]) => DateTime(2026, 7, 14, h, m);

/// Pictures of the accounts desk and the clinic.
void main() {
  for (final (name, at, look, size, scale) in <(String, DateTime, Brightness, Size, double)>[
    ('noon', _hour(12), Brightness.light, const Size(390, 844), 1.0),
    ('morning', _hour(7), Brightness.light, const Size(390, 844), 1.0),
    ('dusk', _hour(18, 20), Brightness.light, const Size(390, 844), 1.0),
    ('night', _hour(23), Brightness.dark, const Size(390, 844), 1.0),
    ('small', _hour(10, 20), Brightness.light, const Size(360, 690), 1.3),
  ]) {
    testWidgets('jar $name', (tester) async {
      await _open(
        tester,
        Role.accounts,
        const AccountsToday(),
        at: at,
        look: look,
        size: size,
        scale: scale,
        before: _two,
      );
      await shoot(tester, 'jar_$name', dpr: 2);
    });
  }

  testWidgets('jar moves', (tester) async {
    final t = await _open(tester, Role.accounts, const AccountsToday());
    final g = await tester.startGesture(const Offset(220, 330));
    for (var i = 1; i <= 8; i++) {
      await g.moveBy(const Offset(11, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await shoot(tester, 'jar_push_1', dpr: 1.5);
    for (var i = 1; i <= 12; i++) {
      await g.moveBy(const Offset(-16, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await shoot(tester, 'jar_push_2', dpr: 1.5);
    await g.up();
    await _run(tester, 240);
    await shoot(tester, 'jar_push_3', dpr: 1.5);
    await _run(tester, 3600);
    t.campus.finance.pay('iv-2', method: 'UPI');
    await _run(tester, 460);
    await shoot(tester, 'jar_coin_1', dpr: 1.5);
    await _run(tester, 160);
    await shoot(tester, 'jar_coin_2', dpr: 1.5);
    await _run(tester, 400);
    await shoot(tester, 'jar_coin_3', dpr: 1.5);
    await _run(tester, 4000);
  });

  for (final (name, look, size, scale) in const [
    ('light', Brightness.light, Size(390, 1900), 1.0),
    ('dark', Brightness.dark, Size(390, 1900), 1.0),
    ('small', Brightness.light, Size(360, 2300), 1.3),
  ]) {
    testWidgets('accounts pages $name', (tester) async {
      Future<void> page(
        String what,
        Widget child, {
        bool pushed = true,
        Size? at,
        void Function(Campus)? before,
      }) async {
        await _open(
          tester,
          Role.accounts,
          child,
          pushed: pushed,
          look: look,
          size: at ?? size,
          scale: scale,
          before: before,
        );
        await shoot(tester, 'acc_${what}_$name', dpr: 1.5);
      }

      final phone = name == 'small' ? const Size(360, 690) : const Size(390, 844);
      await page('today', const AccountsToday(), pushed: false, before: _two);
      await page('bills', const BillsPage(), pushed: false, before: _two);
      await page('bill', const BillPage('iv-2'), at: phone);
      await page(
        'bill_paid',
        const BillPage('iv-2'),
        at: Size(phone.width, 1300),
        before: (c) {
          c.finance
            ..concede('iv-2', 1000, 'Scholarship')
            ..pay('iv-2', method: 'Cash');
        },
      );
      await page(
        'bill_less',
        const BillPage('iv-2'),
        at: phone,
        before: (c) => c.finance.concede('iv-2', 1000, 'Scholarship'),
      );
      await page('close', const DayClosePage(), at: phone, before: _two);
      await page('form', const BillForm(), at: phone);
      await page('cash', const CashPage('iv-2'), at: phone);
    });
  }

  testWidgets('accounts moments', (tester) async {
    Future<void> press(String text) async {
      await tester.tap(find.text(text).last);
      await tester.pump();
    }

    await _open(
      tester,
      Role.accounts,
      const AccountsToday(),
      size: const Size(390, 1100),
      before: _two,
    );
    await _run(tester, 5000);
    await shoot(tester, 'mo_today', dpr: 1.5);
    await press('Remind');
    await _run(tester, 1900);
    await shoot(tester, 'mo_letter', dpr: 1.5);
    await _run(tester, 1500);
    await press('Remind the other 10');
    await _run(tester, 640);
    await shoot(tester, 'mo_letters', dpr: 1.5);
    await _run(tester, 2500);
    await shoot(tester, 'mo_sent', dpr: 1.5);

    await _open(tester, Role.accounts, const CashPage('iv-2'), pushed: true);
    final g = await tester.startGesture(const Offset(32, 400));
    for (var i = 0; i < 14; i++) {
      await g.moveBy(const Offset(0, -12));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await shoot(tester, 'mo_cash_1', dpr: 1.5);
    await _run(tester, 300);
    await g.up();
    for (final (x, n) in const [(98.0, 9), (163.0, 14), (228.0, 3), (293.0, 2), (358.0, 5)]) {
      for (var i = 0; i < n; i++) {
        await tester.tapAt(Offset(x, 400));
        await tester.pump(const Duration(milliseconds: 40));
      }
    }
    await _run(tester, 600);
    await shoot(tester, 'mo_cash_2', dpr: 1.5);

    await _open(tester, Role.accounts, const BillPage('iv-2'), pushed: true);
    await press('Take some off');
    await settle(tester);
    await press('A quarter');
    await press('Scholarship');
    await settle(tester);
    await shoot(tester, 'mo_less', dpr: 1.5);

    await _open(tester, Role.accounts, const BillPage('iv-2'), pushed: true);
    await press('Take ₹9,800 in cash');
    await settle(tester);
    await press('Exactly ₹9,800');
    await settle(tester);
    await shoot(tester, 'mo_exact', dpr: 1.5);
    await press('Stamp it paid');
    for (final (i, ms) in const [660, 140, 1000, 700, 2600].indexed) {
      await _run(tester, ms);
      await shoot(tester, 'mo_paid_$i', dpr: 1.5);
    }

    await _open(tester, Role.accounts, const DayClosePage(), pushed: true, before: _two);
    await _run(tester, 1000);
    await press('Sign the roll');
    await _run(tester, 1500);
    await settle(tester);
    await shoot(tester, 'mo_closed', dpr: 1.5);
  });

  for (final (name, at, look, size, scale) in <(String, DateTime, Brightness, Size, double)>[
    ('noon', _hour(12), Brightness.light, const Size(390, 844), 1.0),
    ('morning', _hour(7), Brightness.light, const Size(390, 844), 1.0),
    ('dusk', _hour(18, 20), Brightness.light, const Size(390, 844), 1.0),
    ('night', _hour(23), Brightness.dark, const Size(390, 844), 1.0),
    ('small', _hour(10, 20), Brightness.light, const Size(360, 690), 1.3),
  ]) {
    testWidgets('room $name', (tester) async {
      await _open(
        tester,
        Role.health,
        const QueuePage(),
        at: at,
        look: look,
        size: size,
        scale: scale,
        before: name == 'noon' || name == 'night' ? _crowd : null,
      );
      await shoot(tester, 'room_$name', dpr: 2);
    });
  }

  testWidgets('room moves', (tester) async {
    final t = await _open(tester, Role.health, const QueuePage(), before: _crowd);
    final g = await tester.startGesture(const Offset(270, 300));
    for (var i = 1; i <= 5; i++) {
      await g.moveBy(const Offset(9, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await shoot(tester, 'room_go_0', dpr: 1.5);
    for (var i = 1; i <= 7; i++) {
      await g.moveBy(const Offset(9, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await g.up();
    expect(t.campus.health.inRoom?.id, 'vt-1');
    for (final (i, ms) in const [600, 700, 500, 500, 500, 1400].indexed) {
      await _run(tester, ms);
      await shoot(tester, 'room_go_${i + 1}', dpr: 1.5);
    }
    t.campus.health.finish('vt-1', note: 'Rest.');
    for (final (i, ms) in const [900, 800, 2200].indexed) {
      await _run(tester, ms);
      await shoot(tester, 'room_out_$i', dpr: 1.5);
    }
  });

  for (final (name, look, size, scale) in const [
    ('light', Brightness.light, Size(390, 1800), 1.0),
    ('dark', Brightness.dark, Size(390, 1800), 1.0),
    ('small', Brightness.light, Size(360, 2100), 1.3),
  ]) {
    testWidgets('health pages $name', (tester) async {
      Future<void> page(
        String what,
        Widget child, {
        bool pushed = true,
        Size? at,
        void Function(Campus)? before,
      }) async {
        await _open(
          tester,
          Role.health,
          child,
          pushed: pushed,
          look: look,
          size: at ?? size,
          scale: scale,
          before: before,
        );
        await shoot(tester, 'hea_${what}_$name', dpr: 1.5);
      }

      final phone = name == 'small' ? const Size(360, 690) : const Size(390, 844);
      await page('queue', const QueuePage(), pushed: false);
      await page('queue_in', const QueuePage(), pushed: false, before: (c) => c.health.callNext());
      await page('medicines', const MedicinesPage(), pushed: false, at: Size(phone.width, 1000));
      await page('restock', const RestockPage('Cetirizine 10'), at: phone);
      await page('waiting', const VisitPage('vt-2'), at: phone);
      await page(
        'empty',
        const QueuePage(),
        at: phone,
        before: (c) {
          for (final v in [...c.health.queue]) {
            c.health.cancel(v.id);
          }
        },
      );
      await page('done', const VisitPage('vt-6'), at: phone);
      await page('note', const VisitPage('vt-1'), at: phone, before: (c) => c.health.callNext());
    });
  }

  testWidgets('health moments', (tester) async {
    Future<void> press(String text) async {
      await tester.tap(find.text(text).last);
      await tester.pump();
      await _run(tester, 500);
    }

    const tall = Size(390, 1100);
    await _open(
      tester,
      Role.health,
      const VisitPage('vt-1'),
      pushed: true,
      size: tall,
      before: (c) => c.health..callNext(),
    );
    await tester.tapAt(tester.getTopLeft(find.byType(Thermometer)) + const Offset(210, 96));
    await _run(tester, 700);
    await shoot(tester, 'note_1', dpr: 1.5);
    await press('Next');
    await press('Throat is red');
    await press('Drink plenty of water');
    await shoot(tester, 'note_2', dpr: 1.5);
    await press('Next');
    await press('Cetirizine 10');
    await press('Amoxicillin 250');
    await shoot(tester, 'note_3', dpr: 1.5);
    await press('Next');
    await tester.tapAt(tester.getTopLeft(find.byType(RestMoons)) + const Offset(120, 36));
    await _run(tester, 700);
    await shoot(tester, 'note_4', dpr: 1.5);
    await press('Done');
    await _run(tester, 900);
    await shoot(tester, 'note_5', dpr: 1.5);
    await press('Sign and tear off');
    await _run(tester, 400);
    await shoot(tester, 'note_6', dpr: 1.5);
    await _run(tester, 2500);
    await shoot(tester, 'note_7', dpr: 1.5);

    late Visit v;
    await _open(
      tester,
      Role.health,
      Builder(builder: (_) => VisitPage(v.id)),
      pushed: true,
      size: tall,
      before: (c) {
        v = c.health.visit('vt-2');
        c.health.callNext(v.id);
      },
    );
    await press('Next');
    await press('Throat is red');
    await press('Next');
    await press('Cetirizine 10');
    await press('Amoxicillin 250');
    await shoot(tester, 'note_doubt', dpr: 1.5);

    await _open(tester, Role.health, const RestockPage('Ibuprofen 400'), pushed: true);
    final g = await tester.startGesture(const Offset(230, 330));
    await _run(tester, 1500);
    await shoot(tester, 'pour_1', dpr: 1.5);
    await _run(tester, 1500);
    await g.up();
    await _run(tester, 1800);
    await shoot(tester, 'pour_2', dpr: 1.5);
  });
}

void _crowd(Campus c) {
  c.health
    ..arrive('vt-3')
    ..arrive('vt-4');
}
