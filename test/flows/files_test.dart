import 'package:campus/core/core.dart';
import 'package:campus/features/health/files/file_page.dart';
import 'package:campus/features/health/files/files_page.dart';
import 'package:campus/features/health/queue/queue_page.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shots.dart';
import '../support/stage.dart';

Future<Campus> _open(
  WidgetTester tester,
  Widget page, {
  double textScale = 1,
  Size size = const Size(390, 844),
}) async {
  usePhone(tester, size: size);
  final t = testCampus(role: Role.health);
  await tester.pumpWidget(
    stage(campus: t.campus, session: t.session, textScale: textScale, child: page),
  );
  await settle(tester);
  return t.campus;
}

Future<void> _tap(WidgetTester tester, Finder it) async {
  await tester.tap(it.last);
  await settle(tester);
}

/// The doctor finds a patient who comes without a booking in the drawer of
/// files, and takes them in.
void main() {
  setUpAll(loadFonts);

  testWidgets('whoever comes without a booking is found, taken in and called', (tester) async {
    final c = await _open(tester, const QueuePage());
    await _tap(tester, find.bySemanticsLabel('Find a file'));
    await tester.enterText(find.byType(EditableText), 'ira');
    await settle(tester);
    // Only names with a word that begins like this, not those that have it
    // somewhere in the middle.
    expect(find.textContaining('Chirag'), findsNothing);
    // The row already warns of the allergy.
    expect(find.text('Allergic to peanuts'), findsOneWidget);
    await _tap(tester, find.text('Ira Sen'));
    expect(find.byType(FilePage), findsOneWidget);
    expect(find.text('Earlier'), findsOneWidget);
    expect(find.text('Sunil Sen'), findsOneWidget);
    await _tap(tester, find.text('Take Ira in'));
    await _tap(tester, find.text('Feels dizzy'));
    await _tap(tester, find.text('Give them a token'));
    final v = c.health.openOf(Cast.student)!;
    expect((v.reason, v.status, v.token), ('Feels dizzy', VisitStatus.waiting, 11));
    // Ira hears it, the doctor who did it does not.
    expect(c.inbox.of(Cast.student).first.title, 'You have token 11');
    expect(
      c.inbox.of(Cast.byRole[Role.health]!).any((m) => m.link == AppLink(LinkKind.visit, v.id)),
      isFalse,
    );
    expect(find.byType(FilesPage), findsNothing);
    expect(find.text('Feels dizzy'), findsOneWidget);
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('the card number finds the folder too, and an open visit is not doubled', (
    tester,
  ) async {
    final c = await _open(tester, const FilesPage());
    final who = c.people.byId(c.health.queue.first.personId);
    await tester.enterText(find.byType(EditableText), who.cardNo.toLowerCase());
    await settle(tester);
    await _tap(tester, find.text(who.name));
    expect(find.text('Take ${who.first} in'), findsNothing);
    expect(find.text('On the bench, token ${c.health.queue.first.token}'), findsOneWidget);
  });

  testWidgets('a name nobody has leads back to everyone', (tester) async {
    await _open(tester, const FilesPage());
    await tester.enterText(find.byType(EditableText), 'Zzz');
    await settle(tester);
    expect(find.text('Nobody by that name'), findsOneWidget);
    await _tap(tester, find.text('Show everyone'));
    expect(find.text('Nobody by that name'), findsNothing);
    expect(tester.widget<EditableText>(find.byType(EditableText)).controller.text, isEmpty);
  });

  testWidgets('the drawer and a folder fit a small phone with large text', (tester) async {
    await _open(tester, const FilesPage(), size: const Size(320, 568), textScale: 1.6);
    await tester.drag(find.byType(CustomScrollView).last, const Offset(0, -900));
    await settle(tester);
    expect(tester.takeException(), isNull);
  });
}
