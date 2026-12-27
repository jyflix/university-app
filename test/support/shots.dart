import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

bool _fontsReady = false;

/// Loads the app's real fonts, so tests measure and paint real text.
Future<void> loadFonts() async {
  if (_fontsReady) return;
  final manifest = jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
  for (final family in manifest) {
    final loader = FontLoader(family['family'] as String);
    for (final font in family['fonts'] as List) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
  }
  _fontsReady = true;
}

/// Folder that screenshots are written to. Override with `SHOTS_DIR`.
String get shotsDir => Platform.environment['SHOTS_DIR'] ?? 'build/shots';

final shotKey = GlobalKey();

/// Sets the screen to a phone of [size] logical pixels.
void usePhone(
  WidgetTester tester, {
  Size size = const Size(390, 844),
  double dpr = 2,
  EdgeInsets inset = const EdgeInsets.only(top: 47, bottom: 34),
}) {
  tester.view
    ..devicePixelRatio = dpr
    ..physicalSize = size * dpr
    ..padding = FakeViewPadding(top: inset.top * dpr, bottom: inset.bottom * dpr)
    ..viewPadding = FakeViewPadding(top: inset.top * dpr, bottom: inset.bottom * dpr);
  addTearDown(tester.view.reset);
}

/// Writes what is on screen to `<shotsDir>/<name>.png`. The widget under test
/// must be wrapped in a `RepaintBoundary` keyed with [shotKey].
Future<File> shoot(WidgetTester tester, String name, {double? dpr}) async {
  final boundary = shotKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  late File file;
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: dpr ?? tester.view.devicePixelRatio);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    file = File('$shotsDir/$name.png')..createSync(recursive: true);
    file.writeAsBytesSync(bytes!.buffer.asUint8List());
  });
  return file;
}
