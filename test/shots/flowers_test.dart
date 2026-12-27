import 'package:campus/core/blossom/blossom_painter.dart';
import 'package:campus/core/blossom/blossom_spec.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/shots.dart';

/// One picture with the flowers of the roles.
void main() {
  testWidgets('flower sheet', (tester) async {
    await loadFonts();
    usePhone(tester, size: const Size(1100, 900), inset: EdgeInsets.zero);
    const flowers = {
      'gulmohar': (Flowers.gulmohar, Color(0xFFFFE6DA)),
      'jacaranda': (Flowers.jacaranda, Color(0xFFE9E4FF)),
      'amaltas': (Flowers.amaltas, Color(0xFF7A4E00)),
      'genda': (Flowers.genda, Color(0xFF7D2E00)),
      'aparajita': (Flowers.aparajita, Color(0xFFDDE5FF)),
      'parijat': (Flowers.parijat, Color(0xFF0F4F52)),
      'kamal': (Flowers.kamal, Color(0xFFFFE8F0)),
      'bougainvillea': (Flowers.bougainvillea, Color(0xFFE9F6D6)),
      'champa': (Flowers.champa, Color(0xFF1F5236)),
      'morning glory': (Flowers.morningGlory, Color(0xFF07476B)),
      'kadamba': (Flowers.kadamba, Color(0xFF4B3205)),
      'neem': (Flowers.neem, Color(0xFF0F5F3E)),
      'nagphani': (Flowers.nagphani, Color(0xFF3D4E10)),
    };
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: RepaintBoundary(
          key: shotKey,
          child: Wrap(
            children: [
              for (final e in flowers.entries)
                Container(
                  width: 220,
                  height: 220,
                  color: e.value.$2,
                  padding: const EdgeInsets.all(14),
                  child: CustomPaint(painter: BlossomPainter(spec: e.value.$1)),
                ),
              for (final o in const [.25, .5, .75])
                Container(
                  width: 110,
                  height: 220,
                  color: const Color(0xFFFFFFFF),
                  padding: const EdgeInsets.all(6),
                  child: CustomPaint(
                    painter: BlossomPainter(spec: Flowers.gulmohar, open: o),
                  ),
                ),
              Container(
                width: 110,
                height: 220,
                color: const Color(0xFFFFFFFF),
                padding: const EdgeInsets.all(6),
                child: CustomPaint(
                  painter: BlossomPainter(spec: Flowers.gulmohar, next: Flowers.kamal, morph: .5),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await shoot(tester, 'flowers', dpr: 1.4);
  });
}
