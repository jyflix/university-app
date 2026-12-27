import 'package:campus/core/core.dart';
import 'package:campus/features/warden/house/house_page.dart';
import 'package:campus/features/warden/house/house_view.dart';
import 'package:campus/features/warden/repairs/crew_scene.dart';
import 'package:campus/features/warden/repairs/give_page.dart';
import 'package:campus/features/warden/repairs/job_deck.dart';
import 'package:campus/features/warden/repairs/repairs_page.dart';
import 'package:campus/features/warden/rooms/residents_page.dart';
import 'package:campus/features/warden/rooms/room_page.dart';
import 'package:campus/features/warden/slips/pass_page.dart';
import 'package:campus/features/warden/slips/pass_paper.dart';
import 'package:campus/features/warden/slips/slips_page.dart';
import 'package:campus/features/warden/slips/stamp_tool.dart';
import 'package:campus/features/warden/word/word_form.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shots.dart';
import '../support/stage.dart';

/// The warden: the house with its windows, the roll call, the slips and the
/// repairs.
void main() {
  setUpAll(loadFonts);

  Future<Campus> open(
    WidgetTester tester,
    Widget page, {
    int hour = 10,
    bool calm = false,
    Size size = const Size(390, 844),
    double scale = 1,
    void Function(BuildContext, AppLink)? onLink,
  }) async {
    usePhone(tester, size: size);
    final t = testCampus(role: Role.warden, at: DateTime(2026, 7, 14, hour, 20));
    await tester.pumpWidget(
      stage(
        campus: t.campus,
        session: t.session,
        calm: calm,
        textScale: scale,
        onLink: onLink,
        child: page,
      ),
    );
    await settle(tester, const Duration(seconds: 2));
    return t.campus;
  }

  Offset window(WidgetTester tester, int floor, int index) {
    final view = find.byType(HouseView).last;
    return tester.getTopLeft(view) +
        tester.widget<HouseView>(view).layout.window(floor, index).center;
  }

  /// Carries something from [from] to [to] and lets go there.
  Future<void> carry(WidgetTester tester, Offset from, Offset to) async {
    final finger = await tester.startGesture(from);
    for (var i = 1; i <= 16; i++) {
      await finger.moveTo(Offset.lerp(from, to, i / 16)!);
      await tester.pump(const Duration(milliseconds: 20));
    }
    await finger.up();
    await settle(tester, const Duration(seconds: 2));
  }

  Offset stampOf(WidgetTester tester) =>
      tester.getBottomRight(find.byType(StampTool)) - const Offset(66, 90);

  group('the house', () {
    testWidgets('a tap on a window opens that room', (tester) async {
      await open(tester, const HousePage());
      await tester.tapAt(window(tester, 3, 3));
      await settle(tester, const Duration(seconds: 3));
      expect(find.byType(RoomPage), findsOneWidget);
      expect(find.text('Room 304'), findsWidgets);
    });

    testWidgets('roll call: a sweep counts a floor, buttons count the rest, good night closes it', (
      tester,
    ) async {
      final c = await open(tester, const HousePage(), hour: 21);
      await tester.tap(find.text('Start roll call'));
      await settle(tester, const Duration(seconds: 3));
      int counted() => c.hostel.residents.where((p) => c.hostel.rollOf(p.id) != null).length;
      expect(counted(), 0);
      final finger = await tester.startGesture(window(tester, 2, 0));
      for (var i = 1; i < 8; i++) {
        await finger.moveTo(window(tester, 2, i));
        await tester.pump(const Duration(milliseconds: 40));
      }
      await finger.up();
      await settle(tester);
      final floor = [
        for (final p in c.hostel.residents)
          if (p.room!.startsWith('2') && c.hostel.presenceOf(p.id) == Presence.room) p,
      ];
      expect(floor, isNotEmpty);
      expect({
        for (final p in floor)
          if (c.hostel.rollOf(p.id) != true) p.room,
      }, isEmpty);
      expect(counted(), greaterThanOrEqualTo(floor.length));

      await tester.tap(find.text('Everyone who is in'));
      await settle(tester);
      expect(
        c.hostel.residents
            .where((p) => c.hostel.presenceOf(p.id) == Presence.room)
            .every((p) => c.hostel.rollOf(p.id)!),
        isTrue,
      );
      await tester.tap(find.textContaining('as not in'));
      await settle(tester);
      expect(c.hostel.rollClosedAt, isNull);
      await tester.tap(find.text('Good night'));
      await settle(tester, const Duration(seconds: 5));
      expect(c.hostel.rollClosedAt, isNotNull);
      expect(find.text('Open as security'), findsOneWidget);
    });

    testWidgets('residents are found by room number', (tester) async {
      await open(tester, const ResidentsPage());
      await tester.enterText(find.byType(TextField), '304');
      await settle(tester);
      expect(find.text('Gautam Saxena'), findsOneWidget);
      expect(find.text('Tara Bose'), findsNothing);
      await tester.enterText(find.byType(TextField), 'zzz');
      await settle(tester);
      await tester.tap(find.text('Show everyone'));
      await settle(tester);
      expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, isEmpty);
      expect(find.text('Tara Bose'), findsOneWidget);
    });

    testWidgets('a room is found from the picture without hitting its window', (tester) async {
      await open(tester, const HousePage());
      await tester.tap(find.bySemanticsLabel('Find a room or a name'));
      await settle(tester);
      expect(find.byType(ResidentsPage), findsOneWidget);
    });

    testWidgets('a word to the house reaches students and guardians', (tester) async {
      final c = await open(tester, const WordForm());
      final before = c.board.notices.length;
      await tester.tap(find.text('No water from 11 to 1'));
      await settle(tester);
      await tester.tap(find.text('Next'));
      await settle(tester);
      await tester.tap(find.text('The whole house'));
      await settle(tester);
      await tester.tap(find.text('Students and guardians'));
      await settle(tester, const Duration(seconds: 2));
      await tester.tap(find.text('Tell the house'));
      await settle(tester, const Duration(seconds: 4));
      expect(c.board.notices, hasLength(before + 1));
      final post = c.board.notices.firstWhere((n) => n.title == 'No water from 11 to 1');
      expect(post.audience, containsAll([Role.student, Role.guardian]));
    });
  });

  group('slips', () {
    testWidgets('the stamp prints where it was let go', (tester) async {
      final c = await open(tester, const PassPage('op-3'));
      final paper = tester.getRect(find.byType(PassPaper));
      final from = stampOf(tester);
      await carry(tester, from, paper.center);
      expect(c.outpass.byId('op-3').status, PassStatus.approved);
      final first = tester.getCenter(find.byType(InkPrint));
      expect(paper.inflate(10).contains(first), isTrue);
      expect(find.text('Leena may go'), findsOneWidget);

      await open(tester, const PassPage('op-3', key: ValueKey(2)));
      await carry(tester, stampOf(tester), paper.center - const Offset(60, 80));
      final second = tester.getCenter(find.byType(InkPrint));
      expect(second.dx, lessThan(first.dx - 30));
      expect(second.dy, lessThan(first.dy - 40));
    });

    testWidgets('the student sees the stamp in the same place', (tester) async {
      Offset share(Type paper, Type ink) {
        final area = tester.getRect(find.byType(paper)),
            at = tester.getCenter(find.byType(ink)) - area.topLeft;
        return Offset(at.dx / area.width, at.dy);
      }

      final c = await open(tester, const PassPage('op-3'));
      final paper = tester.getRect(find.byType(PassPaper));
      await carry(
        tester,
        stampOf(tester),
        paper.topLeft + Offset(paper.width * .3, paper.height * .4),
      );
      final here = share(PassPaper, InkPrint);
      await open(tester, SingleChildScrollView(child: OutpassSlip(c.outpass.byId('op-3'))));
      final there = share(OutpassSlip, RubberStamp);
      expect((there - here).distance, lessThan(12));
    });

    testWidgets('a stamp let go beside the slip goes back to its pad', (tester) async {
      final c = await open(tester, const PassPage('op-3'));
      await carry(tester, stampOf(tester), stampOf(tester) + const Offset(-120, 20));
      expect(c.outpass.byId('op-3').status, PassStatus.consented);
    });

    for (final calm in [false, true]) {
      testWidgets('the button stamps too${calm ? ', without motion' : ''}', (tester) async {
        final c = await open(
          tester,
          const PassPage('op-4'),
          calm: calm,
          size: const Size(360, 690),
          scale: 1.3,
        );
        await tester.tap(find.text('Stamp it'));
        await settle(tester, const Duration(seconds: 3));
        expect(c.outpass.byId('op-4').status, PassStatus.approved);
        expect(find.byType(InkPrint), findsOneWidget);
      });
    }

    testWidgets('declining needs a reason, which the student can read', (tester) async {
      final c = await open(tester, const PassPage('op-3'));
      await tester.tap(find.text('Not this time'));
      await settle(tester);
      await tester.tap(find.text('Send it back'));
      await settle(tester);
      expect(c.outpass.byId('op-3').status, PassStatus.consented);
      await tester.tap(find.text('There is a test that day'));
      await settle(tester);
      await tester.tap(find.text('Send it back'));
      await settle(tester, const Duration(seconds: 2));
      final pass = c.outpass.byId('op-3');
      expect(pass.status, PassStatus.declined);
      expect(pass.declinedBy, Role.warden);
      expect(pass.declineReason, 'There is a test that day');
      expect(find.text('Declined'), findsWidgets);
    });

    testWidgets('the book can be narrowed to one kind', (tester) async {
      final opened = <AppLink>[];
      await open(
        tester,
        const SlipsPage(),
        size: const Size(500, 1600),
        onLink: (_, link) => opened.add(link),
      );
      expect(find.text('Manav Ghosh, 301'), findsOneWidget);
      await tester.tap(find.text('Back'));
      await settle(tester);
      expect(find.text('Manav Ghosh, 301'), findsNothing);
      await tester.tap(find.text('Ira Sen, 206').first);
      await settle(tester);
      expect(opened.single.kind, LinkKind.outpass);
    });
  });

  group('repairs', () {
    testWidgets('a card pulled up to somebody is theirs', (tester) async {
      final c = await open(tester, const RepairsPage());
      final crew = crewOf(c);
      final scene = tester.getRect(find.byType(CrewScene));
      final card = tester.getTopLeft(find.byType(JobDeck)) + const Offset(120, 60);
      await carry(tester, card, Offset(scene.left + scene.width * .75, scene.bottom - 120));
      expect(c.jobs.withStatus(JobStatus.raised), hasLength(1));
      expect(c.jobs.byId('jb-2').assigneeId, crew[1].id);
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('a card let go too early falls back', (tester) async {
      final c = await open(tester, const RepairsPage());
      final card = tester.getTopLeft(find.byType(JobDeck)) + const Offset(120, 60);
      await carry(tester, card, card + const Offset(20, 40));
      expect(c.jobs.withStatus(JobStatus.raised), hasLength(2));
    });

    testWidgets('the house comes first, the other buildings stand apart', (tester) async {
      final c = await open(tester, const RepairsPage(), size: const Size(390, 2400));
      final library = tester.getTopLeft(find.text('Reading lamp out')).dy;
      expect(library, greaterThan(tester.getTopLeft(find.text('Elsewhere on campus')).dy));
      expect(
        tester.getTopLeft(find.text('Fan makes a grinding noise')).dy,
        lessThan(tester.getTopLeft(find.text('The crew')).dy),
      );
      // A new job from another building also waits for somebody to do it, but comes
      // after those of the warden's own house.
      final far = c.jobs.raise(
        kind: JobKind.furniture,
        title: 'Loose rail',
        detail: 'By the steps.',
        place: 'Banyan Block',
        placeId: 'banyan',
        by: Cast.teacher,
      );
      await settle(tester);
      expect(find.text('3 new cards'), findsWidgets);
      expect(tester.widget<JobDeck>(find.byType(JobDeck)).jobs.last.id, far.id);
    });

    testWidgets('one card: urgent, to Suraj, then to somebody else', (tester) async {
      final c = await open(tester, const GivePage('jb-1'));
      final crew = crewOf(c);
      await tester.tap(find.text('Urgent'));
      await settle(tester);
      await tester.tap(find.text('Give to ${crew[0].first}'));
      await settle(tester, const Duration(seconds: 2));
      expect(c.jobs.byId('jb-1').assigneeId, crew[0].id);
      expect(c.jobs.byId('jb-1').urgent, isTrue);
      expect(find.text('${crew[0].first} has it'), findsWidgets);
      await tester.ensureVisible(find.text('Give it to someone else'));
      await settle(tester);
      await tester.tap(find.text('Give it to someone else'));
      await settle(tester);
      await tester.ensureVisible(find.text('Give to ${crew[1].first}'));
      await settle(tester);
      await tester.tap(find.text('Give to ${crew[1].first}'));
      await settle(tester, const Duration(seconds: 2));
      expect(c.jobs.byId('jb-1').assigneeId, crew[1].id);
    });
  });
}
