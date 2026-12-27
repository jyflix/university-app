import 'package:campus/core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shots.dart';
import '../support/stage.dart';

/// Pictures of `ScenePage`, the page with a painted scene on top, with a short
/// headline and with a long one.
void main() {
  setUpAll(loadFonts);

  for (final (name, line, size, scale, dark) in [
    ('short', 'Two on the way', const Size(390, 844), 1.0, false),
    (
      'long',
      'Introduction to Probability and Statistics is on now',
      const Size(360, 690),
      1.3,
      true,
    ),
  ]) {
    testWidgets('scene page, $name headline', (tester) async {
      usePhone(tester, size: size, dpr: 1);
      final t = testCampus(role: Role.student);
      await tester.pumpWidget(
        stage(
          campus: t.campus,
          session: t.session,
          brightness: dark ? Brightness.dark : Brightness.light,
          textScale: scale,
          child: ScenePage(
            title: 'Parcels',
            headline: SceneTitle(
              line,
              above: 'Parcels',
              below: 'Banyan Gate, until 9:00 pm',
              ink: Colors.white,
            ),
            scene: (context, clear) => Stack(
              fit: StackFit.expand,
              children: [
                const ColoredBox(color: Color(0xFF3B2A6B)),
                Positioned(
                  left: 0,
                  right: 0,
                  top: clear,
                  bottom: 36,
                  child: const Placeholder(color: Color(0xFFFFC42E)),
                ),
              ],
            ),
            footer: CampusButton('Collect', onTap: () {}),
            children: [for (var i = 0; i < 14; i++) CampusRow(title: 'Row $i')],
          ),
        ),
      );
      await settle(tester);
      await shoot(tester, 'scene_page_$name');
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -420));
      await settle(tester);
      await shoot(tester, 'scene_page_${name}_scrolled');
    });
  }
}
