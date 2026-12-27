import 'package:campus/core/core.dart';
import 'package:campus/features/shared/places/places.dart';
import 'package:campus/features/student/errands/errands.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shots.dart';
import '../support/stage.dart';

/// Opens whatever a link leads to, the way the app shell does.
class Opens extends StatelessWidget {
  const Opens(this.link, {super.key});
  final AppLink link;

  @override
  Widget build(BuildContext context) => (errandsPage(context, link) ?? placesPage(context, link))!;
}

/// A phone to take pictures of: the name for the file, the time on campus, light
/// or dark, the size of the screen and the scale of the text.
typedef Look = (String name, DateTime at, Brightness brightness, Size size, double scale);

final _day = DateTime(2026, 7, 14, 10, 20);
final _night = DateTime(2026, 7, 14, 21, 40);
const _phone = Size(390, 844), _small = Size(360, 690);

/// Pictures of the library, the bus and the registrar, as the student sees them.
void main() {
  Future<({Campus campus, Session session})> open(
    WidgetTester tester,
    AppLink link,
    Look look, {
    bool calm = false,
    void Function(Campus)? before,
  }) async {
    await loadFonts();
    usePhone(tester, size: look.$4);
    final t = testCampus(role: Role.student, at: look.$2);
    before?.call(t.campus);
    await tester.pumpWidget(
      stage(
        campus: t.campus,
        session: t.session,
        brightness: look.$3,
        textScale: look.$5,
        calm: calm,
        child: Opens(link),
      ),
    );
    await settle(tester, const Duration(seconds: 1));
    return t;
  }

  /// Takes a picture at each of the times [at], in milliseconds from now. The
  /// animations run on in small steps in between.
  Future<void> frames(WidgetTester tester, String name, List<int> at) async {
    var t = 0;
    for (final ms in at) {
      while (t < ms) {
        await tester.pump(const Duration(milliseconds: 20));
        t += 20;
      }
      await shoot(tester, '${name}_${ms.toString().padLeft(4, '0')}', dpr: 1);
    }
  }

  for (final look in <Look>[
    ('day', _day, Brightness.light, _phone, 1),
    ('night', _night, Brightness.dark, _phone, 1),
    ('small', _day, Brightness.light, _small, 1.3),
  ]) {
    testWidgets('shelf ${look.$1}', (tester) async {
      await open(tester, const AppLink(LinkKind.loan), look);
      await shoot(tester, 'shelf_${look.$1}', dpr: 2);
      await tester.drag(find.byType(SingleChildScrollView).first, const Offset(-430, 0));
      await settle(tester);
      await shoot(tester, 'shelf_${look.$1}_b', dpr: 2);
      await tester.drag(find.byType(SingleChildScrollView).first, const Offset(-600, 0));
      await settle(tester);
      await shoot(tester, 'shelf_${look.$1}_c', dpr: 2);
    });
  }

  testWidgets('pull', (tester) async {
    await open(tester, const AppLink(LinkKind.loan), ('day', _day, Brightness.light, _phone, 1));
    final spine = find.bySemanticsLabel(RegExp('Introduction to Algorithms, Cormen'));
    final g = await tester.startGesture(tester.getCenter(spine));
    for (var i = 0; i < 9; i++) {
      await g.moveBy(const Offset(0, 9));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await shoot(tester, 'pull_held', dpr: 1);
    await g.up();
    await frames(tester, 'pull', [120, 260, 400, 560, 1200]);
    await tester.tap(find.text('Put it back'));
    await frames(tester, 'back', [160, 340, 700]);
  });

  testWidgets('library page', (tester) async {
    for (final look in <Look>[
      ('day', _day, Brightness.light, const Size(390, 1900), 1),
      ('night', _night, Brightness.dark, const Size(390, 1900), 1),
      ('small', _day, Brightness.light, const Size(360, 2200), 1.3),
    ]) {
      await open(tester, const AppLink(LinkKind.loan), look);
      await shoot(tester, 'library_${look.$1}', dpr: 1.3);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('search', (tester) async {
    for (final look in <Look>[
      ('day', _day, Brightness.light, _phone, 1),
      ('small', _day, Brightness.dark, _small, 1.3),
    ]) {
      await open(tester, const AppLink(LinkKind.loan), look);
      await tester.tap(find.byIcon(Icons.search_rounded).first);
      await settle(tester, const Duration(milliseconds: 600));
      await tester.enterText(find.byType(TextField), 'mathematics');
      await settle(tester);
      await shoot(tester, 'search_${look.$1}', dpr: 1.2);
      await tester.enterText(find.byType(TextField), 'zebra');
      await settle(tester);
      await shoot(tester, 'search_none_${look.$1}', dpr: 1.2);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('book', (tester) async {
    for (final look in <Look>[
      ('day', _day, Brightness.light, _phone, 1),
      ('small', _day, Brightness.dark, _small, 1.3),
    ]) {
      final t = await open(tester, const AppLink(LinkKind.loan), look);
      for (final (title, name) in const [
        ('Structure and Interpretation of Computer Programs', 'out'),
        ('Computer Organization and Design', 'in'),
      ]) {
        tester.semantics.tap(find.semantics.byLabel(RegExp('^$title')));
        await settle(tester);
        await shoot(tester, 'book_${name}_${look.$1}', dpr: 1.2);
        await tester.tap(
          find.text(name == 'out' ? 'Join the queue' : 'Keep it for me'),
          warnIfMissed: false,
        );
        await settle(tester);
        await shoot(tester, 'book_${name}_held_${look.$1}', dpr: 1.2);
        await tester.tapAt(const Offset(20, 100));
        await settle(tester);
      }
      expect(t.campus.library.holds.where((h) => h.personId == Cast.student).length, 2);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('loan', (tester) async {
    final t = await open(tester, const AppLink(LinkKind.loan, 'ln-1'), (
      'day',
      _day,
      Brightness.light,
      _phone,
      1,
    ));
    await shoot(tester, 'loan_0', dpr: 1);
    await tester.tap(find.textContaining('Renew until'));
    await tester.pump();
    await tester.pump();
    await frames(tester, 'loan_stamp', [120, 200, 260, 700]);
    expect(t.campus.library.loan('ln-1').renewals, 1);
    await tester.pumpWidget(const SizedBox());
    await open(tester, const AppLink(LinkKind.loan, 'ln-3'), (
      'small',
      _night,
      Brightness.dark,
      _small,
      1.3,
    ));
    await shoot(tester, 'loan_late', dpr: 1);
  });

  testWidgets('seat', (tester) async {
    await open(tester, const AppLink(LinkKind.loan), (
      'day',
      _day,
      Brightness.light,
      const Size(390, 1900),
      1,
    ));
    await tester.tap(find.bySemanticsLabel('Seat C1, free'));
    await frames(tester, 'seat', [100, 1000]);
  });

  testWidgets('road', (tester) async {
    void drive(Campus c, {int leg = 1, double by = .4}) {
      c.transit.start('r-lake');
      for (var i = 0; i < leg; i++) {
        c.transit.arrive('r-lake');
      }
      c.transit.roll('r-lake', by);
    }

    for (final (name, look, id, before) in <(String, Look, String?, void Function(Campus)?)>[
      ('day', ('', _day, Brightness.light, _phone, 1), null, drive),
      ('dusk', ('', DateTime(2026, 7, 14, 18, 25), Brightness.light, _phone, 1), 'r-town', null),
      ('night', ('', _night, Brightness.dark, _phone, 1), null, (c) => drive(c, leg: 3, by: .5)),
      ('small', ('', _day, Brightness.light, _small, 1.3), 'r-station', null),
      ('parked', ('', _day, Brightness.dark, _phone, 1), null, null),
      (
        'end',
        ('', DateTime(2026, 7, 14, 17, 10), Brightness.light, _phone, 1),
        null,
        (c) {
          drive(c, leg: 4, by: .6);
          c.transit.board('r-lake', Cast.student, on: true);
        },
      ),
      (
        'station',
        ('', _day, Brightness.light, _phone, 1),
        'r-station',
        (c) => c.transit
          ..arrive('r-station')
          ..arrive('r-station')
          ..roll('r-station', .7),
      ),
    ]) {
      await open(tester, AppLink(LinkKind.trip, id), look, before: before);
      await shoot(tester, 'road_$name', dpr: 2);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('bus sheet', (tester) async {
    for (final look in <Look>[
      ('day', _day, Brightness.light, _phone, 1),
      ('small', _day, Brightness.dark, _small, 1.3),
    ]) {
      final t = await open(tester, const AppLink(LinkKind.trip, 'r-town'), look);
      await tester.tap(find.text('I am on this bus'));
      await settle(tester, const Duration(milliseconds: 800));
      await shoot(tester, 'bus_on_${look.$1}', dpr: 1.2);
      expect(t.campus.transit.trip('r-town').onBoard, contains(Cast.student));
      await settle(tester, const Duration(seconds: 5));
      await tester.drag(find.text('Your stop'), const Offset(0, -500));
      await settle(tester);
      await shoot(tester, 'bus_sheet_${look.$1}', dpr: 1.2);
      await tester.drag(find.text('Your stop'), const Offset(0, -500));
      await settle(tester);
      await tester.tap(find.byIcon(Icons.call_rounded));
      await settle(tester);
      await shoot(tester, 'bus_call_${look.$1}', dpr: 1.2);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('papers', (tester) async {
    for (final look in <Look>[
      ('day', _day, Brightness.light, _phone, 1),
      ('night', _night, Brightness.dark, _phone, 1),
      ('small', _day, Brightness.light, _small, 1.3),
    ]) {
      final n = look.$1;
      late String asked, refused;
      await open(
        tester,
        const AppLink(LinkKind.paper),
        look,
        before: (c) {
          asked = c.papers.ask(Cast.student, PaperKind.transcript, 'Applying for a job').id;
          refused = c.papers
              .ask(
                Cast.student,
                PaperKind.nameChange,
                'It should read Ira Banerji, as on the passport.',
              )
              .id;
          c.papers.decide(refused, seal: false);
        },
      );
      await shoot(tester, 'papers_$n', dpr: 1.4);
      await tester.pumpWidget(const SizedBox());
      final t = await open(tester, const AppLink(LinkKind.paper, 'pp-3'), look);
      await settle(tester);
      await shoot(tester, 'paper_sealed_$n', dpr: 1.4);
      final g = await tester.startGesture(tester.getCenter(find.byType(PaperSlip)));
      for (var i = 0; i < 10; i++) {
        await g.moveBy(const Offset(12, -5));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await shoot(tester, 'paper_tilt_$n', dpr: 1.4);
      await g.up();
      await settle(tester);
      expect(t.campus.papers.byId('pp-3').status, PaperStatus.sealed);
      await tester.pumpWidget(const SizedBox());
      for (final (id, shot) in [(true, 'asked'), (false, 'refused')]) {
        await open(
          tester,
          AppLink(LinkKind.paper, id ? asked : refused),
          look,
          before: (c) {
            c.papers.ask(Cast.student, PaperKind.transcript, 'Applying for a job');
            c.papers.ask(
              Cast.student,
              PaperKind.nameChange,
              'It should read Ira Banerji, as on the passport.',
            );
            c.papers.decide(refused, seal: false);
          },
        );
        await shoot(tester, 'paper_${shot}_$n', dpr: 1.4);
        await tester.pumpWidget(const SizedBox());
      }
    }
  });

  testWidgets('paper forms', (tester) async {
    for (final (pad, look) in <(String, Look)>[
      ('Transcript', ('day', _day, Brightness.light, _phone, 1)),
      ('Name correction', ('small', _day, Brightness.dark, _small, 1.3)),
    ]) {
      await open(tester, const AppLink(LinkKind.paper), look);
      await tester.ensureVisible(find.text(pad).first);
      await tester.tap(find.text(pad).first);
      await settle(tester);
      await shoot(tester, 'paper_form_${look.$1}', dpr: 1.4);
      await tester.pumpWidget(const SizedBox());
    }
    await open(tester, const AppLink(LinkKind.paper, 'pp-3'), (
      'day',
      _day,
      Brightness.light,
      _phone,
      1,
    ));
    await tester.pumpWidget(const SizedBox());
    await loadFonts();
    final t = testCampus(role: Role.student, at: _day);
    await tester.pumpWidget(
      stage(
        campus: t.campus,
        session: t.session,
        child: const Opens(AppLink(LinkKind.paper, 'pp-3')),
      ),
    );
    await frames(tester, 'unfold', [120, 300, 460, 620]);
  });

  testWidgets('edges', (tester) async {
    final evening = DateTime(2026, 7, 14, 18, 40), dawn = DateTime(2026, 7, 14, 6, 10);
    void bare(Campus c) {
      c.library.loans.removeWhere((l) => l.personId == Cast.student);
      c.papers.all.clear();
    }

    for (final (name, link, at, before) in <(String, AppLink, DateTime, void Function(Campus)?)>[
      ('library_evening', const AppLink(LinkKind.loan), evening, null),
      ('library_bare', const AppLink(LinkKind.loan), dawn, bare),
      ('papers_bare', const AppLink(LinkKind.paper), _day, bare),
      ('road_dawn', const AppLink(LinkKind.trip, 'r-station'), dawn, null),
      (
        'road_over',
        const AppLink(LinkKind.trip, 'r-town'),
        evening,
        (c) {
          while (c.transit.trip('r-town').status == TripStatus.running) {
            c.transit.arrive('r-town');
          }
        },
      ),
    ]) {
      await open(tester, link, (name, at, Brightness.light, _phone, 1), calm: true, before: before);
      await shoot(tester, 'edge_$name', dpr: 1.4);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('glide', (tester) async {
    final t = await open(tester, const AppLink(LinkKind.trip, 'r-town'), (
      'day',
      _day,
      Brightness.light,
      _phone,
      1,
    ));
    for (var i = 0; i < 4; i++) {
      t.campus.transit.roll('r-town', .3);
      await settle(tester, const Duration(milliseconds: 3000));
      if (t.campus.transit.trip('r-town').legProgress >= 1) t.campus.transit.arrive('r-town');
      await shoot(tester, 'glide_$i', dpr: 1);
    }
  });
}
