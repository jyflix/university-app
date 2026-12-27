import 'package:campus/core/core.dart';
import 'package:campus/features/admissions/admissions_module.dart';
import 'package:campus/features/admissions/counter/counter_page.dart';
import 'package:campus/features/admissions/counter/enquiry_form.dart';
import 'package:campus/features/admissions/file/file_page.dart';
import 'package:campus/features/admissions/file/offer_page.dart';
import 'package:campus/features/admissions/files/drawer.dart';
import 'package:campus/features/admissions/files/files_page.dart';
import 'package:campus/features/admissions/garden/garden_page.dart';
import 'package:campus/features/shared/applicants/words.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shots.dart';
import '../support/stage.dart';

/// The admission desk, from the first enquiry to the student number.
void main() {
  setUpAll(loadFonts);

  Future<Campus> open(
    WidgetTester tester,
    Widget page, {
    bool calm = false,
    Size size = const Size(390, 2600),
  }) async {
    usePhone(tester, size: size);
    final t = testCampus(role: Role.admissions);
    await tester.pumpWidget(stage(campus: t.campus, session: t.session, calm: calm, child: page));
    await settle(tester);
    return t.campus;
  }

  Future<void> tap(
    WidgetTester tester,
    Finder what, [
    Duration wait = const Duration(seconds: 2),
  ]) async {
    await tester.tap(what);
    await settle(tester, wait);
  }

  Future<void> pull(WidgetTester tester, String who) async {
    final g = await tester.startGesture(
      tester.getCenter(find.bySemanticsLabel(RegExp('^$who')).first),
    );
    for (var i = 0; i < 24; i++) {
      await g.moveBy(const Offset(0, -6));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await g.up();
    await settle(tester);
  }

  testWidgets('a plant pulled up moves its file on, one that lacks something stays', (
    tester,
  ) async {
    final campus = await open(tester, const GardenPage(), size: const Size(390, 844));
    final store = campus.admissions;
    await pull(tester, 'Vivek');
    expect(store.byId('ap-s17').stage, Stage.verified);
    expect(find.text('Needs an interview time'), findsWidgets);
    // Pulling up a sapling that is ready opens the letter.
    await pull(tester, 'Varun');
    expect(find.byType(OfferPage), findsOneWidget);
    expect(store.byId('ap-s16').stage, Stage.verified);
  });

  testWidgets('nobody gets an offer before the interview', (tester) async {
    final campus = await open(tester, const FilePage('ap-s18'));
    final a = campus.admissions.byId('ap-s18');
    expect(a.interviewAt!.isAfter(campus.clock.now), isTrue);
    expect(find.text('Write the offer'), findsNothing);
    await tester.tap(find.text('We have talked'));
    await settle(tester, const Duration(seconds: 1));
    expect(find.text('Write the offer'), findsOneWidget);
  });

  testWidgets('papers come in, the file is verified, an interview is set', (tester) async {
    final campus = await open(tester, const FilePage('ap-s13'));
    final a = campus.admissions.byId('ap-s13');
    expect(find.text('Remind Sumeet'), findsOneWidget);
    while (a.papersIn < 5) {
      await tap(tester, find.text('Receive').first);
    }
    // One can be taken out again, and then the file waits again.
    await tap(tester, find.text('Photo ID'));
    expect(a.papers['Photo ID'], isFalse);
    expect(find.text('Verify the papers'), findsNothing);
    await tap(tester, find.text('Photo ID'));
    await tap(tester, find.text('Verify the papers'), const Duration(seconds: 4));
    expect(a.stage, Stage.verified);
    await tap(tester, find.text('Find a time'));
    await tap(tester, find.textContaining('Set it for'));
    expect(a.interviewAt, DateTime(2026, 7, 15, 10));
    await tap(tester, find.text('Step back to sprout'), const Duration(seconds: 4));
    expect(a.stage, Stage.applied);
  });

  testWidgets('the offer is signed, folded and flies up to the registrar', (tester) async {
    final campus = await open(tester, const FilePage('ap-s16'), size: const Size(390, 844));
    await tap(tester, find.text('Write the offer'));
    expect(find.text('You have a place.'), findsOneWidget);
    await tap(tester, find.text('Sign it'), const Duration(seconds: 3));
    expect(campus.admissions.byId('ap-s16').atRegistrar, isFalse);
    await tap(tester, find.text('Send it to Vikram'), const Duration(seconds: 5));
    expect(campus.admissions.byId('ap-s16').atRegistrar, isTrue);
    expect(find.byType(OfferPage), findsNothing);
    expect(find.byType(Handoff), findsOneWidget);
    campus.admissions.sealOffer('ap-s16');
    await settle(tester);
    expect(find.text('Enrol Varun'), findsOneWidget);
  });

  testWidgets('enrolling prints a number and brings a student to campus', (tester) async {
    final campus = await open(tester, const FilePage('ap-s21'));
    final before = campus.people.students.length;
    final a = campus.admissions.byId('ap-s21');
    await tap(tester, find.text('Enrol Charu'), const Duration(seconds: 5));
    expect(a.stage, Stage.enrolled);
    expect(campus.people.students.length, before + 1);
    expect(find.text(a.admissionNo!), findsOneWidget);
    expect(find.text('Charu is on campus now'), findsOneWidget);
    expect(find.byType(Handoff), findsOneWidget);
  });

  testWidgets('calls, messages and notes are kept in the file', (tester) async {
    final campus = await open(tester, const FilePage('ap-s13'), calm: true);
    final a = campus.admissions.byId('ap-s13');
    await tap(tester, find.text('Call'), const Duration(seconds: 4));
    await tap(tester, find.text('Did not pick up'));
    expect(a.notes.first.text, 'Called, did not pick up.');
    await tap(tester, find.text('Write'));
    await tap(tester, find.text('How to find us'));
    expect(a.notes.first.text, 'Wrote: how to find us.');
    await tester.enterText(find.byType(TextField), 'Plays the tabla');
    await tester.pump();
    await tap(tester, find.bySemanticsLabel('Write it down'));
    expect(a.notes.first, (text: 'Plays the tabla', at: campus.clock.now));
    expect(find.text('Plays the tabla'), findsOneWidget);
    expect(find.text('Called, did not pick up.'), findsOneWidget);
    expect(find.text('14 Jul'), findsNWidgets(3));
    await tap(tester, find.text('Remind Sumeet'));
    expect(find.text('Reminded today'), findsOneWidget);
  });

  testWidgets('withdrawing asks first', (tester) async {
    final campus = await open(tester, const FilePage('ap-s13'));
    await tap(tester, find.text('Withdraw the application'));
    await tap(tester, find.text('Keep it'));
    expect(campus.admissions.byId('ap-s13').withdrawn, isFalse);
    await tap(tester, find.text('Withdraw the application'));
    await tap(tester, find.text('Withdraw it'));
    expect(campus.admissions.byId('ap-s13').withdrawn, isTrue);
    expect(find.text('Receive'), findsNothing);
    expect(find.text('Withdraw the application'), findsNothing);
  });

  testWidgets('the drawer searches and filters', (tester) async {
    await open(tester, const FilesPage(), size: const Size(390, 4200));
    expect(find.byType(DrawerFolder), findsNWidgets(26));
    expect(tester.widgetList<DrawerFolder>(find.byType(DrawerFolder)).first.a.need, isNotNull);
    await tap(tester, find.text('Stuck'));
    expect(
      tester.widgetList<DrawerFolder>(find.byType(DrawerFolder)).every((f) => f.a.need != null),
      isTrue,
    );
    await tap(tester, find.text('Stuck'));
    await tester.enterText(find.byType(TextField), 'gurl');
    await settle(tester);
    expect(find.byType(DrawerFolder), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'nobody at all');
    await settle(tester);
    await tap(tester, find.text('Show all files'));
    expect(find.byType(DrawerFolder), findsNWidgets(26));
    await tap(tester, find.text('Gurleen Kaur'));
    expect(find.byType(FilePage), findsOneWidget);
  });

  testWidgets('the counter calls, prints tokens and empties', (tester) async {
    final campus = await open(tester, const CounterPage());
    final store = campus.admissions;
    await tap(tester, find.text('Call number 24'), const Duration(seconds: 4));
    expect(store.serving, 24);
    expect(find.text('Find their file'), findsOneWidget);
    await tap(tester, find.bySemanticsLabel('Bell'), const Duration(seconds: 4));
    expect(store.serving, 25);
    await tap(tester, find.text('Done'));
    expect(find.text('At the counter'), findsNothing);
    await tap(tester, find.widgetWithText(ChoicePill, 'Fee question'), const Duration(seconds: 4));
    expect(store.counter.last, (28, 'Fee question'));
    while (store.counter.isNotEmpty) {
      store.callNext();
    }
    await settle(tester, const Duration(seconds: 5));
    expect(find.text('Nobody is waiting'), findsWidgets);
  });

  testWidgets('a new enquiry becomes a seed with a file', (tester) async {
    final campus = await open(tester, const EnquiryForm(), size: const Size(390, 1400));
    Future<void> write(String text, {String then = 'Next'}) async {
      await tester.enterText(find.byType(TextField), text);
      await settle(tester, const Duration(milliseconds: 600));
      await tap(tester, find.text(then));
    }

    await write('asmi rana');
    await tap(tester, find.text('B.Des Product Design'));
    await write('leh');
    await write('12200 55510');
    await tap(tester, find.text('Friend'));
    await write('82', then: 'Done');
    await tap(tester, find.text('Plant the seed'), const Duration(seconds: 5));
    final a = campus.admissions.all.first;
    expect(
      (a.name, a.programmeId, a.city, a.source, a.score, a.stage),
      ('Asmi Rana', 'des', 'Leh', 'Friend', 82, Stage.enquiry),
    );
    expect(find.byType(FilePage), findsOneWidget);
    expect(find.text('Take the application'), findsOneWidget);
  });

  testWidgets('links open files, and nothing else', (tester) async {
    late BuildContext here;
    await open(
      tester,
      Builder(
        builder: (context) {
          here = context;
          return const SizedBox();
        },
      ),
    );
    Widget? page(AppLink link) => admissionsModule.pageFor!(here, link);
    expect(page(const AppLink(LinkKind.applicant)), isA<FilesPage>());
    expect(page(const AppLink(LinkKind.applicant, 'ap-s3')), isA<FilePage>());
    expect(page(const AppLink(LinkKind.visitor)), isNull);
  });

  testWidgets('a file that is gone says so', (tester) async {
    await open(tester, const FilePage('ap-gone'));
    expect(find.text('This file is not in the drawer any more.'), findsOneWidget);
  });
}
