import 'package:campus/app/app.dart';
import 'package:campus/app/role_shell.dart';
import 'package:campus/core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shots.dart';
import '../support/stage.dart';

void main() {
  setUpAll(loadFonts);

  testWidgets('news drops in, except about the page already open', (tester) async {
    usePhone(tester, dpr: 1);
    final (:campus, :session) = testCampus(role: Role.student);
    await tester.pumpWidget(CampusApp(campus: campus, session: session, alive: false));
    await settle(tester);

    final pass = campus.outpass.all.firstWhere((p) => p.studentId == session.me.id);
    final link = AppLink(LinkKind.outpass, pass.id);
    void news(String title) => campus.inbox.send(
      to: session.me.id,
      title: title,
      body: 'Now',
      glyph: InboxGlyph.pass,
      link: link,
    );

    news('First');
    await settle(tester, const Duration(milliseconds: 600));
    expect(find.text('First'), findsOneWidget);
    await settle(tester, const Duration(seconds: 6));

    tester.element(find.byType(RoleShell)).openLink(link);
    await settle(tester);
    news('Second');
    await settle(tester, const Duration(milliseconds: 600));
    expect(find.text('Second'), findsNothing);
    expect(campus.inbox.of(session.me.id).firstWhere((i) => i.title == 'Second').read, isTrue);
  });

  testWidgets('one message makes room for the next, and can be pushed away', (tester) async {
    usePhone(tester, dpr: 1);
    final (:campus, :session) = testCampus(role: Role.student);
    await tester.pumpWidget(CampusApp(campus: campus, session: session, alive: false));
    await settle(tester);
    final shell = tester.element(find.byType(RoleShell));
    double top(String text) => tester.getTopLeft(find.text(text)).dy;

    say(shell, 'Sent');
    await settle(tester, const Duration(milliseconds: 800));
    say(shell, 'Cooked');
    await tester.pump();
    // No longer than the first one needs to leave.
    for (var i = 0; i < 16; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(find.text('Sent'), findsNothing);
    await tester.pump(const Duration(milliseconds: 80));
    expect(top('Cooked'), greaterThan(0));
    await settle(tester, const Duration(milliseconds: 700));

    final rest = top('Cooked');
    // The first few pixels only tell a pull from a tap.
    final finger = await tester.startGesture(tester.getCenter(find.text('Cooked')));
    await finger.moveBy(const Offset(0, -20));
    await finger.moveBy(const Offset(0, -12));
    await tester.pump();
    expect(top('Cooked'), lessThan(rest - 8));
    await tester.pump(const Duration(milliseconds: 300));
    await finger.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    expect(
      top('Cooked'),
      inExclusiveRange(rest - 12, rest),
      reason: 'it goes back, it does not jump',
    );
    await settle(tester, const Duration(milliseconds: 300));
    expect(top('Cooked'), rest);

    await tester.drag(find.text('Cooked'), const Offset(0, -60));
    await settle(tester, const Duration(milliseconds: 400));
    expect(find.text('Cooked'), findsNothing);
  });

  testWidgets('two messages at once are shown one after the other', (tester) async {
    usePhone(tester, dpr: 1);
    final (:campus, :session) = testCampus(role: Role.student);
    await tester.pumpWidget(CampusApp(campus: campus, session: session, alive: false));
    await settle(tester);
    final shell = tester.element(find.byType(RoleShell));

    say(shell, 'Sent');
    await settle(tester, const Duration(milliseconds: 800));
    say(shell, 'Cooked');
    await tester.pump(const Duration(milliseconds: 60));
    say(shell, 'Paid');
    await settle(tester, const Duration(milliseconds: 900));
    expect(find.text('Cooked'), findsOneWidget);
    expect(find.text('Paid'), findsNothing);
    await settle(tester, const Duration(milliseconds: 2600));
    expect(find.text('Cooked'), findsNothing);
    expect(find.text('Paid'), findsOneWidget);
    await settle(tester, const Duration(seconds: 3));
  });

  testWidgets('a toast leaves when its time is over, also under a finger', (tester) async {
    usePhone(tester, dpr: 1);
    final (:campus, :session) = testCampus(role: Role.student);
    await tester.pumpWidget(CampusApp(campus: campus, session: session, alive: false));
    await settle(tester);
    say(tester.element(find.byType(RoleShell)), 'Cooked');
    await settle(tester, const Duration(milliseconds: 700));
    await tester.startGesture(tester.getCenter(find.text('Cooked')));
    await settle(tester, const Duration(seconds: 3));
    expect(tester.takeException(), isNull);
    expect(find.text('Cooked'), findsNothing);
  });
}
