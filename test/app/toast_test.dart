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
    void news(String title) => campus.inbox.send(to: session.me.id, title: title, body: 'Now', glyph: InboxGlyph.pass, link: link);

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
}
