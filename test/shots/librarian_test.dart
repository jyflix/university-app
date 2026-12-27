import 'package:campus/core/core.dart';
import 'package:campus/features/librarian/back/take_back_page.dart';
import 'package:campus/features/librarian/desk/desk_page.dart';
import 'package:campus/features/librarian/lend/lend_page.dart';
import 'package:campus/features/librarian/lend/scan_page.dart';
import 'package:campus/features/librarian/loan/loan_page.dart';
import 'package:campus/features/librarian/room/room_page.dart';
import 'package:campus/features/librarian/scene/issue_desk.dart';
import 'package:campus/features/librarian/shelves/add_book_page.dart';
import 'package:campus/features/librarian/shelves/book_page.dart';
import 'package:campus/features/librarian/shelves/shelves_page.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shots.dart';
import '../support/stage.dart';

const _small = Size(360, 690);

/// Pictures of every librarian page, and of the two gestures frame by frame.
void main() {
  setUpAll(loadFonts);

  Future<Campus> open(
    WidgetTester tester,
    Widget Function(Campus c) page, {
    DateTime? at,
    Brightness look = Brightness.light,
    Size size = const Size(390, 844),
    double scale = 1,
    bool calm = false,
    void Function(Campus c)? first,
  }) async {
    usePhone(tester, size: size);
    final t = testCampus(role: Role.librarian, at: at);
    first?.call(t.campus);
    await tester.pumpWidget(
      stage(
        campus: t.campus,
        session: t.session,
        brightness: look,
        textScale: scale,
        calm: calm,
        child: Navigator(
          onGenerateInitialRoutes: (_, _) => [
            MaterialPageRoute<void>(builder: (_) => const SizedBox()),
            MaterialPageRoute<void>(builder: (_) => page(t.campus)),
          ],
        ),
      ),
    );
    await settle(tester);
    return t.campus;
  }

  Future<void> down(WidgetTester tester, double by) async {
    await tester.dragFrom(const Offset(8, 560), Offset(0, -by));
    await settle(tester);
  }

  void quiet(Campus c) {
    c.library.holds.clear();
    c.library.loans.clear();
  }

  for (final (name, at, look, size, scale) in [
    ('morning', DateTime(2026, 7, 14, 7), Brightness.light, const Size(390, 844), 1.0),
    ('day', DateTime(2026, 7, 14, 12), Brightness.light, const Size(390, 844), 1.0),
    ('dusk', DateTime(2026, 7, 14, 18, 20), Brightness.light, const Size(390, 844), 1.0),
    ('night', DateTime(2026, 7, 14, 23), Brightness.dark, const Size(390, 844), 1.0),
    ('small', null, Brightness.light, _small, 1.3),
  ]) {
    testWidgets('desk $name', (tester) async {
      await open(tester, (_) => const DeskPage(), at: at, look: look, size: size, scale: scale);
      await shoot(tester, 'desk_$name');
      await down(tester, 480);
      await shoot(tester, 'desk_${name}_2');
    });
  }

  testWidgets('desk quiet', (tester) async {
    await open(tester, (_) => const DeskPage(), first: quiet, at: DateTime(2026, 7, 14, 9));
    await shoot(tester, 'desk_quiet');
  });

  testWidgets('desk late', (tester) async {
    await open(
      tester,
      (_) => const DeskPage(),
      look: Brightness.dark,
      first: (c) {
        c.library.holds.clear();
        c.library.loans.removeWhere((l) => l.id == 'ln-1');
      },
    );
    await shoot(tester, 'desk_late');
  });

  final pages = <String, Widget Function(Campus c)>{
    'lend': (_) => const LendPage(),
    'lend_ready': (c) => LendPage(who: c.people.byId('s-12'), book: c.library.book('b7')),
    'lend_no': (c) => LendPage(who: c.people.byId('s-12'), book: c.library.book('b4')),
    'scan': (_) => const ScanPage(),
    'take': (_) => const TakeBackPage(),
    'take_late': (c) => TakeBackPage(loan: c.library.loan('ln-6')),
    'loan': (_) => const LoanPage('ln-1'),
    'loan_late': (_) => const LoanPage('ln-6'),
    'loan_back': (_) => const LoanPage('ln-11'),
    'shelves': (_) => const ShelvesPage(),
    'book': (_) => const BookPage('b16'),
    'book_long': (_) => const BookPage('b4'),
    'book_free': (_) => const BookPage('b6'),
    'add': (_) => const AddBookPage(),
    'room': (_) => const RoomPage(),
  };
  for (final MapEntry(key: name, value: page) in pages.entries) {
    testWidgets('page $name', (tester) async {
      await open(tester, page);
      await shoot(tester, '${name}_a');
      await down(tester, 420);
      await shoot(tester, '${name}_a2');
    });
    testWidgets('dark $name', (tester) async {
      await open(
        tester,
        page,
        look: Brightness.dark,
        size: _small,
        scale: 1.3,
        at: DateTime(2026, 7, 14, 21, 20),
        calm: true,
      );
      await shoot(tester, '${name}_b');
      await down(tester, 420);
      await shoot(tester, '${name}_b2');
    });
  }

  for (final (name, look, size, scale) in [
    ('light', Brightness.light, const Size(390, 844), 1.0),
    ('dark', Brightness.dark, _small, 1.3),
  ]) {
    testWidgets('states $name', (tester) async {
      await open(tester, (_) => const BookPage('b4'), look: look, size: size, scale: scale);
      await tester.tap(find.text('Put someone in the queue'));
      await settle(tester);
      await shoot(tester, 'state_queue_$name');
      await tester.tap(find.text('Juhi').last);
      await settle(tester);
      await down(tester, 420);
      await shoot(tester, 'state_queued_$name');
      await tester.pumpWidget(const SizedBox());
      await open(
        tester,
        (_) => const DeskPage(),
        look: look,
        size: size,
        scale: scale,
        first: (c) {
          for (final (i, b) in const ['b6', 'b7', 'b9', 'b10', 'b12'].indexed) {
            c.library.issue(b, 's-${12 + i}')?.dueAt = DateTime(2026, 7, 16 + i);
          }
        },
      );
      final all = find.textContaining(RegExp(r'^Show all \d+$'));
      for (var i = 0; i < 12 && all.evaluate().isEmpty; i++) {
        await down(tester, 300);
      }
      await Scrollable.ensureVisible(tester.element(all.last), alignment: .8);
      await settle(tester);
      await shoot(tester, 'state_due_$name');
      await tester.tap(all.last);
      await settle(tester);
      await shoot(tester, 'state_due_all_$name');
      await tester.pumpWidget(const SizedBox());
      await open(
        tester,
        (_) => const RoomPage(),
        look: look,
        size: size,
        scale: scale,
        first: (c) => c.library.seats.clear(),
      );
      await down(tester, 1200);
      await tester.tap(find.text('Lights out'));
      await settle(tester, const Duration(seconds: 4));
      await tester.dragFrom(const Offset(8, 300), const Offset(0, 1500));
      await settle(tester);
      await shoot(tester, 'state_room_shut_$name');
    });
  }

  for (final (name, hours) in [('lend', 10), ('back', 21)]) {
    testWidgets('act $name', (tester) async {
      final c = await open(
        tester,
        (_) => const DeskPage(),
        at: DateTime(2026, 7, 14, hours, 20),
        first: (c) => name == 'back' ? c.library.holds.clear() : null,
      );
      expect(c.library.openLoans, isNotEmpty);
      tester.state<IssueDeskState>(find.byType(IssueDesk)).act().ignore();
      await tester.pump();
      for (var ms = 0; ms < 5000; ms += 20) {
        await tester.pump(const Duration(milliseconds: 20));
        if (const {400, 700, 940, 1100, 1500, 2100, 2400, 2700, 3000, 3600, 4400}.contains(ms)) {
          await shoot(tester, 'act_${name}_$ms', dpr: 1.2);
        }
      }
    });
  }
}
