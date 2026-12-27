import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart' as flutter;

import 'stage.dart';

export 'package:flutter_test/flutter_test.dart' hide testWidgets;

/// Everything of `flutter_test`, with a [testWidgets] that knows `LOOK=iphone`.
/// Then every phone is an iPhone, otherwise it runs Android. The two change
/// pages, scroll and go back in different ways.
///
/// A test about one of the two names it as its [variant]:
///
///     testWidgets('…', (tester) async { … }, variant: onAndroid);
///
/// With [moves] a test is about motion, such as a slip in flight. It is left out
/// when `LOOK=calm` turns motion off.
void testWidgets(
  String description,
  flutter.WidgetTesterCallback callback, {
  flutter.Timeout? timeout,
  flutter.TestVariant<Object?>? variant,
  bool moves = false,
}) => flutter.testWidgets(
  description,
  callback,
  timeout: timeout,
  variant: variant ?? (looks.contains('iphone') ? onIPhone : const flutter.DefaultTestVariant()),
  skip: moves && looks.contains('calm') ? true : null,
);

/// For what only Android has, such as its back button.
const onAndroid = flutter.TargetPlatformVariant({TargetPlatform.android});

/// For what only an iPhone has, such as the swipe from the edge.
const onIPhone = flutter.TargetPlatformVariant({TargetPlatform.iOS});
