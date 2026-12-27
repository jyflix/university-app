import 'package:campus/core/scene/land.dart';
import 'package:campus/core/scene/sky.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shots.dart';

class _Test extends CustomPainter {
  _Test(this.hour);
  final double hour;
  @override
  void paint(Canvas canvas, Size size) {
    final tone = SkyTone.at(hour);
    final ground = size.height * .84;
    paintHills(canvas, size, tone, y: size.height * .68);
    paintTree(canvas, Offset(size.width * .86, size.height * .74), 60, tone, far: .3);
    paintTree(canvas, Offset(size.width * .78, size.height * .75), 46, tone, far: .35, seed: 3);
    paintClockTower(canvas, Offset(size.width * .66, ground), 170, tone, hour: hour, far: .06);
    paintBlock(
      canvas,
      Rect.fromLTWH(size.width * .36, ground - 92, 150, 92),
      tone,
      const Block(wall: Color(0xFFE9B08A), floors: 3, bays: 5, arches: true),
      time: 1,
    );
    canvas.drawRect(
      Rect.fromLTRB(0, ground - 2, size.width, size.height),
      Paint()..color = tone.on(const Color(0xFF7DB36A)),
    );
    paintGulmohar(canvas, Offset(size.width * .17, ground + 8), 190, tone, time: 3);
    paintLamp(canvas, Offset(size.width * .9, ground + 14), 66, tone);
    paintWalker(
      canvas,
      Offset(size.width * .47, ground + 22),
      44,
      tone,
      wear: const Color(0xFFDB3515),
      bag: const Color(0xFF2B4C9B),
      phase: .4,
    );
    paintWalker(
      canvas,
      Offset(size.width * .55, ground + 26),
      46,
      tone,
      wear: const Color(0xFF6A3FA0),
      phase: 1.2,
      right: false,
    );
    paintBus(
      canvas,
      Rect.fromLTWH(size.width * .62, ground + 16, 110, 44),
      tone,
      color: const Color(0xFFF2B21E),
      riders: const [Color(0xFFDB3515), null, Color(0xFF0F6B6B)],
      turn: .1,
    );
    paintBirds(canvas, size, tone, 9);
  }

  @override
  bool shouldRepaint(_Test old) => true;
}

/// Pictures of the sky through the day.
void main() {
  testWidgets('sky through the day', (tester) async {
    await loadFonts();
    usePhone(tester, size: const Size(1600, 1120), inset: EdgeInsets.zero);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: RepaintBoundary(
          key: shotKey,
          child: Wrap(
            children: [
              for (final h in const [5.2, 6.6, 9.0, 12.5, 16.5, 18.2, 19.3, 23.0])
                SizedBox(
                  width: 390,
                  height: 550,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Sky(hour: h),
                      CustomPaint(painter: _Test(h)),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    await shoot(tester, 'sky', dpr: 1.1);
  });
}
