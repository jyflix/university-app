import 'package:campus/app/app.dart';
import 'package:campus/app/role_shell.dart';
import 'package:campus/core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shots.dart';
import '../support/stage.dart';

/// A tab opens out of its flower over the one before, which stays until it is
/// covered. Whatever is tapped meanwhile, there is never a hole, and in the end
/// only the last one is there.
void main() {
  setUpAll(loadFonts);

  Future<void> open(WidgetTester tester, {bool calm = false}) async {
    usePhone(tester, dpr: 1);
    final t = testCampus(role: Role.student);
    t.session.calm = calm;
    await tester.pumpWidget(CampusApp(campus: t.campus, session: t.session, alive: false));
    await settle(tester);
  }

  Future<void> go(WidgetTester tester, String tab, int ms) async {
    await tester.tap(find.descendant(of: find.byType(BloomNavBar), matching: find.text(tab)));
    await tester.pump();
    for (var i = 0; i < ms; i += 20) {
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  /// The tabs on the screen, the one on top last.
  List<String> shown(WidgetTester tester) {
    const names = {'Today': 0, 'Study': 1, 'Living': 2, 'Campus': 3};
    final stages = tester
        .widgetList(
          find.descendant(
            of: find.byType(RoleShell),
            matching: find.byWidgetPredicate(
              (w) => w.key is ValueKey<int> && '${w.runtimeType}' == '_TabStage',
            ),
          ),
        )
        .toList();
    return [
      for (final w in stages)
        if (!tester
            .widget<Offstage>(
              find.descendant(of: find.byWidget(w), matching: find.byType(Offstage)).first,
            )
            .offstage)
          names.entries.firstWhere((e) => w.key == ValueKey(e.value)).key,
    ];
  }

  testWidgets('the tab before stays until it is covered', (tester) async {
    await open(tester);
    expect(shown(tester), ['Today']);
    await go(tester, 'Study', 100);
    expect(shown(tester), ['Today', 'Study']);
    await go(tester, 'Living', 100);
    expect(shown(tester), ['Today', 'Study', 'Living']);
    await settle(tester, const Duration(milliseconds: 500));
    expect(shown(tester), ['Living']);
  });

  testWidgets('going back meanwhile closes it again', (tester) async {
    await open(tester);
    await go(tester, 'Study', 160);
    await go(tester, 'Today', 60);
    expect(shown(tester), ['Today', 'Study']);
    await settle(tester, const Duration(milliseconds: 400));
    expect(shown(tester), ['Today']);
    // Study is closing when it is tapped again.
    await go(tester, 'Study', 200);
    await go(tester, 'Today', 60);
    await go(tester, 'Study', 100);
    expect(shown(tester), ['Today', 'Study']);
    await settle(tester, const Duration(milliseconds: 500));
    expect(shown(tester), ['Study']);
  });

  testWidgets('without motion the next tab is just there', (tester) async {
    await open(tester, calm: true);
    await go(tester, 'Study', 0);
    expect(shown(tester), ['Study']);
    await go(tester, 'Today', 0);
    expect(shown(tester), ['Today']);
  });
}
