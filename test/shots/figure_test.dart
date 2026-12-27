import 'package:campus/core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shots.dart';
import '../support/stage.dart';

/// People from head to shoes: standing, walking, sitting, waving, by day and
/// at night, large and small.
void main() {
  setUpAll(loadFonts);

  testWidgets('figures', (tester) async {
    usePhone(tester, size: const Size(900, 900));
    final t = testCampus(role: Role.security);
    final people = [
      for (final r in Role.values) t.campus.people.persona(r),
      ...t.campus.people.all.take(12),
    ];
    Widget band(int hour, double dim) {
      final tone = SkyTone.at(hour.toDouble(), dim: dim);
      return Expanded(
        child: ColoredBox(
          color: tone.on(const Color(0xFF9FCB86)),
          child: SizedBox.expand(
            child: CustomPaint(
              painter: _Row((canvas, size) {
                for (var i = 0; i < 9; i++) {
                  paintFigure(
                    canvas,
                    Offset(56 + i * 98, 160),
                    140,
                    people[i].face,
                    tone: tone,
                    step: i < 5 ? 0 : (i - 4) * .27,
                    bag: i == 2 ? const Color(0xFFE0A526) : null,
                    raise: i == 3 ? .5 : (i == 4 ? 1 : 0),
                    held: i == 3 ? _slip : null,
                  );
                }
                for (var i = 0; i < 9; i++) {
                  paintFigure(
                    canvas,
                    Offset(56 + i * 98, 290),
                    140,
                    people[(i + 9) % people.length].face,
                    tone: tone,
                    sitting: true,
                    step: i * .1,
                    lids: i == 4 ? 1 : 0,
                  );
                }
                for (var i = 0; i < 16; i++) {
                  paintFigure(
                    canvas,
                    Offset(30 + i * 40, 420),
                    40 + i * 2.6,
                    people[i % people.length].face,
                    tone: tone,
                    step: i * .2,
                  );
                }
              }),
            ),
          ),
        ),
      );
    }

    await tester.pumpWidget(
      stage(
        campus: t.campus,
        session: t.session,
        child: Column(children: [band(12, 0), band(23, .22)]),
      ),
    );
    await settle(tester);
    await shoot(tester, 'figures', dpr: 2);
  });

  testWidgets('walks to a new place', (tester) async {
    usePhone(tester, size: const Size(390, 260));
    final t = testCampus(role: Role.security);
    final ira = t.campus.people.byId(Cast.student);
    final x = ValueNotifier(60.0);
    var arrived = 0;
    await tester.pumpWidget(
      stage(
        campus: t.campus,
        session: t.session,
        child: ValueListenableBuilder(
          valueListenable: x,
          builder: (_, x, _) => Stack(
            children: [
              SceneFigure(
                ira.face,
                at: Offset(x, 220),
                height: 130,
                bag: const Color(0xFFE0A526),
                label: 'Ira at the gate',
                onTap: () {},
                onArrive: () => arrived++,
              ),
            ],
          ),
        ),
      ),
    );
    await settle(tester);
    x.value = 320;
    await tester.pump();
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 260));
      await shoot(tester, 'walk_$i', dpr: 1);
    }
    await settle(tester, const Duration(seconds: 3));
    expect(arrived, 1);
    expect(tester.getCenter(find.bySemanticsLabel('Ira at the gate')).dx, closeTo(320, 1));
  });
}

void _slip(Canvas canvas) => canvas.drawRRect(
  RRect.fromRectAndRadius(const Rect.fromLTWH(-8, -32, 24, 32), const Radius.circular(2)),
  Paint()..color = Paper.canary.day,
);

class _Row extends CustomPainter {
  _Row(this.draw);
  final void Function(Canvas canvas, Size size) draw;
  @override
  void paint(Canvas canvas, Size size) => draw(canvas, size);
  @override
  bool shouldRepaint(_Row old) => false;
}
