import 'package:campus/app/app.dart';
import 'package:campus/core/core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Temporary: stands still in the dark long enough for a picture.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('in the dark', (tester) async {
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    await (await SharedPreferences.getInstance()).clear();
    final campus = Campus(), session = Session(campus);
    await campus.open();
    await session.open();
    campus.clock.jumpTo(10 + 1 / 3);
    session.live = false;
    await tester.pumpWidget(CampusApp(campus: campus, session: session));
    Future<void> wait(int ms) async {
      for (var t = 0; t < ms; t += 50) {
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    await wait(1600);
    session.look = ThemeMode.dark;
    await wait(8000);
    await tester.tap(find.text('Student'));
    await wait(12000);
    for (final tab in ['Study', 'Living', 'Campus']) {
      await tester.tap(find.descendant(of: find.byType(BloomNavBar), matching: find.text(tab)));
      await wait(9000);
    }
    tester.element(find.byType(BloomNavBar)).openLink(const AppLink(LinkKind.outpass, 'op-2'));
    await wait(9000);
  });
}
