import 'dart:ui' show PointerDeviceKind;

import 'package:campus/app/app.dart';
import 'package:campus/core/core.dart';
import 'package:campus/core/motion/touch_room.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shots.dart';
import '../support/stage.dart';

/// A finger is wider than a small button.
void main() {
  Future<List<String>> open(WidgetTester tester, Widget child) async {
    final t = testCampus(role: Role.student);
    await tester.pumpWidget(
      stage(
        campus: t.campus,
        session: t.session,
        child: TouchHost(child: child),
      ),
    );
    await tester.pump();
    return [];
  }

  testWidgets('a touch just beside a small control counts', (tester) async {
    var taps = 0;
    await open(
      tester,
      Center(
        child: Press(
          onTap: () => taps++,
          label: 'Small',
          child: const SizedBox(width: 60, height: 20),
        ),
      ),
    );
    final r = tester.getRect(find.byType(Press));
    await tester.tapAt(r.bottomCenter + const Offset(0, 12));
    expect(taps, 1);
    await tester.tapAt(r.bottomCenter + const Offset(0, 20));
    expect(taps, 1, reason: 'too far away');
    await tester.tapAt(r.centerRight + const Offset(4, 0));
    expect(taps, 1, reason: 'wide enough already');
  });

  testWidgets('what lies under the finger comes first', (tester) async {
    final taps = <String>[];
    await open(
      tester,
      Center(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final name in ['a', 'b', 'c'])
              Press(
                onTap: () => taps.add(name),
                child: SizedBox(width: 24, height: 120, child: Text(name)),
              ),
          ],
        ),
      ),
    );
    final b = tester.getRect(find.byType(Press).at(1));
    await tester.tapAt(b.centerLeft + const Offset(2, 0));
    await tester.tapAt(b.centerRight + const Offset(-2, 0));
    await tester.tapAt(b.centerLeft + const Offset(-2, 0));
    await tester.tapAt(b.centerLeft + const Offset(-24 - 8, 0));
    expect(taps, ['b', 'b', 'a', 'a']);
  });

  testWidgets('a sheet on top keeps the touch', (tester) async {
    var taps = 0;
    await open(
      tester,
      Stack(
        children: [
          Center(
            child: Press(onTap: () => taps++, child: const SizedBox(width: 20, height: 20)),
          ),
          const Positioned.fill(
            child: AbsorbPointer(
              child: ColoredBox(color: Color(0x88000000), child: SizedBox.expand()),
            ),
          ),
        ],
      ),
    );
    await tester.tapAt(tester.getCenter(find.byType(Press)) + const Offset(16, 0));
    expect(taps, 0);
  });

  testWidgets('a mouse pulls a page the way a finger does', (tester) async {
    usePhone(tester);
    final t = testCampus(role: Role.student);
    await tester.pumpWidget(CampusApp(campus: t.campus, session: t.session, alive: false));
    await settle(tester);
    final page = tester
        .state<ScrollableState>(find.byType(Scrollable).hitTestable().first)
        .position;
    final mouse = await tester.startGesture(const Offset(300, 640), kind: PointerDeviceKind.mouse);
    for (var i = 0; i < 10; i++) {
      await mouse.moveBy(const Offset(0, -20));
    }
    await mouse.up();
    await settle(tester);
    expect(page.pixels, greaterThan(100));
  });

  testWidgets('screen readers hear about the room there is', (tester) async {
    final handle = tester.ensureSemantics();
    await open(
      tester,
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 60),
          Padding(
            padding: const EdgeInsets.only(left: 60),
            child: Press(
              onTap: () {},
              label: 'Alone',
              child: const SizedBox(width: 30, height: 30),
            ),
          ),
          const SizedBox(height: 60),
          Padding(
            padding: const EdgeInsets.only(left: 60),
            child: Row(
              children: [
                Press(onTap: () {}, label: 'Left', child: const SizedBox(width: 30, height: 60)),
                Press(onTap: () {}, label: 'Right', child: const SizedBox(width: 30, height: 60)),
              ],
            ),
          ),
        ],
      ),
    );
    Size of(String label) => tester.getSemantics(find.bySemanticsLabel(label)).rect.size;
    expect(of('Alone'), const Size(48, 48));
    expect(of('Left'), const Size(30, 60), reason: 'its neighbour is in the way');
    expect(of('Right'), const Size(30, 60));
    handle.dispose();
  });
}
