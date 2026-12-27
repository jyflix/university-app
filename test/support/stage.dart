import 'dart:io';

import 'package:campus/core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'shots.dart';

/// Who holds the phone, so that every journey can be walked by somebody who
/// wants things to stand still, reads in the dark or needs large letters:
/// `LOOK=calm,dark,small`. With `still` it is the phone that takes the
/// animations out, which Android does by running them twenty times as fast.
/// Other tests know `calm` only.
final looks = {...?Platform.environment['LOOK']?.split(',')};

/// A campus for tests: a fixed Tuesday, nothing saved to disk.
({Campus campus, Session session}) testCampus({DateTime? at, Role? role}) {
  final campus = Campus(
    clock: CampusClock.fixed(at ?? DateTime(2026, 7, 14, 10, 20)),
    persist: false,
  )..reset();
  final session = Session(campus, persist: false);
  if (role != null) session.enter(role);
  addTearDown(campus.dispose);
  return (campus: campus, session: session);
}

/// Wraps [child] in everything a screen expects, without the app shell.
Widget stage({
  required Campus campus,
  required Session session,
  required Widget child,
  Brightness brightness = Brightness.light,
  bool calm = false,
  double textScale = 1,
  void Function(BuildContext, AppLink)? onLink,
}) => RepaintBoundary(
  key: shotKey,
  child: CampusScope(
    campus: campus,
    session: session,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: campusTheme(session.role, brightness),
      builder: (context, page) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          disableAnimations: calm || looks.contains('calm'),
          textScaler: TextScaler.linear(textScale),
        ),
        child: Ambient(
          child: LinkScope(
            open: onLink ?? (_, _) {},
            child: Material(
              type: MaterialType.transparency,
              child: ToastHost(person: session.me, child: page!),
            ),
          ),
        ),
      ),
      home: child,
    ),
  ),
);

/// Runs entry animations to the end. Ambient motion never settles, so
/// `pumpAndSettle` would hang.
Future<void> settle(WidgetTester tester, [Duration by = const Duration(seconds: 2)]) async {
  await tester.pump();
  for (var t = Duration.zero; t < by; t += const Duration(milliseconds: 100)) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Moves [page] up by [by], the way a thumb does: from near its lower end. In
/// the middle there may be a scene that wants the finger for itself.
Future<void> scrollOn(WidgetTester tester, Finder page, double by) =>
    tester.dragFrom(tester.getRect(page).bottomCenter - const Offset(0, 40), Offset(0, -by));
