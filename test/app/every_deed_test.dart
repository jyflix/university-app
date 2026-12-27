import 'package:campus/app/app.dart';
import 'package:campus/app/role_shell.dart';
import 'package:campus/core/core.dart';
import 'package:campus/features/shared/deeds.dart';
import 'package:campus/features/shared/places/search/search_page.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shots.dart';
import '../support/stage.dart';

/// Every action that the search offers can be carried out, and people find it
/// in their own words.
void main() {
  setUpAll(loadFonts);

  for (final role in Role.values) {
    testWidgets('as ${role.name}', (tester) async {
      usePhone(tester, size: const Size(360, 690), dpr: 1);
      final t = testCampus(role: role);
      await tester.pumpWidget(CampusApp(campus: t.campus, session: t.session, alive: false));
      await settle(tester, const Duration(milliseconds: 600));
      final shell = tester.element(find.byType(RoleShell));
      final nav = Navigator.of(shell);
      final deeds = [...LinkScope.maybeOf(shell)!.deeds, ...sharedDeeds(role)];
      final dead = <String>[];
      for (final d in deeds.where((d) => d.title != 'Sign out')) {
        d.go(shell);
        await settle(tester, const Duration(milliseconds: 800));
        nav.canPop() ? nav.popUntil((r) => r.isFirst) : dead.add(d.title);
        await settle(tester, const Duration(milliseconds: 600));
      }
      expect(dead, isEmpty, reason: 'These open nothing');
      expect(
        deeds.map((d) => d.title).toSet().length,
        deeds.length,
        reason: 'Two deeds have one name',
      );
    });
  }

  testWidgets('a whole sentence finds the thing to do', (tester) async {
    usePhone(tester, dpr: 1);
    final t = testCampus(role: Role.student);
    await tester.pumpWidget(CampusApp(campus: t.campus, session: t.session, alive: false));
    await settle(tester);
    final deeds = [
      ...LinkScope.maybeOf(tester.element(find.byType(RoleShell)))!.deeds,
      ...sharedDeeds(Role.student),
    ];
    String first(String asked) => answers(deeds, keywords(asked)).first.title;
    expect(
      {
        for (final s in [
          'My fan is broken',
          'the wifi does not work',
          'I feel sick',
          'I have a headache',
          'want to go home',
          'I am hungry',
          'where is the bus',
          'my parents are coming',
          'bonafide',
          'I lost my umbrella',
          'someone is following me, I am scared',
          'when is my next class',
          'pay the mess fee',
          'dark mode',
          'renew a book',
        ])
          s: first(s),
      },
      {
        'My fan is broken': 'Ask for a repair',
        'the wifi does not work': 'Ask for a repair',
        'I feel sick': 'See the doctor',
        'I have a headache': 'See the doctor',
        'want to go home': 'Ask for an outpass',
        'I am hungry': 'Order food',
        'where is the bus': 'Find my bus',
        'my parents are coming': 'Expect a visitor',
        'bonafide': 'Ask for a certificate',
        'I lost my umbrella': 'Look for something I lost',
        'someone is following me, I am scared': 'Get help now',
        'when is my next class': 'See my week',
        'pay the mess fee': 'See my bills',
        'dark mode': 'Change how the app looks',
        'renew a book': 'Find a book',
      },
    );
  });

  testWidgets('the search does it', (tester) async {
    usePhone(tester);
    final t = testCampus(role: Role.student);
    await tester.pumpWidget(
      RepaintBoundary(
        key: shotKey,
        child: CampusApp(campus: t.campus, session: t.session, alive: false),
      ),
    );
    await settle(tester);
    Navigator.of(tester.element(find.byType(RoleShell)))
        .push(MaterialPageRoute<void>(builder: (_) => const SearchPage()));
    await settle(tester);
    await shoot(tester, 'deeds_0', dpr: 2);
    await tester.enterText(find.byType(EditableText), 'my fan is broken');
    await settle(tester);
    await shoot(tester, 'deeds_1', dpr: 2);
    await tester.tap(find.text('Ask for a repair'));
    await tester.pump(const Duration(milliseconds: 180));
    await tester.pump(const Duration(milliseconds: 60));
    await shoot(tester, 'deeds_2', dpr: 2);
    await settle(tester);
    expect(find.text('What is broken?'), findsOneWidget);
  });
}
