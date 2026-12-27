import 'package:campus/core/core.dart';
import 'package:campus/features/admissions/counter/counter_page.dart';
import 'package:campus/features/admissions/counter/enquiry_form.dart';
import 'package:campus/features/admissions/file/file_page.dart';
import 'package:campus/features/admissions/file/offer_page.dart';
import 'package:campus/features/admissions/files/files_page.dart';
import 'package:campus/features/admissions/garden/garden_page.dart';
import 'package:campus/features/shared/applicants/plant_brush.dart';
import 'package:campus/features/shared/applicants/plant_look.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shots.dart';
import '../support/stage.dart';

/// Pictures of the admission desk.
void main() {
  setUpAll(loadFonts);

  for (final (name, hour, b, size, scale) in [
    ('morning', 7.0, Brightness.light, const Size(390, 844), 1.0),
    ('noon', 12.0, Brightness.light, const Size(390, 1700), 1.0),
    ('dusk', 18.33, Brightness.light, const Size(390, 844), 1.0),
    ('night', 23.0, Brightness.dark, const Size(390, 1700), 1.0),
    ('dark_noon', 12.0, Brightness.dark, const Size(390, 844), 1.0),
    ('small', 10.5, Brightness.light, const Size(360, 690), 1.3),
  ]) {
    testWidgets('garden $name', (tester) async {
      usePhone(tester, size: size);
      final t = testCampus(
        role: Role.admissions,
        at: DateTime(2026, 7, 14).add(Duration(minutes: (hour * 60).round())),
      );
      await tester.pumpWidget(
        stage(
          campus: t.campus,
          session: t.session,
          brightness: b,
          textScale: scale,
          child: const GardenPage(),
        ),
      );
      await settle(tester);
      await shoot(tester, 'garden_$name');
    });
  }

  for (final (name, id, hour, b, size, scale) in [
    ('sprout', 'ap-s13', 10.3, Brightness.light, const Size(390, 1900), 1.0),
    ('sapling', 'ap-s17', 18.33, Brightness.dark, const Size(390, 1900), 1.0),
    ('flower', 'ap-s24', 23.0, Brightness.light, const Size(390, 1900), 1.0),
    ('small', 'ap-s5', 12.0, Brightness.light, const Size(360, 690), 1.3),
    ('small_long', 'ap-s5', 7.0, Brightness.dark, const Size(360, 2300), 1.3),
  ]) {
    testWidgets('file $name', (tester) async {
      usePhone(tester, size: size);
      final t = testCampus(
        role: Role.admissions,
        at: DateTime(2026, 7, 14).add(Duration(minutes: (hour * 60).round())),
      );
      for (final (n, day) in const [
        ('Called, will send it this week.', 10),
        ('Has a cousin in second year and would like to live in the same hostel', 13),
        ('Reminded about 4 papers.', 14),
      ]) {
        t.campus.admissions.byId(id).notes.insert(0, (text: n, at: DateTime(2026, 7, day, 9)));
      }
      await tester.pumpWidget(
        stage(
          campus: t.campus,
          session: t.session,
          brightness: b,
          textScale: scale,
          child: FilePage(id, spot: name == 'sapling' ? FileSpot.interview : null),
        ),
      );
      await settle(tester);
      await shoot(tester, 'file_$name', dpr: 1.5);
    });
  }

  for (final (name, page, hour, b, size, scale, calm) in [
    ('files', const FilesPage(), 10.3, Brightness.light, const Size(390, 1400), 1.0, false),
    (
      'files_dark',
      const FilesPage(programmeId: 'des'),
      10.3,
      Brightness.dark,
      const Size(390, 844),
      1.0,
      false,
    ),
    (
      'files_small',
      const FilesPage(stuck: true),
      10.3,
      Brightness.light,
      const Size(360, 690),
      1.3,
      false,
    ),
    ('counter', const CounterPage(), 10.3, Brightness.light, const Size(390, 1400), 1.0, false),
    (
      'counter_dusk',
      const CounterPage(),
      18.33,
      Brightness.light,
      const Size(390, 844),
      1.0,
      false,
    ),
    ('counter_dark', const CounterPage(), 23.0, Brightness.dark, const Size(390, 844), 1.0, false),
    ('counter_small', const CounterPage(), 7.0, Brightness.light, const Size(360, 690), 1.3, true),
  ]) {
    testWidgets('list $name', (tester) async {
      usePhone(tester, size: size);
      final t = testCampus(
        role: Role.admissions,
        at: DateTime(2026, 7, 14).add(Duration(minutes: (hour * 60).round())),
      );
      t.campus.admissions.withdraw('ap-s2');
      await tester.pumpWidget(
        stage(
          campus: t.campus,
          session: t.session,
          brightness: b,
          textScale: scale,
          calm: calm,
          child: page,
        ),
      );
      await settle(tester);
      await shoot(tester, 'list_$name', dpr: 1.5);
    });
  }

  for (final (name, b, size, scale) in [
    ('light', Brightness.light, const Size(390, 844), 1.0),
    ('dark', Brightness.dark, const Size(390, 844), 1.0),
    ('small', Brightness.light, const Size(360, 690), 1.3),
  ]) {
    testWidgets('sheets $name', (tester) async {
      usePhone(tester, size: size);
      final t = testCampus(role: Role.admissions);
      Future<void> open(Widget page) async {
        await tester.pumpWidget(
          stage(campus: t.campus, session: t.session, brightness: b, textScale: scale, child: page),
        );
        await settle(tester);
      }

      await open(const FilePage('ap-s21'));
      await tester.tap(find.text('Call'));
      await settle(tester, const Duration(seconds: 4));
      await shoot(tester, 'sheet_${name}_call', dpr: 1.3);
      await tester.tap(find.text('Hang up'));
      await settle(tester);
      await tester.tap(find.text('Write'));
      await settle(tester);
      await shoot(tester, 'sheet_${name}_write', dpr: 1.3);
      await tester.pumpWidget(const SizedBox());
      t.campus.admissions.withdraw('ap-s13');
      await open(const FilePage('ap-s13'));
      await shoot(tester, 'sheet_${name}_withdrawn', dpr: 1.3);
      await tester.pumpWidget(const SizedBox());
      await open(const OfferPage('ap-s16'));
      await tester.tap(find.text('Sign it'));
      await settle(tester, const Duration(seconds: 3));
      await shoot(tester, 'sheet_${name}_offer', dpr: 1.3);
      await tester.pumpWidget(const SizedBox());
      await open(const FilePage('ap-gone'));
      await shoot(tester, 'sheet_${name}_gone', dpr: 1.3);
      await tester.pumpWidget(const SizedBox());
      for (final a in [...t.campus.admissions.all]) {
        if (!a.withdrawn) t.campus.admissions.withdraw(a.id);
      }
      await open(const GardenPage());
      await shoot(tester, 'sheet_${name}_empty', dpr: 1.3);
    });
  }

  testWidgets('water', (tester) async {
    usePhone(tester);
    final t = testCampus(role: Role.admissions);
    await tester.pumpWidget(
      stage(campus: t.campus, session: t.session, child: const FilePage('ap-s13')),
    );
    await settle(tester);
    await tester.tap(find.text('Remind Sumeet'));
    var ms = 0;
    for (final to in const [500, 1000, 1600]) {
      for (; ms < to; ms += 20) {
        await tester.pump(const Duration(milliseconds: 20));
      }
      await shoot(tester, 'water_$to', dpr: 1.3);
    }
    final a = t.campus.admissions.enquire(
      name: 'Asmi Rana',
      programmeId: 'des',
      city: 'Leh',
      phone: '',
      source: 'Friend',
    );
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      stage(campus: t.campus, session: t.session, child: FilePage(a.id, fresh: true)),
    );
    ms = 0;
    for (final to in const [300, 600, 2000]) {
      for (; ms < to; ms += 20) {
        await tester.pump(const Duration(milliseconds: 20));
      }
      await shoot(tester, 'water_z$to', dpr: 1.3);
    }
  });

  testWidgets('call next', (tester) async {
    usePhone(tester);
    final t = testCampus(role: Role.admissions);
    await tester.pumpWidget(
      stage(campus: t.campus, session: t.session, child: const CounterPage()),
    );
    await settle(tester);
    await tester.tap(find.text('Call number 24'));
    var ms = 0;
    for (final to in const [160, 320, 700, 2600]) {
      for (; ms < to; ms += 20) {
        await tester.pump(const Duration(milliseconds: 20));
      }
      await shoot(tester, 'call_${to.toString().padLeft(4, '0')}', dpr: 1.4);
    }
    for (var i = 0; i < 6; i++) {
      t.campus.admissions.takeToken('New enquiry');
    }
    await settle(tester, const Duration(milliseconds: 800));
    await shoot(tester, 'call_crowd_0', dpr: 1.4);
    await settle(tester, const Duration(seconds: 6));
    await shoot(tester, 'call_crowd_1', dpr: 1.4);
    for (var i = 0; i < 9; i++) {
      t.campus.admissions.callNext();
    }
    await settle(tester, const Duration(seconds: 6));
    await shoot(tester, 'call_empty', dpr: 1.4);
  });

  testWidgets('enquiry', (tester) async {
    usePhone(tester);
    final t = testCampus(role: Role.admissions);
    await tester.pumpWidget(
      stage(campus: t.campus, session: t.session, child: const EnquiryForm()),
    );
    await settle(tester);
    await shoot(tester, 'enquiry_0', dpr: 1.4);
    await tester.enterText(find.byType(TextField), 'asmi rana');
    await settle(tester);
    await tester.tap(find.text('Next'));
    await settle(tester);
    await shoot(tester, 'enquiry_1', dpr: 1.4);
  });

  testWidgets('offer', (tester) async {
    usePhone(tester);
    final t = testCampus(role: Role.admissions);
    await tester.pumpWidget(
      stage(campus: t.campus, session: t.session, child: const FilePage('ap-s16')),
    );
    await settle(tester);
    await tester.tap(find.text('Write the offer'));
    await settle(tester);
    await shoot(tester, 'offer_0', dpr: 1.4);
    await tester.tap(find.text('Sign it'));
    await settle(tester, const Duration(seconds: 3));
    await shoot(tester, 'offer_1', dpr: 1.4);
    await tester.tap(find.text('Send it to Vikram'));
    await settle(tester, const Duration(milliseconds: 700));
    await shoot(tester, 'offer_2', dpr: 1.4);
    await settle(tester, const Duration(milliseconds: 1000));
    await shoot(tester, 'offer_3', dpr: 1.4);
    await settle(tester, const Duration(milliseconds: 3000));
    await shoot(tester, 'offer_4', dpr: 1.4);
    expect(find.byType(OfferPage), findsNothing);
  });

  testWidgets('papers', (tester) async {
    usePhone(tester, size: const Size(390, 1500));
    final t = testCampus(role: Role.admissions);
    await tester.pumpWidget(
      stage(campus: t.campus, session: t.session, child: const FilePage('ap-s13')),
    );
    for (var i = 0; i < 28; i++) {
      await tester.pump(const Duration(milliseconds: 25));
    }
    await shoot(tester, 'papers_0', dpr: 1.2);
    await settle(tester);
    await tester.tap(find.text('Receive').first);
    for (final (i, ms) in const [240, 200, 120, 160, 500].indexed) {
      for (var at = 0; at < ms; at += 20) {
        await tester.pump(const Duration(milliseconds: 20));
      }
      await shoot(tester, 'papers_${i + 1}', dpr: 1.2);
    }
  });

  testWidgets('growing', (tester) async {
    usePhone(tester);
    final t = testCampus(role: Role.admissions);
    await tester.pumpWidget(stage(campus: t.campus, session: t.session, child: const GardenPage()));
    await settle(tester);
    Future<void> film(String name, List<int> at) async {
      var ms = 0;
      for (final to in at) {
        for (; ms < to; ms += 20) {
          await tester.pump(const Duration(milliseconds: 20));
        }
        await shoot(tester, 'grow_${name}_${to.toString().padLeft(4, '0')}', dpr: 1.4);
      }
    }

    Finder pot(String name) => find.bySemanticsLabel(RegExp('^$name'));
    // A plant whose file still lacks something.
    var g = await tester.startGesture(tester.getCenter(pot('Vivek')));
    for (var i = 0; i < 12; i++) {
      await g.moveBy(const Offset(0, -6));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await film('blocked', [300]);
    await g.up();
    await film('shake', [200, 420]);
    // A plant that is ready for the next step.
    g = await tester.startGesture(tester.getCenter(pot('Varun')));
    for (var i = 0; i < 6; i++) {
      await g.moveBy(const Offset(0, -6));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await film('pull', [40]);
    for (var i = 0; i < 5; i++) {
      await g.moveBy(const Offset(0, -6));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await g.up();
    // An offer is signed first, so the letter opens and the plant stays small.
    await film('offer', [160, 700]);
    Navigator.of(tester.element(find.byType(OfferPage))).pop();
    await settle(tester);
    // One whose papers are all in grows by itself.
    for (final paper in t.campus.admissions.byId('ap-s15').papers.keys.toList()) {
      t.campus.admissions.setPaper('ap-s15', paper, received: true);
    }
    await tester.pump();
    g = await tester.startGesture(tester.getCenter(pot('Utkarsh')));
    for (var i = 0; i < 12; i++) {
      await g.moveBy(const Offset(0, -6));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await g.up();
    await film('sapling', [160, 700, 1200, 2400]);
    expect(t.campus.admissions.byId('ap-s15').stage, Stage.verified);
    t.campus.admissions.advance('ap-s22');
    await film('bloom', [300, 700, 1000, 1600, 3200]);
    t.campus.admissions.enquire(
      name: 'Asmi Rana',
      programmeId: 'des',
      city: 'Leh',
      phone: '',
      source: 'Friend',
    );
    await tester.tap(find.text('Seeds'));
    await film('seed', [700, 1100, 2000]);
  });

  testWidgets('plants', (tester) async {
    usePhone(tester, size: const Size(900, 1000), dpr: 2);
    final t = testCampus(role: Role.admissions);
    await tester.pumpWidget(
      stage(
        campus: t.campus,
        session: t.session,
        child: ColoredBox(
          color: const Color(0xFFBFE3E8),
          child: LivePaint(of: 1, (canvas, size, time) {
            for (final (row, id) in const ['cse', 'ece', 'des', 'eco', 'bio'].indexed) {
              for (var i = 0; i < 11; i++) {
                final look = PlantLook.seeded(id, row * 77 + i * 13);
                final g = i < 9 ? i * .5 : (i == 9 ? 2.0 : 4.0);
                canvas
                  ..save()
                  ..translate(46 + i * 80.0, 155 + row * 195.0);
                paintPlant(canvas, look, g, light: (c) => c, droop: i > 8 ? .7 : 0);
                paintPot(canvas, look, light: (c) => c);
                canvas.restore();
              }
            }
          }),
        ),
      ),
    );
    await settle(tester);
    await shoot(tester, 'plants');
  });
}
